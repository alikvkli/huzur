import Foundation
import Synchronization

/// Metrik testleri için sahte `URLProtocol` (RC-NFR-006). Ağa çıkmaz.
///
/// Paralel testler birbirini etkilemesin diye her test kendi benzersiz host'unu kaydeder;
/// istekler host'a göre ilgili `Stub`'a yönlendirilir. Gerçek API adresi kullanılmaz.
final class MetricsStubURLProtocol: URLProtocol, @unchecked Sendable {
    enum Reply: Sendable {
        case status(Int)
        case failure(URLError.Code)
    }

    struct Recorded: Sendable {
        let request: URLRequest
        let body: Data

        /// Gövdenin JSON nesnesi olarak çözümü.
        func jsonObject() throws -> [String: Any] {
            let object = try JSONSerialization.jsonObject(with: body)
            guard let dictionary = object as? [String: Any] else {
                throw URLError(.cannotParseResponse)
            }
            return dictionary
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

        /// Sıradaki yanıtı verir; liste biterse son yanıt tekrar kullanılır (yoksa 204).
        fileprivate func handle(_ recorded: Recorded) -> Reply {
            state.withLock { state in
                state.requests.append(recorded)
                if state.replies.count > 1 { return state.replies.removeFirst() }
                return state.replies.first ?? .status(204)
            }
        }
    }

    private static let registry = Mutex<[String: Stub]>([:])

    /// Benzersiz bir `.invalid` host'u için sahte sunucu kaydeder.
    static func register(replies: [Reply] = [.status(204)]) -> Stub {
        let host = "\(UUID().uuidString.lowercased()).metrics.test.invalid"
        let stub = Stub(baseURL: URL(string: "https://\(host)")!, replies: replies)
        registry.withLock { $0[host] = stub }
        return stub
    }

    /// Sahte protokolü kullanan, kalıcı durum tutmayan oturum.
    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MetricsStubURLProtocol.self]
        return URLSession(configuration: configuration)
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

        let recorded = Recorded(request: request, body: Self.readBody(of: request))
        switch stub.handle(recorded) {
        case let .status(code):
            let response = HTTPURLResponse(url: url, statusCode: code, httpVersion: "HTTP/1.1", headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocolDidFinishLoading(self)
        case let .failure(code):
            client?.urlProtocol(self, didFailWithError: URLError(code))
        }
    }

    override func stopLoading() {}

    /// `URLProtocol` içinde gövde genellikle `httpBodyStream` olarak gelir.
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
