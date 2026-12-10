import Foundation
import VakitKit
import Synchronization

/// Ağa çıkmayan sahte HTTP sunucusu (RC-T04, RC-NFR-006).
///
/// Her `StubServer` kendine özgü bir `https://<uuid>.example.com` kökü alır; `StubURLProtocol`
/// istekleri host üzerinden doğru sunucuya yönlendirir. Böylece paralel çalışan testler
/// paylaşılan durumda çakışmaz.
final class StubServer: Sendable {
    struct Response: Sendable {
        var status: Int = 200
        var headers: [String: String] = [:]
        var body = Data()
        /// Yanıt verilmeden önce beklenecek süre (zaman aşımı testleri için).
        var delay: Duration = .zero
        /// Ayarlıysa yanıt yerine bu hata döner (ör. `.notConnectedToInternet`).
        var error: URLError.Code?

        static func ok(_ body: Data, headers: [String: String] = [:], delay: Duration = .zero) -> Response {
            Response(status: 200, headers: headers, body: body, delay: delay)
        }

        static func status(_ code: Int, headers: [String: String] = [:]) -> Response {
            Response(status: code, headers: headers)
        }

        static func failure(_ code: URLError.Code, delay: Duration = .zero) -> Response {
            Response(delay: delay, error: code)
        }
    }

    struct RecordedRequest: Sendable {
        let url: URL
        let method: String
        let headers: [String: String]
        let allowsConstrainedNetworkAccess: Bool
        let timeoutInterval: TimeInterval

        var path: String { url.path }
    }

    typealias Handler = @Sendable (URLRequest) -> Response

    private struct State {
        var routes: [String: Handler] = [:]
        var requests: [RecordedRequest] = []
    }

    let host: String
    let baseURL: URL
    private let state = Mutex(State())

    init() {
        host = "\(UUID().uuidString.lowercased()).example.com"
        baseURL = URL(string: "https://\(host)")!
        StubURLProtocol.register(self)
    }

    /// Verilen yol için sabit bir yanıt tanımlar.
    func respond(to path: String, with response: Response) {
        respond(to: path) { _ in response }
    }

    /// Verilen yol için isteğe göre yanıt üreten bir işleyici tanımlar.
    func respond(to path: String, handler: @escaping Handler) {
        state.withLock { $0.routes[path] = handler }
    }

    var requests: [RecordedRequest] {
        state.withLock { $0.requests }
    }

    func requests(to path: String) -> [RecordedRequest] {
        requests.filter { $0.path == path }
    }

    /// Yalnızca bu sunucuya yönlenen, `RemoteConfigClient` ile aynı anonim yapılandırmaya sahip oturum.
    func makeSession(timeouts: RemoteConfigClient.Timeouts = .standard) -> URLSession {
        let configuration = RemoteConfigClient.makeSessionConfiguration(timeouts: timeouts)
        configuration.protocolClasses = [StubURLProtocol.self]
        // Tur süresinden bağımsız: zaman aşımı testleri URLSession'ın kendi kaynak zaman aşımına yarışmasın.
        configuration.timeoutIntervalForResource = 30
        return URLSession(configuration: configuration)
    }

    fileprivate func handle(_ request: URLRequest) -> Response {
        let url = request.url!
        let recorded = RecordedRequest(
            url: url,
            method: request.httpMethod ?? "GET",
            headers: request.allHTTPHeaderFields ?? [:],
            allowsConstrainedNetworkAccess: request.allowsConstrainedNetworkAccess,
            timeoutInterval: request.timeoutInterval
        )
        let handler = state.withLock { state -> Handler? in
            state.requests.append(recorded)
            return state.routes[url.path]
        }
        return handler?(request) ?? .status(404)
    }
}

/// `StubServer` kayıtlı host'lara giden istekleri yakalayan `URLProtocol`.
final class StubURLProtocol: URLProtocol, @unchecked Sendable {
    private static let servers = Mutex([String: StubServer]())

    fileprivate static func register(_ server: StubServer) {
        servers.withLock { $0[server.host] = server }
    }

    private static func server(for request: URLRequest) -> StubServer? {
        guard let host = request.url?.host else { return nil }
        return servers.withLock { $0[host] }
    }

    private let cancelled = Mutex(false)

    override class func canInit(with request: URLRequest) -> Bool {
        server(for: request) != nil
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let server = Self.server(for: request) else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotFindHost))
            return
        }
        let response = server.handle(request)
        let deliver: @Sendable () -> Void = { [self] in
            guard !cancelled.withLock({ $0 }) else { return }
            self.deliver(response)
        }
        if response.delay == .zero {
            deliver()
        } else {
            let seconds = Double(response.delay.components.seconds)
                + Double(response.delay.components.attoseconds) / 1e18
            DispatchQueue.global().asyncAfter(deadline: .now() + seconds, execute: deliver)
        }
    }

    override func stopLoading() {
        cancelled.withLock { $0 = true }
    }

    private func deliver(_ response: StubServer.Response) {
        if let code = response.error {
            client?.urlProtocol(self, didFailWithError: URLError(code))
            return
        }
        let http = HTTPURLResponse(
            url: request.url!,
            statusCode: response.status,
            httpVersion: "HTTP/1.1",
            headerFields: response.headers
        )!
        client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
        if !response.body.isEmpty {
            client?.urlProtocol(self, didLoad: response.body)
        }
        client?.urlProtocolDidFinishLoading(self)
    }
}
