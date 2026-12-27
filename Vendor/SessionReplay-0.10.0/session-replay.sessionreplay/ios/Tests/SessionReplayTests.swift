import UIKit
import XCTest

@testable import SessionReplay

final class SessionReplayTests: XCTestCase {
  @MainActor func testAC212_12TheAppsOwnVersionAndBuildNumber() throws {
    let app = SessionReplay.version(of: [
      "CFBundleShortVersionString": "2.4.1", "CFBundleVersion": "318",
    ])
    XCTAssertEqual(app.release, "2.4.1")
    XCTAssertEqual(app.build, "318")
    XCTAssertNil(SessionReplay.version(of: nil).build)
    let recorder = Recorder(
      key: "pk_test", base: URL(string: "https://c.test")!, window: UIWindow(), release: "2.4.1",
      build: "318")
    defer { recorder.stop() }
    recorder.rotateSession()
    XCTAssertEqual(recorder.wire.build, "318", "Also after the user signs out")
    recorder.wire.viewportWidth = 1
    recorder.wire.viewportHeight = 1
    recorder.wire.build = "3 18"
    recorder.wire.lifecycle("foreground", at: 1)
    let batch = try XCTUnwrap(recorder.wire.batch(at: 1))
    let sent = try JSONSerialization.jsonObject(with: batch) as? Wire.Object
    XCTAssertNil((sent?["sdk"] as? Wire.Object)?["build"], "An odd one is left out")
  }

  @MainActor func testAC212_07IncompleteMaskScan() {
    let reader = LayoutReader()
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    window.isHidden = false
    defer { window.isHidden = true }
    let password = UITextField(frame: window.bounds)
    password.isSecureTextEntry = true
    window.addSubview(password)
    XCTAssertTrue(reader.excluded(password, maskAllInputs: false))
    for _ in 0...1000 { window.addSubview(UIView(frame: window.bounds)) }
    XCTAssertNil(reader.privateRects(in: window))
    XCTAssertNil(reader.captureVisual(window))
  }

  @MainActor func testAC212_08PlaceholderUserIds() {
    for id in [
      "", "  ", "0", " 0 ", "-1", "null", "NULL", "(null)", "undefined", "NaN", "nil", "none",
      "false", "[object Object]", "00000000-0000-0000-0000-000000000000",
      String(repeating: "x", count: 257),
    ] { XCTAssertNil(SessionReplay.cleanUserId(id), id) }
    for id in ["10", "00", "u0", "nullable", "120"] {
      XCTAssertEqual(SessionReplay.cleanUserId(id), id)
    }
    XCTAssertEqual(SessionReplay.cleanUserId(" u1 "), "u1")
  }

  func testAC213_08FrameStats() {
    var stats = FrameStats()
    XCTAssertNil(stats.tick(1, interval: 0.032))
    let result = stats.tick(6, interval: 0.7)
    XCTAssertEqual(result?["frames"] as? Int, 2)
    XCTAssertEqual(result?["frozen"] as? Int, 1)
    XCTAssertEqual(result?["slow"] as? Int, 1)
    XCTAssertEqual(stats.count, 0)
  }

