import Foundation

/// Hatim grubu HTTP istemcisi (sözleşme §11.3, §11.4; HG-NFR-004).
///
/// Çerez, kimlik deposu ve HTTP önbelleği kullanmaz; yönlendirmeleri izlemez.
/// Grup adı, takma ad, davet kodu, üye anahtarı ya da adres loglanmaz.
public struct HatimGroupClient: HatimGroupService {
    static let timeout: TimeInterval = 15
    static let liveTimeout: TimeInterval = 86_400

    private let root: URL
    private let session: URLSession
    private let liveSession: URLSession

    public init(apiBaseURL: URL, session: URLSession = HatimGroupClient.makeSession(),
                liveSession: URLSession = HatimGroupClient.makeSession(live: true)) {
        self.root = apiBaseURL.appending(path: "public/v1/hatim-groups", directoryHint: .notDirectory)
        self.session = session
        self.liveSession = liveSession
    }

    /// `live`: açık grup ekranının bağlantısı; sessiz kaldığı için istek zaman aşımına bağlı değildir.
    public static func makeSession(live: Bool = false) -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpAdditionalHeaders = nil
        configuration.waitsForConnectivity = false
        configuration.timeoutIntervalForRequest = live ? liveTimeout : timeout
        configuration.timeoutIntervalForResource = live ? liveTimeout : timeout
        return URLSession(configuration: configuration, delegate: HatimGroupNoRedirectDelegate(), delegateQueue: nil)
    }

    // MARK: - HatimGroupService

    public func create(
        memberKey: String,
        name: String,
        nickname: String,
        startsOn: DayKey,
        term: HatimGroupTerm
    ) async throws(HatimGroupError) -> HatimGroup {
        let payload = HatimGroupCreatePayload(
            memberKey: memberKey,
            name: name,
            nickname: nickname,
            startsOn: startsOn,
            term: term
        )
        let request = try makeRequest(method: "POST", url: root, credential: nil, body: payload)
        let (data, response) = try await send(request)
        guard response.statusCode == 201 || response.statusCode == 200 else {
            throw mapProblem(data: data, response: response)
        }
        return try decodeGroup(from: data)
    }

    public func preview(code: String) async throws(HatimGroupError) -> HatimGroupPreview {
        let url = root.appending(path: "preview", directoryHint: .notDirectory)
        let request = try makeRequest(
            method: "POST",
            url: url,
            credential: nil,
            body: HatimGroupPreviewPayload(code: code)
        )
        let (data, response) = try await send(request)
        guard response.statusCode == 200 else {
            throw mapProblem(data: data, response: response)
        }
        guard let preview = try? JSONDecoder().decode(HatimGroupPreview.self, from: data) else {
            throw .server
        }
        return preview
    }

    public func join(memberKey: String, code: String, nickname: String) async throws(HatimGroupError) -> HatimGroup {
        let url = root.appending(path: "join", directoryHint: .notDirectory)
        let payload = HatimGroupJoinPayload(memberKey: memberKey, code: code, nickname: nickname)
        let request = try makeRequest(method: "POST", url: url, credential: nil, body: payload)
        let (data, response) = try await send(request)
        guard response.statusCode == 200 || response.statusCode == 201 else {
            throw mapProblem(data: data, response: response)
        }
        return try decodeGroup(from: data)
    }

    public func fetch(_ credential: HatimGroupCredential, version: Int?) async throws(HatimGroupError) -> HatimGroup? {
        let url = try groupURL(credential.id)
        var request = makeBaseRequest(method: "GET", url: url, credential: credential)
        if let version {
            request.setValue("\"\(version)\"", forHTTPHeaderField: "If-None-Match")
        }
        let (data, response) = try await send(request)
        switch response.statusCode {
        case 200:
            return try decodeGroup(from: data)
        case 304 where version != nil:
            return nil
        case 304:
            throw .server
        default:
            throw mapProblem(data: data, response: response)
        }
    }

    public func perform(_ action: HatimGroupAction, _ credential: HatimGroupCredential) async throws(HatimGroupError) -> HatimGroup {
        let request: URLRequest
        switch action {
        case let .claim(juz, member, round):
            let url = try groupURL(credential.id, segments: ["claims"])
            let body = HatimGroupClaimPayload(round: round, juz: juz, memberId: member)
            request = try makeRequest(method: "POST", url: url, credential: credential, body: body)

        case let .transfer(juz, member, round):
            let url = try groupURL(credential.id, segments: ["juz", String(juz)])
            let body = HatimGroupTransferPayload(round: round, memberId: member)
            request = try makeRequest(method: "PUT", url: url, credential: credential, body: body)

        case let .release(juz, round):
            let url = try groupURL(
                credential.id,
                segments: ["juz", String(juz)],
                query: [URLQueryItem(name: "round", value: String(round))]
            )
            request = makeBaseRequest(method: "DELETE", url: url, credential: credential)

        case let .setRead(read, juz, round):
            let url = try groupURL(
                credential.id,
                segments: ["juz", String(juz), "read"],
                query: [URLQueryItem(name: "round", value: String(round))]
            )
            request = makeBaseRequest(method: read ? "PUT" : "DELETE", url: url, credential: credential)

        case let .startRound(from, startsOn, term):
            let url = try groupURL(credential.id, segments: ["rounds"])
            let body = HatimGroupStartRoundPayload(fromRound: from, startsOn: startsOn, term: term)
            request = try makeRequest(method: "POST", url: url, credential: credential, body: body)

        case let .edit(name, term):
            let url = try groupURL(credential.id)
            let body = HatimGroupEditPayload(name: name, term: term)
            request = try makeRequest(method: "PATCH", url: url, credential: credential, body: body)

        case .renewCode:
            let url = try groupURL(credential.id, segments: ["code"])
            request = makeBaseRequest(method: "POST", url: url, credential: credential)

        case let .rename(nickname):
            let url = try groupURL(credential.id, segments: ["members", "me"])
            let body = HatimGroupRenamePayload(nickname: nickname)
            request = try makeRequest(method: "PATCH", url: url, credential: credential, body: body)

        case let .remove(member):
            guard member != "me" else { throw .server }
            let url = try groupURL(credential.id, segments: ["members", member])
            request = makeBaseRequest(method: "DELETE", url: url, credential: credential)

        case let .transferFounder(member):
            let url = try groupURL(credential.id, segments: ["founder"])
            let body = HatimGroupFounderPayload(memberId: member)
            request = try makeRequest(method: "PUT", url: url, credential: credential, body: body)
        }

        let (data, response) = try await send(request)
        guard response.statusCode == 200 else {
            throw mapProblem(data: data, response: response)
        }
        return try decodeGroup(from: data)
    }

    public func leave(_ credential: HatimGroupCredential) async throws(HatimGroupError) {
        let url = try groupURL(credential.id, segments: ["members", "me"])
        let request = makeBaseRequest(method: "DELETE", url: url, credential: credential)
        try await sendExpectingNoContent(request)
    }

    public func delete(_ credential: HatimGroupCredential) async throws(HatimGroupError) {
        let url = try groupURL(credential.id)
        let request = makeBaseRequest(method: "DELETE", url: url, credential: credential)
        try await sendExpectingNoContent(request)
    }

    public func report(_ reason: HatimGroupReportReason, _ credential: HatimGroupCredential) async throws(HatimGroupError) {
        let url = try groupURL(credential.id, segments: ["report"])
        let request = try makeRequest(
            method: "POST",
            url: url,
            credential: credential,
            body: HatimGroupReportPayload(reason: reason)
        )
        try await sendExpectingNoContent(request)
    }

    public func changes(_ credential: HatimGroupCredential) -> AsyncStream<Int> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            guard let url = try? groupURL(credential.id, segments: ["live"]),
                  var parts = URLComponents(url: url, resolvingAgainstBaseURL: false)
            else { return continuation.finish() }
            parts.scheme = parts.scheme == "http" ? "ws" : "wss"
            guard let address = parts.url else { return continuation.finish() }
            var request = makeBaseRequest(method: "GET", url: address, credential: credential)
            request.timeoutInterval = Self.liveTimeout

            let socket = liveSession.webSocketTask(with: request)
            socket.maximumMessageSize = 1_024
            let reader = Task {
                // Beklenmeyen ileti de bağlantıyı bitirir; ekran aralıklı yenilemeyle sürer.
                while let message = try? await socket.receive(), case .string(let text) = message,
                      let change = try? JSONDecoder().decode(HatimGroupChange.self, from: Data(text.utf8)) {
                    continuation.yield(change.version)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in
                reader.cancel()
                socket.cancel(with: .goingAway, reason: nil)
            }
            socket.resume()
        }
    }

    // MARK: - Yardımcılar

    private func groupURL(
        _ id: String,
        segments: [String] = [],
        query: [URLQueryItem] = []
    ) throws(HatimGroupError) -> URL {
        guard Self.isSafeSegment(id), segments.allSatisfy(Self.isSafeSegment) else {
            throw .server
        }
        var url = root.appending(component: id, directoryHint: .notDirectory)
        for segment in segments {
            url = url.appending(component: segment, directoryHint: .notDirectory)
        }
        if !query.isEmpty {
            guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
                throw .server
            }
            components.queryItems = query
            guard let resolved = components.url else {
                throw .server
            }
            url = resolved
        }
        return url
    }

    private static func isSafeSegment(_ segment: String) -> Bool {
        !segment.isEmpty && segment != "." && segment != ".." && !segment.contains("/")
    }

    private func makeBaseRequest(method: String, url: URL, credential: HatimGroupCredential?) -> URLRequest {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: Self.timeout)
        request.httpMethod = method
        request.httpShouldHandleCookies = false
        if let credential {
            request.setValue("Bearer \(credential.memberKey)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    private func makeRequest<Body: Encodable>(
        method: String,
        url: URL,
        credential: HatimGroupCredential?,
        body: Body
    ) throws(HatimGroupError) -> URLRequest {
        var request = makeBaseRequest(method: method, url: url, credential: credential)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let encoded = try? encoder.encode(body) else {
            throw .server
        }
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = encoded
        return request
    }

    private func send(_ request: URLRequest) async throws(HatimGroupError) -> (Data, HTTPURLResponse) {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request, delegate: HatimGroupNoRedirectDelegate())
        } catch {
            throw Self.mapTransportError(error)
        }
        guard let http = response as? HTTPURLResponse else {
            throw .server
        }
        return (data, http)
    }

    private func sendExpectingNoContent(_ request: URLRequest) async throws(HatimGroupError) {
        let (data, response) = try await send(request)
        guard response.statusCode == 204 else {
            throw mapProblem(data: data, response: response)
        }
    }

    private func decodeGroup(from data: Data) throws(HatimGroupError) -> HatimGroup {
        guard let group = try? JSONDecoder().decode(HatimGroup.self, from: data),
              group.hasValidServerInvariants
        else {
            throw .server
        }
        return group
    }

    private func mapProblem(data: Data, response: HTTPURLResponse) -> HatimGroupError {
        let retryHeader = response.value(forHTTPHeaderField: "Retry-After")
            .flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .flatMap { $0 >= 0 ? $0 : nil }

        guard let problem = try? JSONDecoder().decode(HatimGroupProblemPayload.self, from: data),
              let typeCode = problem.type?.split(separator: "/").last.map(String.init)
        else {
            if response.statusCode == 429 {
                return .rateLimited(retryAfter: retryHeader)
            }
            return .server
        }

        switch typeCode {
        case "group-gone":
            return .gone
        case "invalid-code":
            return .invalidCode
        case "founder-only":
            return .founderOnly
        case "owner-only":
            return .ownerOnly
        case "juz-taken":
            guard let juz = problem.juz, let group = problem.group, group.hasValidServerInvariants else {
                return .server
            }
            return .juzTaken(juz, group)
        case "juz-read":
            guard let group = problem.group, group.hasValidServerInvariants else {
                return .server
            }
            return .juzRead(group)
        case "stale-round":
            guard let group = problem.group, group.hasValidServerInvariants else {
                return .server
            }
            return .staleRound(group)
        case "nickname-taken":
            return .nicknameTaken
        case "group-full":
            return .groupFull
        case "founder-must-transfer":
            return .founderMustTransfer
        case "round-active":
            return .roundActive
        case "text-rejected":
            guard let field = problem.field, !field.isEmpty else {
                return .server
            }
            return .textRejected(field: field)
        case "validation":
            if let field = problem.field, field == "name" || field == "nickname" {
                return .textRejected(field: field)
            }
            return .server
        case "rate-limited":
            let retry = retryHeader ?? problem.retryAfter.flatMap { $0 >= 0 ? $0 : nil }
            return .rateLimited(retryAfter: retry)
        default:
            return .server
        }
    }

    private static func mapTransportError(_ error: any Error) -> HatimGroupError {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet,
                 .networkConnectionLost,
                 .cannotFindHost,
                 .cannotConnectToHost,
                 .dnsLookupFailed,
                 .timedOut,
                 .dataNotAllowed,
                 .internationalRoamingOff,
                 .callIsActive:
                return .offline
            default:
                return .server
            }
        }
        return .server
    }
}

private final class HatimGroupNoRedirectDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

private struct HatimGroupChange: Decodable {
    let version: Int
}

private struct HatimGroupProblemPayload: Decodable {
    let type: String?
    let juz: [Int]?
    let group: HatimGroup?
    let field: String?
    let retryAfter: Int?
}

private struct HatimGroupCreatePayload: Encodable {
    let memberKey: String
    let name: String
    let nickname: String
    let startsOn: DayKey
    let term: HatimGroupTerm
}

private struct HatimGroupPreviewPayload: Encodable {
    let code: String
}

private struct HatimGroupJoinPayload: Encodable {
    let memberKey: String
    let code: String
    let nickname: String
}

private struct HatimGroupClaimPayload: Encodable {
    let round: Int
    let juz: [Int]
    let memberId: String?
}

private struct HatimGroupTransferPayload: Encodable {
    let round: Int
    let memberId: String
}

private struct HatimGroupStartRoundPayload: Encodable {
    let fromRound: Int
    let startsOn: DayKey
    let term: HatimGroupTerm
}

private struct HatimGroupEditPayload: Encodable {
    let name: String?
    let term: HatimGroupTerm?
}

private struct HatimGroupRenamePayload: Encodable {
    let nickname: String
}

private struct HatimGroupFounderPayload: Encodable {
    let memberId: String
}

private struct HatimGroupReportPayload: Encodable {
    let reason: HatimGroupReportReason
}
