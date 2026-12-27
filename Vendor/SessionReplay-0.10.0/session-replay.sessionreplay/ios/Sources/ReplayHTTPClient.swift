import Foundation

/// Use in place of URLSession for async data requests. The host owns the session.
@MainActor public final class ReplayHTTPClient {
  typealias Report = (String, String, Int?, Int, String?, NetworkExchange?) -> Void
  private let session: URLSession
  private let sessionID: () -> String?
  private let rules: () -> NetworkContent
  private let report: Report

  public convenience init(session: URLSession = .shared) {
    self.init(
      session: session, sessionID: { SessionReplay.networkSession },
      rules: { SessionReplay.networkContent }, report: SessionReplay.recordAutomaticNetwork)
  }

  init(
    session: URLSession, sessionID: @escaping () -> String?,
    rules: @escaping () -> NetworkContent = { .none }, report: @escaping Report
  ) {
    self.session = session
    self.sessionID = sessionID
    self.rules = rules
    self.report = report
  }

  public func data(from url: URL, delegate: URLSessionTaskDelegate? = nil) async throws -> (
    Data, URLResponse
  ) {
    try await data(for: URLRequest(url: url), delegate: delegate)
  }

  public func data(for request: URLRequest, delegate: URLSessionTaskDelegate? = nil) async throws
    -> (Data, URLResponse)
  {
    try await measure(request) { try await session.data(for: request, delegate: delegate) }
  }

  func measure(_ request: URLRequest, send: () async throws -> (Data, URLResponse)) async throws
    -> (Data, URLResponse)
  {
    let rules = rules()
    guard rules.network, let id = sessionID(), let url = request.url,
      let origin = NetworkContent.origin(url)
    else { return try await send() }
    let method = request.httpMethod ?? "GET"
    let start = ProcessInfo.processInfo.systemUptime
    func elapsed() -> Int { Int((ProcessInfo.processInfo.systemUptime - start) * 1000) }
    let result: (Data, URLResponse)
    do { result = try await send() } catch {
      let ms = elapsed()
      let content = rules.any ? await Self.content(rules, request, nil) : nil
      if sessionID() == id { report(method, origin, nil, ms, "network_error", content) }
      throw error
    }
    let ms = elapsed()
    let status = (result.1 as? HTTPURLResponse)?.statusCode
    guard rules.any else {
      if sessionID() == id { report(method, origin, status, ms, nil, nil) }
      return result
    }
    // The app gets its answer now; scrubbing happens off the main thread.
    Task {
      let content = await Self.content(rules, request, result)
      if sessionID() == id { report(method, origin, status, ms, nil, content) }
    }
    return result
  }

  private nonisolated static func content(
    _ rules: NetworkContent, _ request: URLRequest, _ result: (Data, URLResponse)?
  ) async -> NetworkExchange {
    var out = NetworkExchange()
    out.reqHeaders = rules.headers { request.value(forHTTPHeaderField: $0) }
    let response = result?.1 as? HTTPURLResponse
    if let response { out.resHeaders = rules.headers { response.value(forHTTPHeaderField: $0) } }
    guard let url = request.url, rules.allows(url) else { return out }
    out.url = NetworkContent.address(url)
    // Streamed uploads (httpBodyStream) are sent once and stay unread.
    if let body = request.httpBody, !body.isEmpty {
      out.reqBody = rules.body(body, request.value(forHTTPHeaderField: "Content-Type"))
    }
    if let data = result?.0, let response, rules.allows(response.url) {
      out.resBody = rules.body(data, response.value(forHTTPHeaderField: "Content-Type"))
    }
    return out
  }
}