  func testAC212_01Config() throws {
    let config = try JSONDecoder().decode(
      Configuration.self,
      from: Data(#"{"enabled":true,"sampleRate":0.25,"autocapture":{"clicks":false}}"#.utf8))
    XCTAssertTrue(config.accepts(0.2))
    XCTAssertFalse(config.accepts(0.25))
    XCTAssertFalse(Configuration(enabled: false, sampleRate: 1, autocapture: nil).accepts(0))
  }
  @MainActor func testAC212_02Layout() throws {
    let root = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 700))
    root.isHidden = false
    defer { root.isHidden = true }
    let reader = LayoutReader()
    let field = UITextField(frame: CGRect(x: 10, y: 20, width: 100, height: 40))
    field.text = "SECRET"
    root.addSubview(field)
    let label = UILabel(frame: CGRect(x: 20, y: 100, width: 180, height: 44))
    label.text = "SECRET"
    root.addSubview(label)
    XCTAssertFalse(reader.allowsTouch(field))
    XCTAssertTrue(reader.allowsTouch(label))
    let layout = reader.read(root)
    XCTAssertTrue(layout.boxes.contains { $0.kind == .label })
    reader.blocked.add(label)
    XCTAssertFalse(reader.allowsTouch(label))
    XCTAssertFalse(reader.read(root).boxes.contains { $0.kind == .label })
    var wire = Wire()
    wire.frame(layout, at: 100)
    XCTAssertFalse(
      String(decoding: try XCTUnwrap(wire.batch(at: 120)), as: UTF8.self).contains("SECRET"))
  }
  func testAC212_03Envelope() throws {
    var wire = Wire()
    let layout = Layout(
      width: 390, height: 700, boxes: [.init(x: 20, y: 60, w: 220, h: 50, kind: .button)])
    wire.frame(layout, at: 1000)
    wire.frame(layout, at: 1100)
    wire.tap(x: 20, y: 60, at: 2000)
    let data = try XCTUnwrap(wire.batch(at: 2500))
    let obj = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? Wire.Object)
    XCTAssertEqual(obj["seq"] as? Int, 0)
    XCTAssertEqual((obj["records"] as? [Wire.Object])?.count, 5)
    XCTAssertNil(wire.batch(at: 3000))
    XCTAssertEqual(wire.seq, 1)
  }

  @MainActor func testAC212_06VisualCaptureAndRichTelemetry() throws {
    let root = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    root.backgroundColor = .systemGreen
    root.isHidden = false
    defer { root.isHidden = true }
    let secret = UIView(frame: CGRect(x: 10, y: 10, width: 80, height: 40))
    secret.backgroundColor = .red
    root.addSubview(secret)
    let reader = LayoutReader()
    reader.blocked.add(secret)
    let captured = try XCTUnwrap(reader.captureVisual(root))
    XCTAssertEqual(captured.1, "image/jpeg")
    XCTAssertFalse(captured.0.isEmpty)

    var wire = Wire()
    wire.release = "2.0.0"
    wire.build = "318"
    wire.language = "tr-TR"
    wire.timezone = "Europe/Istanbul"
    wire.userId = "usr_99"
    wire.screenFrame(width: 390, height: 844, imageData: captured.0, mimeType: captured.1, at: 1000)
    wire.screenFrame(width: 390, height: 844, imageData: captured.0, mimeType: captured.1, at: 1200)
    wire.screen("Tenants?token=abc", at: 1300)
    wire.tap(x: 50, y: 50, at: 1400)
    wire.tap(x: 52, y: 51, at: 1500)
    wire.tap(x: 53, y: 52, at: 1600)
    wire.customEvent("payment_sent", properties: ["ok": true], at: 1700)
    wire.error(message: "Boom", stack: "frame1", source: "ios", at: 1800)
    wire.console(level: "warn", message: "Cache miss", at: 1850)
    wire.network(
      method: "get", url: "https://api.example.com/v1/me?secret=1", status: 502, durationMs: 210,
      error: nil, size: 128, at: 1900)

    let data = try XCTUnwrap(wire.batch(at: 2000))
    let obj = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? Wire.Object)
    XCTAssertEqual((obj["sdk"] as? Wire.Object)?["version"] as? String, "0.10.0")
    XCTAssertEqual((obj["sdk"] as? Wire.Object)?["release"] as? String, "2.0.0")
    XCTAssertEqual((obj["sdk"] as? Wire.Object)?["build"] as? String, "318")
    XCTAssertEqual((obj["user"] as? Wire.Object)?["id"] as? String, "usr_99")
    let records = try XCTUnwrap(obj["records"] as? [Wire.Object])
    let names = records.compactMap { $0["name"] as? String }
    XCTAssertTrue(names.contains("$pageview"))
    XCTAssertTrue(names.contains("$rage_click"))
    XCTAssertTrue(names.contains("payment_sent"))
    XCTAssertTrue(names.contains("$error"))
    XCTAssertTrue(names.contains("$request_failed"))
    let raw = String(decoding: data, as: UTF8.self)
    XCTAssertFalse(raw.contains("secret=1"))
    XCTAssertTrue(raw.contains("sr/screen@1"))
    XCTAssertTrue(raw.contains("sr/network@1"))
    XCTAssertEqual(Wire.appleModelName("iPhone17,1"), "iPhone 16 Pro")
    XCTAssertEqual(
      Wire.userAgent(isPad: false, model: "iPhone 16 Pro", osVersion: "18.2"),
      "SessionReplay-iPhone/0.10.0 (Apple; iPhone 16 Pro; iOS 18.2)")
  }
}

