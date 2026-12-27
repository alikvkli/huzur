import Foundation
import Synchronization
import Testing
import VakitKit

final class HatimGroupStubURLProtocol: URLProtocol, @unchecked Sendable {
    enum Reply: Sendable {
        case http(status: Int, headers: [String: String] = [:], body: Data = Data())
        case failure(URLError.Code)

        static func json(_ status: Int, _ text: String, headers: [String: String] = [:]) -> Reply {
            var all = headers
            if all["Content-Type"] == nil { all["Content-Type"] = "application/json" }
            return .http(status: status, headers: all, body: Data(text.utf8))
        }

        static func problem(_ status: Int, _ text: String, headers: [String: String] = [:]) -> Reply {
            var all = headers
            if all["Content-Type"] == nil { all["Content-Type"] = "application/problem+json" }
            return .http(status: status, headers: all, body: Data(text.utf8))
        }
    }

    struct Recorded: Sendable {
        let method: String
        let url: URL
        let headers: [String: String]
        let body: Data

        func jsonObject() throws -> [String: Any] {
            let obj = try JSONSerialization.jsonObject(with: body)
            guard let dict = obj as? [String: Any] else { throw URLError(.cannotParseResponse) }
            return dict
        }
    }

    final class Stub: Sendable {
        let baseURL: URL
        private let state: Mutex<(replies: [Reply], requests: [Recorded])>

        init(baseURL: URL, replies: [Reply]) {
            self.baseURL = baseURL
            self.state = Mutex((replies: replies, requests: []))
        }

        var requests: [Recorded] { state.withLock { $0.requests } }

        func enqueue(_ reply: Reply) {
            state.withLock { $0.replies.append(reply) }
        }

        fileprivate func next(for recorded: Recorded) -> Reply {
            state.withLock { state in
                state.requests.append(recorded)
                if !state.replies.isEmpty { return state.replies.removeFirst() }
                return .http(status: 500)
            }
        }
    }

    private static let registry = Mutex<[String: Stub]>([:])

    static func register(replies: [Reply] = []) -> Stub {
        let host = "\(UUID().uuidString.lowercased()).hatimgroup.test.invalid"
        let stub = Stub(baseURL: URL(string: "https://\(host)")!, replies: replies)
        registry.withLock { $0[host] = stub }
        return stub
    }

    static func makeSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [HatimGroupStubURLProtocol.self]
        return URLSession(configuration: config)
    }

    override class func canInit(with request: URLRequest) -> Bool {
        guard let host = request.url?.host() else { return false }
        return registry.withLock { $0[host] != nil }
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url, let host = url.host(),
              let stub = Self.registry.withLock({ $0[host] })
        else {
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL))
            return
        }

        let recorded = Recorded(
            method: request.httpMethod ?? "GET",
            url: url,
            headers: request.allHTTPHeaderFields ?? [:],
            body: Self.readBody(of: request)
        )
        switch stub.next(for: recorded) {
        case let .http(status, headers, body):
            let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            if !body.isEmpty { client?.urlProtocol(self, didLoad: body) }
            client?.urlProtocolDidFinishLoading(self)

        case let .failure(code):
            client?.urlProtocol(self, didFailWithError: URLError(code))
        }
    }

    override func stopLoading() {}

    private static func readBody(of request: URLRequest) -> Data {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            data.append(buffer, count: count)
        }
        return data
    }
}

@Suite("HatimGroupClient Ağ ve Sözleşme Testleri (#230)")
struct HatimGroupClientTests {
    private static let credential = HatimGroupCredential(
        id: "3f0c9a",
        memberKey: "AbCdEfGhIjKlMnOpQrStUvWxYz0123456789-_AbCdE"
    )

    private static func validGroupJSON(
        id: String = "3f0c9a",
        version: Int = 42,
        me: String = "m1",
        membersJSON: String = #"[{"id":"m1","nickname":"Ayşe"},{"id":"m2","nickname":"Mehmet"}]"#,
        juzNumbers: [Int] = Array(1...30)
    ) -> String {
        let juzItems = juzNumbers.map { n in
            #"{"n":\#(n),"memberId":\#(n == 1 ? #""m1""# : "null"),"read":\#(n == 1 ? "true" : "false"),"given":false}"#
        }.joined(separator: ",")
        return """
        {
          "id": "\(id)",
          "version": \(version),
          "name": "Aile hatmi",
          "code": "K7RM4XPA",
          "round": 1,
          "startsOn": "2027-02-08",
          "term": { "kind": "ramadan", "hijriYear": 1448 },
          "completedRounds": 0,
          "me": "\(me)",
          "founder": "m1",
          "members": \(membersJSON),
          "juz": [\(juzItems)]
        }
        """
    }

