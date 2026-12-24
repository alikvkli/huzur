import UIKit

struct Configuration: Decodable {
  struct Auto: Decodable { let clicks: Bool? }
  let enabled: Bool
  let sampleRate: Double
  let autocapture: Auto?
  var devtools: NetworkContent? = nil
  func accepts(_ draw: Double) -> Bool { enabled && sampleRate <= 1 && draw < sampleRate }
}

@MainActor public enum SessionReplay {
  private static var current: Recorder?
  private static var pendingUserId: String?
  private static var pendingTraits: [String: Any]?
  static let reader = LayoutReader()

  /// Active session ID, or `nil` when not recording.
  public static var sessionId: String? { current?.wire.id }

  /// Call only after consent, with the active scene's window.
  ///
  /// E-mail addresses, phone, card, IBAN and national ID numbers in UIKit texts are always covered
  /// on the device. Names cannot be told from other words: cover them with `block(_:)`, or every
  /// text with `maskAllText`, which also sends no names of tapped controls. `wireframeOnly` sends
  /// grey boxes instead of the screen; prefer `maskAllText`.
  public static func start(
    projectKey: String,
    window: UIWindow,
    endpoint: String = "https://replay-collector.cloudkit.com.tr",
    release: String? = nil,
    maskAllInputs: Bool = true,
    wireframeOnly: Bool = false,
    maskAllText: Bool = false
  ) {
    stop()
    guard !projectKey.isEmpty, let url = URL(string: endpoint), url.scheme == "https",
      url.host != nil, url.query == nil, url.fragment == nil
    else { return }
    let resolvedRelease =
      release ?? (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)
    let recorder = Recorder(
      key: projectKey, base: url, window: window, release: resolvedRelease,
      maskAllInputs: maskAllInputs, wireframeOnly: wireframeOnly, maskAllText: maskAllText)
    recorder.wire.userId = pendingUserId
    recorder.wire.userTraits = pendingTraits
    current = recorder
    recorder.start()
  }

  /// Report time to interactive measured by the host app.
  public static func recordTiming(startup: Bool, milliseconds: Int) {
    guard let r = current, r.timer != nil, r.visible, (1...60000).contains(milliseconds) else { return }
    r.performance([startup ? "startupMs" : "transitionMs": milliseconds])
  }

  /// Records a screen/route transition (`$pageview`). The name is kept for the open view controller
  /// and used again whenever it comes back.
  public static func screen(_ name: String) {
    guard let recorder = current else { return }
    recorder.givenName = name
    if recorder.timer != nil, recorder.visible { recorder.wire.screen(name, at: recorder.now) }
  }

  #if DEBUG
    private static var warnedUserId = false
  #endif

  /// AC-212-08: the id to record, or nil when it names nobody. What a missing id turns into on
  /// its way here would join strangers into one user.
  static func cleanUserId(_ id: String) -> String? {
    let clean = id.trimmingCharacters(in: .whitespacesAndNewlines)
    let nobody: Set<String> = [
      "0", "-1", "null", "(null)", "undefined", "nan", "nil", "none", "false", "[object object]",
      "00000000-0000-0000-0000-000000000000",
    ]
    return clean.isEmpty || clean.count > 256 || nobody.contains(clean.lowercased()) ? nil : clean
  }

  /// Associates the session with an opaque, non-PII user ID (max 256 chars).
  /// Ids that name nobody, such as `0` or `null`, are ignored.
  public static func identify(_ userId: String, traits: [String: Any]? = nil) {
    guard let clean = cleanUserId(userId) else {
      #if DEBUG
        if !warnedUserId {
          NSLog(
            "%@",
            "SessionReplay: identify() ignored an id that names nobody (empty, \"0\", \"null\", ...). Pass the user's own id after sign-in and call reset() on sign-out.")
        }
        warnedUserId = true
      #endif
      return
    }
    let safeTraits = traits?.filter { $0.value is String || $0.value is Int || $0.value is Double || $0.value is Bool }
    pendingUserId = clean
    pendingTraits = safeTraits
    current?.wire.userId = clean
    current?.wire.userTraits = safeTraits
  }