private final class CollectorStub: URLProtocol {
  static let attempts = XCTestExpectation(description: "retry once")
  static var count = 0
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func startLoading() {
    let url = request.url!
    XCTAssertEqual(url.path, "/i/v1/batch")
    XCTAssertEqual(request.httpMethod, "POST")
    XCTAssertEqual(request.value(forHTTPHeaderField: "X-SR-Project-Key"), "pk_test")
    Self.count += 1
    let response = HTTPURLResponse(
      url: url, statusCode: Self.count == 1 ? 503 : 202, httpVersion: nil, headerFields: nil)!
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocolDidFinishLoading(self)
    Self.attempts.fulfill()
  }
  override func stopLoading() {}
}

extension SessionReplayTests {
  @MainActor func testAC212_03Retry() async {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [CollectorStub.self]
    CollectorStub.attempts.expectedFulfillmentCount = 2
    let window = UIWindow()
    let recorder = Recorder(
      key: "pk_test", base: URL(string: "https://collector.invalid")!, window: window,
      configuration: config)
    defer { recorder.stop() }
    recorder.wire.frame(Layout(width: 390, height: 700), at: recorder.now)
    recorder.flush()
    XCTAssertNil(recorder.upload)
    XCTAssertEqual(recorder.wire.seq, 0)
    // Simulate the sampling timer installed only after a positive configuration.
    recorder.timer = Timer(timeInterval: 60, repeats: false) { _ in }
    recorder.flush()
    await fulfillment(of: [CollectorStub.attempts], timeout: 5)
    await recorder.upload?.value
    XCTAssertEqual(recorder.wire.seq, 1)
    XCTAssertTrue(recorder.pending.isEmpty)
  }
}

private final class APIStub: URLProtocol {
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func startLoading() {
    let url = request.url!
    XCTAssertEqual(url.path, "/private")
    XCTAssertEqual(url.query, "q=secret")
    let response = HTTPURLResponse(url: url, statusCode: 403, httpVersion: nil, headerFields: nil)!
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: Data([42]))
    client?.urlProtocolDidFinishLoading(self)
  }
  override func stopLoading() {}
}

extension SessionReplayTests {
  // AC-213-09
  @MainActor func testAC213_09NetworkPrivacyAndRotation() async throws {
    var id = "first"
    var events: [(String, String, Int?, Int, String?)] = []
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [APIStub.self]
    let session = URLSession(configuration: config)
    defer { session.invalidateAndCancel() }
    let client = ReplayHTTPClient(session: session, sessionID: { id }) { method, url, status, ms, error, _ in
      events.append((method, url, status, ms, error))
    }
    let url = URL(string: "https://user:pass@example.org:8443/private?q=secret#x")!
    let request = URLRequest(url: url)
    let response = HTTPURLResponse(url: url, statusCode: 403, httpVersion: nil, headerFields: nil)!
    let result = try await client.data(for: request)
    XCTAssertEqual(result.0, Data([42]))
    XCTAssertEqual(events.first?.1, "https://example.org:8443")
    XCTAssertEqual(events.first?.2, 403)
    do {
      _ = try await client.measure(request) { throw URLError(.timedOut) }
      XCTFail()
    } catch { XCTAssertEqual((error as? URLError)?.code, .timedOut) }
    XCTAssertEqual(events.last?.4, "network_error")
    _ = try await client.measure(request) { id = "second"; return (Data(), response) }
    XCTAssertEqual(events.count, 2)
  }