    private static func makeClient(replies: [HatimGroupStubURLProtocol.Reply]) -> (HatimGroupStubURLProtocol.Stub, HatimGroupClient) {
        let stub = HatimGroupStubURLProtocol.register(replies: replies)
        let client = HatimGroupClient(apiBaseURL: stub.baseURL, session: HatimGroupStubURLProtocol.makeSession())
        return (stub, client)
    }

    @Test("makeSession: çerez, önbellek ve kimlik deposu kapalı, 15 sn zaman aşımı")
    func sessionConfiguration() {
        let session = HatimGroupClient.makeSession()
        let config = session.configuration
        #expect(config.httpCookieStorage == nil)
        #expect(config.httpShouldSetCookies == false)
        #expect(config.httpCookieAcceptPolicy == .never)
        #expect(config.urlCredentialStorage == nil)
        #expect(config.urlCache == nil)
        #expect(config.timeoutIntervalForRequest == 15)
    }

    @Test("Kurma, önizleme ve katılma uçları: Authorization göndermez, gövdeler sözleşmeyle birebir")
    func publicEndpointsWithoutAuth() async throws {
        let previewJSON = #"{"name":"Aile hatmi","startsOn":"2027-02-08","term":{"kind":"until","endsOn":"2027-03-09"},"memberCount":5}"#
        let (stub, client) = Self.makeClient(replies: [
            .json(201, Self.validGroupJSON()),
            .json(200, previewJSON),
            .json(200, Self.validGroupJSON()),
        ])

        let start = DayKey(year: 2027, month: 2, day: 8)
        let created = try await client.create(
            memberKey: Self.credential.memberKey,
            name: "Aile hatmi",
            nickname: "Ayşe",
            startsOn: start,
            term: .ramadan(hijriYear: 1448)
        )
        #expect(created.id == "3f0c9a" && created.version == 42)

        let preview = try await client.preview(code: "K7RM4XPA")
        #expect(preview == HatimGroupPreview(
            name: "Aile hatmi",
            startsOn: start,
            term: .until(DayKey(year: 2027, month: 3, day: 9)),
            memberCount: 5
        ))

        let joined = try await client.join(memberKey: Self.credential.memberKey, code: "K7RM4XPA", nickname: "Mehmet")
        #expect(joined.code == "K7RM4XPA")

        #expect(stub.requests.count == 3)

        // 1. POST /public/v1/hatim-groups
        let r0 = stub.requests[0]
        #expect(r0.method == "POST")
        #expect(r0.url.path() == "/public/v1/hatim-groups")
        #expect(r0.headers["Authorization"] == nil)
        let b0 = try r0.jsonObject()
        #expect(Set(b0.keys) == ["memberKey", "name", "nickname", "startsOn", "term"])
        #expect(b0["memberKey"] as? String == Self.credential.memberKey)
        #expect(b0["name"] as? String == "Aile hatmi")
        #expect(b0["nickname"] as? String == "Ayşe")
        #expect(b0["startsOn"] as? String == "2027-02-08")
        #expect((b0["term"] as? [String: Any])?["kind"] as? String == "ramadan")
        #expect((b0["term"] as? [String: Any])?["hijriYear"] as? Int == 1448)

        // 2. POST /public/v1/hatim-groups/preview
        let r1 = stub.requests[1]
        #expect(r1.method == "POST")
        #expect(r1.url.path() == "/public/v1/hatim-groups/preview")
        #expect(r1.headers["Authorization"] == nil)
        let b1 = try r1.jsonObject()
        #expect(Set(b1.keys) == ["code"])
        #expect(b1["code"] as? String == "K7RM4XPA")

        // 3. POST /public/v1/hatim-groups/join
        let r2 = stub.requests[2]
        #expect(r2.method == "POST")
        #expect(r2.url.path() == "/public/v1/hatim-groups/join")
        #expect(r2.headers["Authorization"] == nil)
        let b2 = try r2.jsonObject()
        #expect(Set(b2.keys) == ["memberKey", "code", "nickname"])
        #expect(b2["code"] as? String == "K7RM4XPA")
        #expect(b2["nickname"] as? String == "Mehmet")
    }

    @Test("fetch: Authorization: Bearer, If-None-Match ve 304 -> nil")
    func fetchAndConditionalETag() async throws {
        let (stub, client) = Self.makeClient(replies: [
            .json(200, Self.validGroupJSON(version: 42), headers: ["ETag": "\"42\""]),
            .http(status: 304, headers: ["ETag": "\"42\""]),
            .http(status: 304), // version gönderilmeden 304 gelirse .server
        ])

        let initial = try await client.fetch(Self.credential, version: nil)
        #expect(initial?.version == 42)
        #expect(stub.requests[0].method == "GET")
        #expect(stub.requests[0].url.path() == "/public/v1/hatim-groups/3f0c9a")
        #expect(stub.requests[0].headers["Authorization"] == "Bearer \(Self.credential.memberKey)")
        #expect(stub.requests[0].headers["If-None-Match"] == nil)

        let notModified = try await client.fetch(Self.credential, version: 42)
        #expect(notModified == nil)
        #expect(stub.requests[1].headers["If-None-Match"] == "\"42\"")
        #expect(stub.requests[1].headers["Authorization"] == "Bearer \(Self.credential.memberKey)")

        await #expect(throws: HatimGroupError.server) {
            _ = try await client.fetch(Self.credential, version: nil)
        }
    }

    @Test("perform, leave, delete ve report: tüm uç yolları, sorgular ve gövdeler (§11.3)")
    func allMemberAndFounderActions() async throws {
        let ok = HatimGroupStubURLProtocol.Reply.json(200, Self.validGroupJSON())
        let (stub, client) = Self.makeClient(replies: Array(repeating: ok, count: 12) + [
            .http(status: 204),
            .http(status: 204),
            .http(status: 204),
        ])

        let start = DayKey(year: 2027, month: 3, day: 10)
        _ = try await client.perform(.claim(juz: [7, 15], member: nil, round: 1), Self.credential)
        _ = try await client.perform(.claim(juz: [8], member: "m2", round: 1), Self.credential)
        _ = try await client.perform(.transfer(juz: 7, member: "m2", round: 1), Self.credential)
        _ = try await client.perform(.release(juz: 7, round: 1), Self.credential)
        _ = try await client.perform(.setRead(true, juz: 1, round: 2), Self.credential)
        _ = try await client.perform(.setRead(false, juz: 1, round: 2), Self.credential)
        _ = try await client.perform(.startRound(from: 1, startsOn: start, term: .open), Self.credential)
        _ = try await client.perform(.edit(name: "Yeni ad", term: nil), Self.credential)
        _ = try await client.perform(.renewCode, Self.credential)
        _ = try await client.perform(.rename("Fatma"), Self.credential)
        _ = try await client.perform(.remove(member: "m2"), Self.credential)
        _ = try await client.perform(.transferFounder(member: "m2"), Self.credential)
        try await client.leave(Self.credential)
        try await client.report(.nickname, Self.credential)
        try await client.delete(Self.credential)

        #expect(stub.requests.count == 15)
        for req in stub.requests {
            #expect(req.headers["Authorization"] == "Bearer \(Self.credential.memberKey)")
        }

        // claim (kendi adına)
        #expect(stub.requests[0].method == "POST")
        #expect(stub.requests[0].url.path() == "/public/v1/hatim-groups/3f0c9a/claims")
        let claimSelf = try stub.requests[0].jsonObject()
        #expect(Set(claimSelf.keys) == ["round", "juz"])
        #expect(claimSelf["round"] as? Int == 1)
        #expect(claimSelf["juz"] as? [Int] == [7, 15])

        // claim (üye adına)
        let claimMember = try stub.requests[1].jsonObject()
        #expect(Set(claimMember.keys) == ["round", "juz", "memberId"])
        #expect(claimMember["memberId"] as? String == "m2")

        // transfer
        #expect(stub.requests[2].method == "PUT")
        #expect(stub.requests[2].url.path() == "/public/v1/hatim-groups/3f0c9a/juz/7")
        let transferBody = try stub.requests[2].jsonObject()
        #expect(Set(transferBody.keys) == ["round", "memberId"])
        #expect(transferBody["round"] as? Int == 1 && transferBody["memberId"] as? String == "m2")

        // release
        #expect(stub.requests[3].method == "DELETE")
        #expect(stub.requests[3].url.path() == "/public/v1/hatim-groups/3f0c9a/juz/7")
        #expect(stub.requests[3].url.query() == "round=1")
        #expect(stub.requests[3].body.isEmpty)

        // setRead(true) ve setRead(false)
        #expect(stub.requests[4].method == "PUT")
        #expect(stub.requests[4].url.path() == "/public/v1/hatim-groups/3f0c9a/juz/1/read")
        #expect(stub.requests[4].url.query() == "round=2")
        #expect(stub.requests[4].body.isEmpty)

        #expect(stub.requests[5].method == "DELETE")
        #expect(stub.requests[5].url.path() == "/public/v1/hatim-groups/3f0c9a/juz/1/read")
        #expect(stub.requests[5].url.query() == "round=2")
        #expect(stub.requests[5].body.isEmpty)

        // startRound -> fromRound, startsOn, term
        #expect(stub.requests[6].method == "POST")
        #expect(stub.requests[6].url.path() == "/public/v1/hatim-groups/3f0c9a/rounds")
        let roundBody = try stub.requests[6].jsonObject()
        #expect(Set(roundBody.keys) == ["fromRound", "startsOn", "term"])
        #expect(roundBody["fromRound"] as? Int == 1)
        #expect(roundBody["startsOn"] as? String == "2027-03-10")
        #expect((roundBody["term"] as? [String: Any])?["kind"] as? String == "open")

        // edit
        #expect(stub.requests[7].method == "PATCH")
        #expect(stub.requests[7].url.path() == "/public/v1/hatim-groups/3f0c9a")
        let editBody = try stub.requests[7].jsonObject()
        #expect(Set(editBody.keys) == ["name"])
        #expect(editBody["name"] as? String == "Yeni ad")

        // renewCode
        #expect(stub.requests[8].method == "POST")
        #expect(stub.requests[8].url.path() == "/public/v1/hatim-groups/3f0c9a/code")
        #expect(stub.requests[8].body.isEmpty)

        // rename
        #expect(stub.requests[9].method == "PATCH")
        #expect(stub.requests[9].url.path() == "/public/v1/hatim-groups/3f0c9a/members/me")
        #expect((try stub.requests[9].jsonObject())["nickname"] as? String == "Fatma")

        // remove member
        #expect(stub.requests[10].method == "DELETE")
        #expect(stub.requests[10].url.path() == "/public/v1/hatim-groups/3f0c9a/members/m2")

        // transferFounder
        #expect(stub.requests[11].method == "PUT")
        #expect(stub.requests[11].url.path() == "/public/v1/hatim-groups/3f0c9a/founder")
        #expect((try stub.requests[11].jsonObject())["memberId"] as? String == "m2")

        // leave, report, delete
        #expect(stub.requests[12].method == "DELETE")
        #expect(stub.requests[12].url.path() == "/public/v1/hatim-groups/3f0c9a/members/me")

        #expect(stub.requests[13].method == "POST")
        #expect(stub.requests[13].url.path() == "/public/v1/hatim-groups/3f0c9a/report")
        #expect((try stub.requests[13].jsonObject())["reason"] as? String == "nickname")

        #expect(stub.requests[14].method == "DELETE")
        #expect(stub.requests[14].url.path() == "/public/v1/hatim-groups/3f0c9a")
    }

    @Test("Yönlendirme izlenmez: Authorization başka adrese sızmaz")
    func redirectIsNotFollowed() async throws {
        // 1. Oturum temsilcisi HTTP yönlendirmesini açıkça nil ile durdurur.
        let session = HatimGroupClient.makeSession()
        let taskDelegate = try #require(session.delegate as? URLSessionTaskDelegate)
        let originURL = URL(string: "https://api.test.invalid/public/v1/hatim-groups/3f0c9a")!
        let evilURL = URL(string: "https://evil.test.invalid/steal")!
        let dummyTask = session.dataTask(with: originURL)
        defer { dummyTask.cancel() }
        let redirectResponse = HTTPURLResponse(
            url: originURL,
            statusCode: 302,
            httpVersion: "HTTP/1.1",
            headerFields: ["Location": evilURL.absoluteString]
        )!
        var forwardedRequest = URLRequest(url: evilURL)
        forwardedRequest.setValue("Bearer gizli", forHTTPHeaderField: "Authorization")

        let redirected: URLRequest? = await withCheckedContinuation { continuation in
            taskDelegate.urlSession?(
                session,
                task: dummyTask,
                willPerformHTTPRedirection: redirectResponse,
                newRequest: forwardedRequest
            ) { allowed in
                continuation.resume(returning: allowed)
            }
        }
        #expect(redirected == nil)

        // 2. 3xx yanıtları izlenmez, hedefe istek atılmaz ve .server döner.
        let targetStub = HatimGroupStubURLProtocol.register(replies: [.json(200, Self.validGroupJSON())])
        let redirectTarget = targetStub.baseURL.appending(path: "steal")
        let (originStub, client) = Self.makeClient(replies: [
            .http(status: 301, headers: ["Location": redirectTarget.absoluteString]),
            .http(status: 302, headers: ["Location": redirectTarget.absoluteString]),
            .http(status: 307, headers: ["Location": redirectTarget.absoluteString]),
            .http(status: 308, headers: ["Location": redirectTarget.absoluteString]),
        ])

        for _ in 0..<4 {
            await #expect(throws: HatimGroupError.server) {
                _ = try await client.fetch(Self.credential, version: nil)
            }
        }
        #expect(originStub.requests.count == 4)
        #expect(targetStub.requests.isEmpty, "Yönlendirme hedefine hiçbir istek gitmemeli")
    }

    @Test("Yanıt doğrulaması: 30 cüz 1…30 değilse ya da me üyelerde yoksa .server")
    func responseInvariantValidation() async {
        let missingJuz = Self.validGroupJSON(juzNumbers: Array(1...29))
        let wrongOrderJuz = Self.validGroupJSON(juzNumbers: Array(2...30) + [1])
        let wrongRangeJuz = Self.validGroupJSON(juzNumbers: Array(0...29))
        let meNotInMembers = Self.validGroupJSON(me: "hayalet")
        let invalidGroupIn409 = """
        {"type":"https://api.huzur.cloudkit.com.tr/problems/juz-taken","juz":[7],"group":\(missingJuz)}
        """

        let (_, client) = Self.makeClient(replies: [
            .json(200, missingJuz),
            .json(200, wrongOrderJuz),
            .json(200, wrongRangeJuz),
            .json(200, meNotInMembers),
            .problem(409, invalidGroupIn409),
        ])

        for _ in 0..<5 {
            await #expect(throws: HatimGroupError.server) {
                _ = try await client.fetch(Self.credential, version: nil)
            }
        }
    }

    @Test("problem+json hata eşlemeleri (§11.4), Retry-After ve ağ hataları")
    func problemAndNetworkErrorMapping() async throws {
        let groupBody = Self.validGroupJSON(version: 50)
        let expectedGroup = try JSONDecoder().decode(HatimGroup.self, from: Data(groupBody.utf8))

        let cases: [(HatimGroupStubURLProtocol.Reply, HatimGroupError)] = [
            (.problem(404, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/group-gone"}"#), .gone),
            (.problem(404, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/invalid-code"}"#), .invalidCode),
            (.problem(403, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/founder-only"}"#), .founderOnly),
            (.problem(403, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/owner-only"}"#), .ownerOnly),
            (.problem(409, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/juz-taken","juz":[7,15],"group":\#(groupBody)}"#), .juzTaken([7, 15], expectedGroup)),
            (.problem(409, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/juz-read","group":\#(groupBody)}"#), .juzRead(expectedGroup)),
            (.problem(409, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/stale-round","group":\#(groupBody)}"#), .staleRound(expectedGroup)),
            (.problem(409, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/nickname-taken"}"#), .nicknameTaken),
            (.problem(409, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/group-full"}"#), .groupFull),
            (.problem(409, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/founder-must-transfer"}"#), .founderMustTransfer),
            (.problem(409, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/round-active"}"#), .roundActive),
            (.problem(422, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/text-rejected","field":"name"}"#), .textRejected(field: "name")),
            (.problem(422, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/text-rejected","field":"nickname"}"#), .textRejected(field: "nickname")),
            (.problem(422, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/validation","field":"nickname"}"#), .textRejected(field: "nickname")),
            (.problem(422, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/validation","field":"startsOn"}"#), .server),
            (.problem(429, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/rate-limited"}"#, headers: ["Retry-After": "45"]), .rateLimited(retryAfter: 45)),
            (.problem(429, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/rate-limited"}"#), .rateLimited(retryAfter: nil)),
            (.problem(500, #"{"type":"https://api.huzur.cloudkit.com.tr/problems/internal"}"#), .server),
            (.http(status: 502, body: Data("Bad Gateway".utf8)), .server),
            (.failure(.notConnectedToInternet), .offline),
            (.failure(.networkConnectionLost), .offline),
            (.failure(.timedOut), .offline),
            (.failure(.cannotFindHost), .offline),
            (.failure(.cannotConnectToHost), .offline),
            (.failure(.dnsLookupFailed), .offline),
            (.failure(.dataNotAllowed), .offline),
            (.failure(.secureConnectionFailed), .server),
        ]

        let (_, client) = Self.makeClient(replies: cases.map(\.0))
        for (_, expectedError) in cases {
            await #expect(throws: expectedError) {
                _ = try await client.fetch(Self.credential, version: nil)
            }
        }
    }
}