  /// Ends the user-linked session and starts a fresh anonymous session.
  public static func reset() {
    let hadUser = pendingUserId != nil || current?.wire.userId != nil
    pendingUserId = nil
    pendingTraits = nil
    guard let recorder = current, hadUser else { return }
    recorder.rotateSession()
  }

  /// Records a custom product event. Do not include PII.
  public static func track(_ name: String, properties: [String: Any]? = nil) {
    guard let recorder = current, recorder.timer != nil, recorder.visible else { return }
    recorder.wire.customEvent(name, properties: properties, at: recorder.now)
  }

  /// Reports an error into Issues and the Developer → Console timeline.
  public static func captureError(_ error: Error, source: String = "ios") {
    captureError(message: String(describing: error), stack: Thread.callStackSymbols.joined(separator: "\n"), source: source)
  }

  /// Reports a custom error message and optional stack trace.
  public static func captureError(message: String, stack: String? = nil, source: String = "ios") {
    guard let recorder = current, recorder.timer != nil, recorder.visible else { return }
    recorder.wire.error(message: message, stack: stack, source: source, at: recorder.now)
  }

  /// Records a mobile log entry in Developer → Console.
  public static func log(_ level: String, _ message: String) {
    guard let recorder = current, recorder.timer != nil, recorder.visible else { return }
    recorder.wire.console(level: level, message: message, at: recorder.now)
  }

  /// Records an HTTP request in Developer → Network (and `$request_failed` on failures).
  public static func recordNetwork(
    method: String, url: String, status: Int? = nil, durationMs: Int? = nil,
    error: String? = nil, size: Int? = nil
  ) {
    guard let recorder = current, recorder.timer != nil, recorder.visible else { return }
    recorder.wire.network(
      method: method, url: url, status: status, durationMs: durationMs, error: error, size: size,
      at: recorder.now)
  }

  /// Exclude this view and its descendants before adding it to the window.
  public static func block(_ view: UIView) { reader.blocked.add(view) }

  /// Discard pending data on logout or withdrawal of consent.
  public static func stop() {
    current?.stop()
    current = nil
  }
}

@MainActor final class Recorder: NSObject {
  let key: String, base: URL
  let maskAllInputs: Bool, wireframeOnly: Bool, maskAllText: Bool
  weak var window: UIWindow?
  var wire = Wire()
  var timer: Timer?
  var content = NetworkContent.none
  var configTask: Task<Void, Never>?
  var upload: Task<Void, Never>?
  var pending: [Data] = []
  var lastFlush = Date()
  let touches = TapObserver(target: nil, action: nil)
  let client: URLSession
  var now: Int64 { Int64(Date().timeIntervalSince1970 * 1000) }

  init(
    key: String,
    base: URL,
    window: UIWindow,
    release: String? = nil,
    maskAllInputs: Bool = true,
    wireframeOnly: Bool = false,
    maskAllText: Bool = false,
    configuration: URLSessionConfiguration = .ephemeral
  ) {
    self.key = key
    self.base = base
    self.window = window
    self.maskAllInputs = maskAllInputs
    self.wireframeOnly = wireframeOnly
    self.maskAllText = maskAllText
    configuration.httpShouldSetCookies = false
    configuration.timeoutIntervalForRequest = 10
    client = URLSession(configuration: configuration)
    super.init()
    configureWireMetadata(&wire, release: release)
  }

  private func configureWireMetadata(_ target: inout Wire, release: String?) {
    target.release = release
    target.language = Locale.preferredLanguages.first ?? Locale.current.identifier
    target.timezone = TimeZone.current.identifier
    target.manufacturer = "Apple"
    target.deviceModel = Self.detectDeviceModel()
    target.osVersion = UIDevice.current.systemVersion
    let screen = window?.screen ?? UIScreen.main
    target.screenWidth = Int(screen.nativeBounds.width)
    target.screenHeight = Int(screen.nativeBounds.height)
  }