  @MainActor func testAC213_13ContentWhenTheProjectAllowsIt() async throws {
    let rules = try JSONDecoder().decode(
      NetworkContent.self,
      from: Data(
        #"{"bodies":true,"bodyUrls":[],"headers":["content-type","authorization"]}"#.utf8))
    var contents: [NetworkExchange?] = []
    let client = ReplayHTTPClient(session: .shared, sessionID: { "a" }, rules: { rules }) {
      contents.append($5)
    }
    var request = URLRequest(
      url: URL(string: "https://u:p@api.test/users/10000000146/o?token=x")!)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = Data(#"{"password":"p1"}"#.utf8)
    let headers = ["Content-Type": "application/json", "Authorization": "top-secret"]
    let response = HTTPURLResponse(
      url: request.url!, statusCode: 200, httpVersion: nil, headerFields: headers)!
    func send(_ request: URLRequest, _ answer: String) async throws -> NetworkExchange {
      let count = contents.count
      let result = try await client.measure(request) { (Data(answer.utf8), response) }
      XCTAssertEqual(result.0, Data(answer.utf8))
      for _ in 0..<200 where contents.count == count { try await Task.sleep(nanoseconds: 5_000_000) }
      return try XCTUnwrap(XCTUnwrap(contents.last))
    }
    let content = try await send(request, #"{"email":"a@b.com"}"#)
    XCTAssertEqual(content.url, "https://api.test/users/[redacted:tckn]/o")
    XCTAssertEqual(content.reqBody, #"{"password":"[redacted]"}"#)
    XCTAssertEqual(content.resBody, #"{"email":"[redacted]"}"#)
    XCTAssertEqual(content.resHeaders, ["content-type": "application/json"])
    let long = try await send(
      request, "{\"v\":\"" + String(repeating: "a", count: NetworkContent.limit * 3) + "\"}")
    XCTAssertEqual(long.resBody, "[redacted]")
    let plain = try await send(URLRequest(url: URL(string: "http://api.test/a")!), "{}")
    XCTAssertNil(plain.url)
    XCTAssertNil(plain.resBody)
    var wire = Wire()
    wire.viewportWidth = 100
    wire.viewportHeight = 100
    wire.network(
      method: "GET", url: "https://api.test", status: 200, durationMs: 1, error: nil, size: nil,
      content: content, at: 1)
    let sent = String(decoding: try XCTUnwrap(wire.batch(at: 1)), as: UTF8.self)
    XCTAssertTrue(sent.contains("resBody"))
    XCTAssertFalse(sent.contains("top-secret"))
  }

  func testAC213_13ScrubsAndMatchesLikeTheWebSDK() throws {
    let file = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent("docs/specs/fixtures/network-content.json")
    let cases = try XCTUnwrap(
      JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
    let rules = NetworkContent(
      network: true, bodies: true, headers: [], urls: [],
      keys: try XCTUnwrap(cases["redactKeys"] as? [String]))
    for item in try XCTUnwrap(cases["bodies"] as? [[String: Any]]) {
      let out = rules.body(Data((item["raw"] as! String).utf8), item["type"] as? String)
      if let json = item["json"] as? NSDictionary {
        let parsed = try JSONSerialization.jsonObject(with: Data(XCTUnwrap(out).utf8))
        XCTAssertEqual(parsed as? NSDictionary, json)
      } else {
        XCTAssertEqual(out, item["text"] as? String)
      }
    }
    for item in try XCTUnwrap(cases["urls"] as? [[String: Any]]) {
      let rules = NetworkContent(
        network: true, bodies: true, headers: [], urls: item["allow"] as! [String], keys: [])
      XCTAssertEqual(
        rules.allows(URL(string: item["url"] as! String)), item["ok"] as? Bool, "\(item)")
    }
    XCTAssertFalse(try JSONDecoder().decode(NetworkContent.self, from: Data("{}".utf8)).any)
    XCTAssertFalse(
      try JSONDecoder().decode(NetworkContent.self, from: Data(#"{"bodies":true}"#.utf8)).any)
  }
}

extension SessionReplayTests {
  /// Average colour of the captured frame around a point, as (red, green, blue).
  @MainActor private func pixel(_ reader: LayoutReader, _ window: UIWindow, _ point: CGPoint)
    throws -> (Int, Int, Int)
  {
    let image = try XCTUnwrap(
      UIImage(data: try XCTUnwrap(reader.captureVisual(window, maskAllInputs: false)).0)?.cgImage)
    var out = [UInt8](repeating: 0, count: 4)
    let context = try XCTUnwrap(
      CGContext(
        data: &out, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    let scale = CGFloat(image.width) / window.bounds.width
    let area = CGRect(x: point.x * scale - 2, y: point.y * scale - 2, width: 4, height: 4)
    context.draw(
      try XCTUnwrap(image.cropping(to: area)), in: CGRect(x: 0, y: 0, width: 1, height: 1))
    return (Int(out[0]), Int(out[1]), Int(out[2]))
  }

  @MainActor private func whiteWindow() -> UIWindow {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 780))
    window.backgroundColor = .white
    window.isHidden = false
    return window
  }

  @MainActor private func secret(_ frame: CGRect) -> UIView {
    let view = UIView(frame: frame)
    view.backgroundColor = .red
    return view
  }

  @MainActor func testAC212_09BlockedViewHidesOverflowingChildren() throws {
    let window = whiteWindow()
    defer { window.isHidden = true }
    let reader = LayoutReader()
    // A container without a size of its own still shows its children.
    let empty = UIView(frame: CGRect(x: 20, y: 20, width: 0, height: 0))
    empty.addSubview(secret(CGRect(x: 0, y: 0, width: 100, height: 60)))
    let small = UIView(frame: CGRect(x: 20, y: 200, width: 40, height: 40))
    small.addSubview(secret(CGRect(x: 0, y: 0, width: 200, height: 40)))
    for view in [empty, small] {
      window.addSubview(view)
      reader.blocked.add(view)
    }
    let open = secret(CGRect(x: 20, y: 400, width: 100, height: 60))
    window.addSubview(open)
    RunLoop.main.run(until: Date().addingTimeInterval(0.1))
    XCTAssertGreaterThan(try pixel(reader, window, CGPoint(x: 70, y: 50)).1, 200)
    XCTAssertGreaterThan(try pixel(reader, window, CGPoint(x: 190, y: 220)).1, 200)
    let shown = try pixel(reader, window, CGPoint(x: 70, y: 430))
    XCTAssertGreaterThan(shown.0, 200)
    XCTAssertLessThan(shown.1, 120)
  }

  func testAC213_15PersonalTextIsTold() throws {
    let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent("docs/specs/fixtures/screen-text.json")
    let cases = try XCTUnwrap(
      JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: [String]])
    for text in try XCTUnwrap(cases["hidden"]) {
      XCTAssertTrue(NetworkContent.personal(text), text)
    }
    for text in try XCTUnwrap(cases["shown"]) {
      XCTAssertFalse(NetworkContent.personal(text), text)
    }
  }

  @MainActor func testAC213_15PersonalTextIsCovered() throws {
    let window = whiteWindow()
    defer { window.isHidden = true }
    let reader = LayoutReader()
    let phone = UILabel(frame: CGRect(x: 20, y: 20, width: 200, height: 40))
    phone.text = "0532 123 45 67"
    let title = UILabel(frame: CGRect(x: 20, y: 100, width: 200, height: 40))
    title.text = "Kira takvimi"
    window.addSubview(phone)
    window.addSubview(title)
    RunLoop.main.run(until: Date().addingTimeInterval(0.1))
    XCTAssertEqual(reader.privateRects(in: window), [phone.frame])
    XCTAssertEqual(reader.privateRects(in: window, maskAllText: true), [phone.frame, title.frame])
    XCTAssertTrue(reader.allowsTouch(phone))
    XCTAssertEqual(TapTarget(id: "pay", label: "Öde")?.unnamed?.selector, "#pay")
    XCTAssertNil(TapTarget(id: "pay", label: "Öde")?.unnamed?.label)
    XCTAssertNil(TapTarget(id: nil, label: "Ayşe Yılmaz")?.unnamed)
  }

  @MainActor func testAC212_09MaskFollowsAnimation() throws {
    let window = whiteWindow()
    defer { window.isHidden = true }
    let reader = LayoutReader()
    let moving = secret(CGRect(x: 0, y: 20, width: 100, height: 60))
    let fading = secret(CGRect(x: 0, y: 200, width: 100, height: 60))
    for view in [moving, fading] {
      window.addSubview(view)
      reader.blocked.add(view)
    }
    RunLoop.main.run(until: Date().addingTimeInterval(0.1))
    UIView.animate(withDuration: 60, delay: 0, options: .curveLinear) {
      moving.frame.origin.x = 280
      fading.alpha = 0
    }
    RunLoop.main.run(until: Date().addingTimeInterval(0.2))
    let rects = try XCTUnwrap(reader.privateRects(in: window))
    // On screen both are still near where they started; the model is already at the end.
    XCTAssertTrue(rects.contains { $0.contains(CGPoint(x: 50, y: 50)) })
    XCTAssertTrue(rects.contains { $0.contains(CGPoint(x: 330, y: 50)) })
    XCTAssertTrue(rects.contains { $0.contains(CGPoint(x: 50, y: 230)) })
  }

  @MainActor func testAC212_09RevealedPasswordStaysMasked() {
    let reader = LayoutReader()
    let field = UITextField()
    field.isSecureTextEntry = false
    XCTAssertFalse(reader.excluded(field, maskAllInputs: false))
    for type in [UITextContentType.password, .newPassword, .oneTimeCode] {
      field.textContentType = type
      XCTAssertTrue(reader.excluded(field, maskAllInputs: false))
    }
  }

  @MainActor func testAC212_11ScreensAreNamedByTheAppOrTheirClass() throws {
    final class TenantsViewController: UIViewController {}
    final class DetailController: UIViewController {}
    let tenants = TenantsViewController()
    let nav = UINavigationController(rootViewController: tenants)
    let plain = UIViewController()
    plain.tabBarItem.title = "Ayarlar"
    let tabs = UITabBarController()
    tabs.viewControllers = [nav, plain]
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    window.rootViewController = tabs
    window.isHidden = false
    defer { window.isHidden = true }
    window.layoutIfNeeded()
    let recorder = Recorder(key: "pk_test", base: URL(string: "https://c.test")!, window: window)
    func seen() -> String {
      recorder.trackScreen(in: window)
      return recorder.wire.currentPath
    }
    XCTAssertEqual(seen(), "/Tenants")
    tabs.selectedIndex = 1
    XCTAssertEqual(seen(), "/Ayarlar")
    // The app's name is not taken back by the class, and is there again after a detour.
    recorder.wire.screen("/settings", at: 1)
    recorder.givenName = "/settings"
    XCTAssertEqual(seen(), "/settings")
    XCTAssertEqual(seen(), "/settings")
    tabs.selectedIndex = 0
    XCTAssertEqual(seen(), "/Tenants")
    tabs.selectedIndex = 1
    XCTAssertEqual(seen(), "/settings")
    tabs.selectedIndex = 0
    nav.pushViewController(DetailController(), animated: false)
    XCTAssertEqual(seen(), "/Detail")
    XCTAssertEqual(recorder.wire.pageviews, 6)
    // An alert is not a screen.
    tabs.present(
      UIAlertController(title: "Silinsin mi?", message: nil, preferredStyle: .alert),
      animated: false)
    XCTAssertEqual(seen(), "/Detail")
    // A new session starts on the open screen.
    recorder.rotateSession()
    XCTAssertEqual(seen(), "/Detail")
    XCTAssertEqual(recorder.wire.pageviews, 1)

    XCTAssertEqual(LayoutReader.screenName("UIHostingController<CartView>"), "Cart")
    for type in [
      "UIViewController", "UIHostingController<AnyView>",
      "UIHostingController<ModifiedContent<AnyView, RootModifier>>",
    ] { XCTAssertNil(LayoutReader.screenName(type), type) }
  }

  @MainActor func testAC212_10TabBarItemsAreKnownByTheirTitle() throws {
    let tabs = UITabBarController()
    tabs.viewControllers = ["Kiracılar", "Ayarlar"].map {
      let vc = UIViewController()
      vc.tabBarItem = UITabBarItem(title: $0, image: UIImage(systemName: "house"), tag: 0)
      return vc
    }
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    window.rootViewController = tabs
    window.isHidden = false
    defer { window.isHidden = true }
    window.layoutIfNeeded()
    let bar = tabs.tabBar.convert(tabs.tabBar.bounds, to: window)
    var names = Set<String>()
    for x in stride(from: bar.minX + 5, to: bar.maxX, by: 10) {
      let point = CGPoint(x: x, y: bar.minY + 25)
      if let view = window.hitTest(point, with: nil),
        let label = LayoutReader().tapTarget(view)?.label
      {
        names.insert(label)
      }
    }
    XCTAssertEqual(names, ["Kiracılar", "Ayarlar"])
  }

  @MainActor func testAC212_10TapTargetNamesControls() throws {
    let reader = LayoutReader()
    let button = UIButton(type: .custom)
    button.setTitle(" Ödemeye  geç ", for: .normal)
    let icon = UIView()
    button.addSubview(icon)
    XCTAssertEqual(reader.tapTarget(icon)?.selector, "button[aria-label=\"Ödemeye geç\"]")
    button.accessibilityIdentifier = "pay.button"
    XCTAssertEqual(reader.tapTarget(icon)?.selector, "#pay\\.button")
    XCTAssertEqual(reader.tapTarget(icon)?.label, "Ödemeye geç")

    let control = UIControl()
    let first = UILabel()
    first.text = "Ayşe Yılmaz"
    control.addSubview(first)
    XCTAssertEqual(reader.tapTarget(first)?.label, "Ayşe Yılmaz")
    reader.blocked.add(first)
    XCTAssertNil(reader.tapTarget(control))
    let cell = UITableViewCell()
    let text = UILabel()
    text.text = "Ayşe Yılmaz"
    cell.contentView.addSubview(text)
    XCTAssertNil(reader.tapTarget(text))
    cell.accessibilityIdentifier = "tenant_row"
    XCTAssertEqual(reader.tapTarget(text), TapTarget(id: "tenant_row", label: nil))
    XCTAssertNil(reader.tapTarget(UIView()))
    XCTAssertNil(TapTarget.clean("ayse@example.com"))
    XCTAssertNil(TapTarget.clean("0532 123 45 67"))

    var wire = Wire()
    wire.frame(Layout(width: 390, height: 700, boxes: []), at: 1000)
    for i in 0..<3 { wire.tap(x: 9, y: 9, target: reader.tapTarget(button), at: 1100 + Int64(i)) }
    let json = String(decoding: try XCTUnwrap(wire.batch(at: 2000)), as: UTF8.self)
    XCTAssertEqual(json.components(separatedBy: "\"label\":\"Ödemeye geç\"").count, 5)
  }
}