  private static func detectDeviceModel() -> String {
    var sys = utsname()
    uname(&sys)
    let raw = withUnsafePointer(to: &sys.machine) {
      $0.withMemoryRebound(to: CChar.self, capacity: Int(_SYS_NAMELEN)) {
        String(cString: $0)
      }
    }
    let env = ProcessInfo.processInfo.environment
    if raw == "arm64" || raw == "x86_64" || raw == "i386" {
      if let simName = env["SIMULATOR_DEVICE_NAME"], !simName.isEmpty { return simName }
      if let simId = env["SIMULATOR_MODEL_IDENTIFIER"], !simId.isEmpty {
        return Wire.appleModelName(simId)
      }
      return UIDevice.current.model
    }
    return Wire.appleModelName(raw)
  }

  var displayLink: CADisplayLink?
  var frames = FrameStats()
  var previousTick: Double?

  func performance(_ payload: Wire.Object) {
    guard wire.estimatedBytes < 400_000 else { return }
    wire.replay(6, now, ["plugin": "sr/mobile-performance@1", "payload": payload])
  }

  @objc func tick(_ link: CADisplayLink) {
    guard visible else { previousTick = nil; frames = FrameStats(); return }
    defer { previousTick = link.timestamp }
    guard let last = previousTick else { return }
    if let sample = frames.tick(link.timestamp, interval: link.timestamp - last) {
      performance(sample)
    }
  }

  func rotateSession() {
    previousTick = nil
    frames = FrameStats()
    flush()
    let prevPath = wire.currentPath
    let rel = wire.release
    var next = Wire()
    configureWireMetadata(&next, release: rel)
    next.currentPath = prevPath
    wire = next
  }

  func start() {
    guard
      var url = URLComponents(
        url: base.appendingPathComponent("i/v1/config"), resolvingAgainstBaseURL: false)
    else { return }
    url.queryItems = [URLQueryItem(name: "pk", value: key)]
    guard let endpoint = url.url else { return }
    configTask = Task {
      do {
        let (data, response) = try await client.data(from: endpoint)
        guard !Task.isCancelled, (response as? HTTPURLResponse)?.statusCode == 200 else { return }
        let config = try JSONDecoder().decode(Configuration.self, from: data)
        guard config.accepts(Double.random(in: 0..<1)) else { return }
        content = config.devtools ?? .none
        if config.autocapture?.clicks == true {
          touches.maskAllInputs = maskAllInputs
          touches.cancelsTouchesInView = false
          touches.delaysTouchesBegan = false
          touches.delaysTouchesEnded = false
          touches.handler = { [weak self] touch in self?.touch(touch) }
          window?.addGestureRecognizer(touches)
        }
        displayLink = CADisplayLink(target: self, selector: #selector(tick(_:)))
        displayLink?.add(to: .main, forMode: .common)
        timer = Timer.scheduledTimer(
          timeInterval: 0.6, target: self, selector: #selector(sample), userInfo: nil, repeats: true
        )
        NotificationCenter.default.addObserver(
          self, selector: #selector(onBackground), name: UIApplication.willResignActiveNotification,
          object: nil)
        NotificationCenter.default.addObserver(
          self, selector: #selector(onForeground),
          name: UIApplication.didBecomeActiveNotification, object: nil)
        sample()
      } catch { return }
    }
  }

  @objc func onBackground() {
    displayLink?.isPaused = true
    previousTick = nil
    frames = FrameStats()
    wire.lifecycle("background", at: now)
    flush()
  }

  @objc func onForeground() {
    displayLink?.isPaused = false
    wire.lifecycle("foreground", at: now)
  }

  var visible: Bool {
    guard let window, !window.isHidden, window.alpha > 0, window.bounds.width > 0,
      window.bounds.height > 0
    else { return false }
    return window.windowScene?.activationState == .foregroundActive
  }

  func touch(_ touch: UITouch) {
    guard visible, let window, let view = touch.view,
      SessionReplay.reader.allowsTouch(view, maskAllInputs: maskAllInputs),
      wire.estimatedBytes < 400_000
    else { return }
    let point = touch.location(in: window)
    var target = wireframeOnly ? nil : SessionReplay.reader.tapTarget(view)
    if maskAllText { target = target?.unnamed }
    wire.tap(x: Int(point.x), y: Int(point.y), target: target, at: now)
  }

  /// The app's name for the screen that is open, until `trackScreen` knows which one that is.
  var givenName: String?
  private let givenNames = NSMapTable<UIViewController, NSString>.weakToStrongObjects()
  private weak var trackedController: UIViewController?

  /// AC-212-11: a screen is reported when another view controller is on top. A name the app gave
  /// stands above the name of the class.
  func trackScreen(in window: UIWindow) {
    if let active = SessionReplay.reader.activeScreen(in: window) {
      if let name = givenName {
        givenNames.setObject(name as NSString, forKey: active.controller)
        trackedController = active.controller
      } else if active.controller !== trackedController {
        trackedController = active.controller
        let given = givenNames.object(forKey: active.controller) as String?
        if let name = given ?? active.name { wire.screen(name, at: now) }
      }
    }
    if let name = givenName { wire.screen(name, at: now) }
    givenName = nil
    // A session starts on a screen, even on one without a name.
    if wire.pageviews == 0 { wire.screen(wire.currentPath, at: now) }
  }

  @objc func sample() {
    guard let window else {
      stop()
      return
    }
    guard visible else { return }
    trackScreen(in: window)
    if wire.estimatedBytes >= 400_000 || Date().timeIntervalSince(lastFlush) >= 5 { flush() }
    guard wire.estimatedBytes < 400_000 else { return }
    if wireframeOnly {
      wire.frame(SessionReplay.reader.read(window), at: now)
    } else if let (imgData, mime) = SessionReplay.reader.captureVisual(
      window, maskAllInputs: maskAllInputs, maskAllText: maskAllText)
    {
      wire.screenFrame(
        width: Int(window.bounds.width), height: Int(window.bounds.height),
        imageData: imgData, mimeType: mime, at: now)
    }
  }

  @objc func flush() {
    guard timer != nil, pending.count < 4, let batch = wire.batch(at: now) else { return }
    lastFlush = Date()
    pending.append(batch)
    guard upload == nil else { return }
    upload = Task {
      defer { upload = nil }
      while !Task.isCancelled, let data = pending.first {
        var req = URLRequest(url: base.appendingPathComponent("i/v1/batch"))
        req.httpMethod = "POST"
        req.setValue(key, forHTTPHeaderField: "X-SR-Project-Key")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(
          Wire.userAgent(
            isPad: UIDevice.current.userInterfaceIdiom == .pad,
            model: wire.deviceModel,
            osVersion: wire.osVersion),
          forHTTPHeaderField: "User-Agent")
        for attempt in 0...1 {
          if Task.isCancelled { return }
          let result = try? await client.upload(for: req, from: data)
          if Task.isCancelled { return }
          let status = (result?.1 as? HTTPURLResponse)?.statusCode ?? 0
          if [401, 403].contains(status) {
            stop()
            return
          }
          if status > 0 && status < 500 && status != 429 { break }
          if attempt == 0 { try? await Task.sleep(nanoseconds: 1_000_000_000) }
        }
        if !Task.isCancelled { pending.removeFirst() }
      }
    }
  }

  func stop() {
    configTask?.cancel()
    displayLink?.invalidate()
    displayLink = nil
    timer?.invalidate()
    timer = nil
    NotificationCenter.default.removeObserver(self)
    window?.removeGestureRecognizer(touches)
    touches.handler = nil
    upload?.cancel()
    client.invalidateAndCancel()
    pending = []
    wire = Wire()
  }
}

extension SessionReplay {
  static var networkContent: NetworkContent { current?.content ?? .none }

  static func recordAutomaticNetwork(
    method: String, url: String, status: Int?, durationMs: Int, error: String?,
    content: NetworkExchange?
  ) {
    guard let recorder = current, recorder.timer != nil, recorder.visible else { return }
    recorder.wire.network(
      method: method, url: url, status: status, durationMs: durationMs, error: error, size: nil,
      content: content, at: recorder.now)
  }

  static var networkSession: String? {
    guard let r = current, r.timer != nil, r.visible else { return nil }
    return r.wire.id
  }
}
