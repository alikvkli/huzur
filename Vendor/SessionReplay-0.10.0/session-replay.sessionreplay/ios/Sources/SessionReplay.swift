import UIKit

struct Configuration: Decodable {
  struct Auto: Decodable { let clicks: Bool? }
  /// SPEC-221 §2: there while the project asks for feedback.
  struct Feedback: Decodable { let question: String? }
  let enabled: Bool
  let sampleRate: Double
  let autocapture: Auto?
  var feedback: Feedback? = nil
  var devtools: NetworkContent? = nil
  var tests: [Experiment] { enabled ? experiments?.list ?? [] : [] }
  var experiments: Experiments? = nil
  var remembered: [Experiment.Rule] { enabled ? watch?.list ?? [] : [] }
  var watch: Watch? = nil
  var surveys: Surveys? = nil

  struct Watch: Decodable {
    let list: [Experiment.Rule]
    init(from decoder: Decoder) throws {
      list = (try? [Experiment.Rule](from: decoder)) ?? []
    }
  }

  /// A test this version cannot read is left out; it must not stop the recording.
  struct Experiments: Decodable {
    struct One: Decodable {
      let value: Experiment?
      init(from decoder: Decoder) throws { value = try? Experiment(from: decoder) }
    }
    let list: [Experiment]
    init(from decoder: Decoder) throws {
      list = ((try? [One](from: decoder)) ?? []).compactMap(\.value)
    }
  }

  /// A survey this version cannot read is left out.
  struct Surveys: Decodable {
    struct One: Decodable {
      let value: Survey?
      init(from decoder: Decoder) throws { value = try? Survey(from: decoder) }
    }
    let list: [Survey]
    init(from decoder: Decoder) throws {
      list = ((try? [One](from: decoder)) ?? []).compactMap(\.value)
    }
  }
  func accepts(_ draw: Double) -> Bool { enabled && sampleRate <= 1 && draw < sampleRate }
}

@MainActor public enum SessionReplay {
  private static var current: Recorder?
  private static var pendingUserId: String?
  private static var pendingTraits: [String: Any]?
  static let reader = LayoutReader()
  static let experiments = Experiments.onDisk()
  private static var startedWith: [String] = []

  /// Active session ID, or `nil` when not recording.
  public static var sessionId: String? { current?.wire.id }

  /// Call only after consent, with the active scene's window.
  ///
  /// E-mail addresses, phone, card, IBAN and national ID numbers in UIKit texts are always covered
  /// on the device. Names cannot be told from other words: cover them with `block(_:)`, or every
  /// text with `maskAllText`, which also sends no names of tapped controls. `wireframeOnly` sends
  /// grey boxes instead of the screen; prefer `maskAllText`.
  ///
  /// `release` and `build` are the app's own version and build number (`CFBundleShortVersionString`
  /// and `CFBundleVersion`) when left out.
  ///
  /// `captureForms` tells which field of a screen holds people up; never what they typed. Call
  /// `formSent()` where the form has arrived.
  ///
  /// `surveys` shows the surveys that are live in the panel, over the app.
  public static func start(
    projectKey: String,
    window: UIWindow,
    endpoint: String = "https://replay-collector.cloudkit.com.tr",
    release: String? = nil,
    build: String? = nil,
    maskAllInputs: Bool = true,
    wireframeOnly: Bool = false,
    maskAllText: Bool = false,
    captureForms: Bool = true,
    surveys: Bool = true
  ) {
    halt()
    if startedWith != [projectKey, endpoint] { experiments.clear() }
    startedWith = [projectKey, endpoint]
    experiments.begin()
    guard !projectKey.isEmpty, let url = URL(string: endpoint), url.scheme == "https",
      url.host != nil, url.query == nil, url.fragment == nil
    else {
      experiments.update([])
      return
    }
    let app = version(of: Bundle.main.infoDictionary)
    let recorder = Recorder(
      key: projectKey, base: url, window: window, release: release ?? app.release,
      build: build ?? app.build,
      maskAllInputs: maskAllInputs, wireframeOnly: wireframeOnly, maskAllText: maskAllText)
    recorder.captureForms = captureForms
    if surveys { recorder.surveys = Surveys.onDisk() }
    recorder.wire.userId = pendingUserId
    recorder.wire.userTraits = pendingTraits
    current = recorder
    connect(recorder)
    recorder.start()
  }

  /// AC-212-12: what the app says about itself, alike in debug and release builds.
  static func version(of info: [String: Any]?) -> (release: String?, build: String?) {
    (info?["CFBundleShortVersionString"] as? String, info?["CFBundleVersion"] as? String)
  }

  private static func connect(_ recorder: Recorder) {
    experiments.place = { [weak recorder] in
      recorder.map {
        .init(
          device: UIDevice.current.userInterfaceIdiom == .pad ? "tablet" : "mobile",
          language: String((Locale.preferredLanguages.first ?? "").prefix(2)).lowercased(),
          path: $0.openPath, release: $0.release, build: $0.build)
      }
    }
    experiments.session = { [weak recorder] in recorder?.wire.id }
    experiments.emit = { [weak recorder] in recorder?.experiment($0) ?? false }
    experiments.refresh = { [weak recorder] in recorder?.refreshExperiments() }
  }

  /// The variant this installation sees, or `nil`: show the app as it is. Reading it is what
  /// counts the visitor, so call it only where the change is shown.
  public static func variant(_ experiment: String) -> String? { experiments.variant(experiment) }

  /// What the running tests say a text, a switch or a number of the app should be, or `fallback`.
  /// Read it by name once, and every later test on it is made in the panel, without a new version of
  /// the app. The answer has the type of `fallback`. Reading it counts the visitor as `variant` does.
  public static func value(_ name: String, _ fallback: String) -> String {
    typed(experiments.value(name), fallback)
  }

  public static func value(_ name: String, _ fallback: Bool) -> Bool {
    typed(experiments.value(name), fallback)
  }

  public static func value(_ name: String, _ fallback: Double) -> Double {
    typed(experiments.value(name), fallback)
  }

  /// A number with a fraction is not an `Int`: then this is `fallback`.
  public static func value(_ name: String, _ fallback: Int) -> Int {
    typed(experiments.value(name), fallback)
  }

  static func typed(_ found: Experiment.Value?, _ fallback: String) -> String {
    if case .text(let value)? = found { return value }
    return fallback
  }
  static func typed(_ found: Experiment.Value?, _ fallback: Bool) -> Bool {
    if case .flag(let value)? = found { return value }
    return fallback
  }
  static func typed(_ found: Experiment.Value?, _ fallback: Double) -> Double {
    if case .number(let value)? = found { return value }
    return fallback
  }
  static func typed(_ found: Experiment.Value?, _ fallback: Int) -> Int {
    if case .number(let value)? = found, let whole = Int(exactly: value) { return whole }
    return fallback
  }

  /// Calls back once, as soon as `variant` and `value` can answer; also when there is nothing to answer.
  /// Never called without `start`, so do not hold a screen back for it.
  public static func onExperiments(_ callback: @escaping @MainActor () -> Void) {
    experiments.whenReady(callback)
  }

  /// Shows a variant in this run of the app without counting it, also before the test has started.
  /// For trying it out; `nil` goes back.
  public static func previewVariant(_ experiment: String, _ variant: String?) {
    experiments.force(experiment, variant)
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
    experiments.viewed(Wire.normalizePath(name))
    recorder.givenName = name
    if recorder.timer != nil, recorder.visible { recorder.moved(to: name) }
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
    experiments.did(name)
    guard let recorder = current, recorder.timer != nil, recorder.visible else { return }
    recorder.wire.customEvent(name, properties: properties, at: recorder.now)
    recorder.surveys?.did(name, at: recorder.wire.currentPath)
  }

  /// Opens the feedback form over the app; call it from a button of your own. False when it stays
  /// closed: the project does not ask for feedback, or the session is not recorded.
  @discardableResult
  public static func openFeedback() -> Bool { openFeedback(after: nil) }

  /// `after`: the secret of the message whose reply is answered.
  @discardableResult
  static func openFeedback(after: String?) -> Bool {
    guard let r = current, let asked = r.feedback, r.timer != nil, r.visible, let window = r.window
    else { return false }
    FeedbackForm.show(over: window, question: asked.question) {
      sendFeedback(mood: $0, comment: $1, after: after)
    }
    return true
  }

  /// For a form of the app's own. `mood` is `bad`, `ok` or `good`; one of the two is enough. E-mail
  /// addresses, phone, card, IBAN and ID numbers in the comment are covered on the device.
  @discardableResult
  public static func sendFeedback(mood: String? = nil, comment: String? = nil) -> Bool {
    sendFeedback(mood: mood, comment: comment, after: nil)
  }

  @discardableResult
  static func sendFeedback(mood: String?, comment: String?, after: String?) -> Bool {
    guard let r = current, r.feedback != nil, r.timer != nil,
      var props = feedbackProps(mood: mood, comment: comment, after: after)
    else { return false }
    props["reply"] = r.replies.key()
    r.wire.event("$feedback", props, at: r.now)
    r.flush()
    return true
  }

  static func feedbackProps(
    mood: String?, comment: String?, after: String? = nil
  ) -> [String: Any]? {
    var props: [String: Any] = [:]
    if let mood, FeedbackForm.moods.contains(mood) { props["mood"] = mood }
    let text = (comment ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    if !text.isEmpty {
      props["comment"] = NetworkContent.covered(String(text.prefix(FeedbackForm.longest)))
    }
    if props.isEmpty { return nil }
    props["after"] = after
    return props
  }

  /// Call where the form on the open screen has arrived, after the server took it: without this no
  /// form counts as completed.
  public static func formSent() {
    guard let r = current, r.timer != nil, r.captureForms else { return }
    if r.forms.send(path: r.openPath, pv: max(1, r.wire.pageviews), at: r.now) { r.reportForms() }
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
    halt()
    Replies.onDisk.clear()
    experiments.clear()
  }

  private static func halt() {
    FeedbackForm.dismiss()
    SurveyForm.dismiss()
    ReplyCard.dismiss()
    current?.stop()
    current = nil
  }
}

@MainActor final class Recorder: NSObject {
  let key: String, base: URL
  let maskAllInputs: Bool, wireframeOnly: Bool, maskAllText: Bool
  let release: String?, build: String?
  weak var window: UIWindow?
  var wire = Wire()
  var timer: Timer?
  var content = NetworkContent.none
  var feedback: Configuration.Feedback?
  var captureForms = true
  var surveys: Surveys?
  let replies = Replies.onDisk
  var forms = FormLog()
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
    build: String? = nil,
    maskAllInputs: Bool = true,
    wireframeOnly: Bool = false,
    maskAllText: Bool = false,
    configuration: URLSessionConfiguration = .ephemeral
  ) {
    self.key = key
    self.base = base
    self.window = window
    self.release = release
    self.build = build
    self.maskAllInputs = maskAllInputs
    self.wireframeOnly = wireframeOnly
    self.maskAllText = maskAllText
    configuration.httpShouldSetCookies = false
    configuration.timeoutIntervalForRequest = 10
    client = URLSession(configuration: configuration)
    super.init()
    configureWireMetadata(&wire)
  }

  private func configureWireMetadata(_ target: inout Wire) {
    target.release = release
    target.build = build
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

  func moved(to name: String) {
    if Wire.normalizePath(name) != wire.currentPath || wire.pageviews == 0 {
      reportForms()
      forms = FormLog()
    }
    wire.screen(name, at: now)
    surveys?.page(wire.currentPath)
  }

  func reportForms() {
    guard wire.estimatedBytes < 400_000, let event = forms.take(at: now) else { return }
    wire.event("$form", event, at: now)
  }

  /// SwiftUI's fields are these views too.
  @objc func typing(_ note: Notification) {
    guard let view = note.object as? UIView, view.window === window else { return }
    switch note.name {
    case UITextField.textDidBeginEditingNotification, UITextView.textDidBeginEditingNotification:
      if let input = SessionReplay.reader.input(view, unnamed: maskAllText || wireframeOnly) {
        forms.enter(input, at: now)
      }
    case UITextField.textDidChangeNotification, UITextView.textDidChangeNotification:
      forms.edit(path: openPath, pv: max(1, wire.pageviews), at: now)
    default: forms.leave(at: now)
    }
  }

  func rotateSession() {
    previousTick = nil
    frames = FrameStats()
    reportForms()
    forms = FormLog()
    flush()
    let prevPath = wire.currentPath
    var next = Wire()
    configureWireMetadata(&next)
    next.currentPath = prevPath
    wire = next
    SessionReplay.experiments.open()
  }

  /// The screen the app is on, also when its name has not reached the recording yet.
  var openPath: String { givenName.map(Wire.normalizePath) ?? wire.currentPath }

  /// False when nothing is being recorded, or there is no room: it is told again later.
  func experiment(_ props: [String: Any]) -> Bool {
    guard timer != nil, wire.estimatedBytes < 400_000 else { return false }
    wire.customEvent("$experiment", properties: props, at: now)
    return true
  }

  private func fetchConfig() async -> Configuration? {
    guard
      var url = URLComponents(
        url: base.appendingPathComponent("i/v1/config"), resolvingAgainstBaseURL: false)
    else { return nil }
    url.queryItems = [URLQueryItem(name: "pk", value: key)]
    guard let endpoint = url.url, let (data, response) = try? await client.data(from: endpoint),
      (response as? HTTPURLResponse)?.statusCode == 200
    else { return nil }
    return try? JSONDecoder().decode(Configuration.self, from: data)
  }

  func refreshExperiments() {
    Task {
      let config = await fetchConfig()
      if !stopped {
        SessionReplay.experiments.update(config?.tests, watch: config?.remembered ?? [])
        if let config { ask(config) }
      }
    }
  }

  private(set) var stopped = false

  func start() {
    configTask = Task {
      let config = await fetchConfig()
      guard !Task.isCancelled else { return }
      // Whoever is not recorded still sees their variant; after the start, so that it is counted.
      defer {
        SessionReplay.experiments.update(config?.tests, watch: config?.remembered ?? [])
      }
      guard let config else { return }
      guard config.accepts(Double.random(in: 0..<1)) else { return }
      content = config.devtools ?? .none
      feedback = config.feedback
      if captureForms {
        for name in [
          UITextField.textDidBeginEditingNotification, UITextField.textDidChangeNotification,
          UITextField.textDidEndEditingNotification, UITextView.textDidBeginEditingNotification,
          UITextView.textDidChangeNotification, UITextView.textDidEndEditingNotification,
        ] {
          NotificationCenter.default.addObserver(
            self, selector: #selector(typing(_:)), name: name, object: nil)
        }
      }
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
      ask(config)
      await readReplies()
    }
  }

  /// SPEC-221 §4.5, when the app is opened.
  private func readReplies() async {
    let keys = replies.due()
    guard !keys.isEmpty, let data = await askReplies(["ids": keys]),
      let answer = try? JSONDecoder().decode(Replies.Answer.self, from: data)
    else { return }
    var next = false
    for reply in answer.replies {
      if next { return }
      // Not over another dialog, and not while somebody writes or is away.
      while !free {
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        guard !Task.isCancelled, timer != nil else { return }
      }
      guard timer != nil, let window else { return }
      replies.shown()
      Task { _ = await askReplies(["seen": [reply.id]]) }
      next = await withCheckedContinuation { closed in
        ReplyCard.show(over: window, text: reply.text, writes: feedback != nil) { again in
          if let again {
            Replies.onDisk.closed(reply.id)
            if again { SessionReplay.openFeedback(after: reply.id) }
          }
          closed.resume(returning: again ?? true)
        }
      }
    }
  }

  private func askReplies(_ body: [String: [String]]) async -> Data? {
    guard
      var url = URLComponents(
        url: base.appendingPathComponent("i/v1/replies"), resolvingAgainstBaseURL: false)
    else { return nil }
    url.queryItems = [URLQueryItem(name: "pk", value: key)]
    guard let endpoint = url.url else { return nil }
    var request = URLRequest(url: endpoint)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = try? JSONEncoder().encode(body)
    guard let (data, response) = try? await client.data(for: request),
      (response as? HTTPURLResponse)?.statusCode == 200
    else { return nil }
    return data
  }

  /// Whether a card may stand over the app now.
  private var free: Bool {
    guard visible, let window else { return false }
    return FeedbackForm.closed && SurveyForm.closed && ReplyCard.closed
      && !(SurveyForm.top(of: window) is UIAlertController) && !SurveyForm.writing(in: window)
  }

  /// SPEC-227 §3.1
  private func ask(_ config: Configuration) {
    guard let surveys, timer != nil else { return }
    surveys.show = { [weak self] survey in
      guard let self, self.timer != nil else { return true }
      // Not over another dialog, and not while somebody writes or is away.
      guard self.free, let window = self.window else { return false }
      guard self.survey(survey.id, ["shown": true]) else { return true }
      SurveyForm.show(over: window, questions: survey.questions) { [weak self] in
        self?.survey(survey.id, $0) ?? false
      }
      return true
    }
    surveys.fits = SessionReplay.experiments.fits
    surveys.update(config.enabled ? config.surveys?.list ?? [] : [], at: openPath)
  }

  private func survey(_ id: Int, _ props: Wire.Object) -> Bool {
    guard timer != nil, wire.estimatedBytes < 400_000 else { return false }
    wire.event("$survey", props.merging(["survey": id]) { _, new in new }, at: now)
    flush()
    return true
  }

  @objc func onBackground() {
    displayLink?.isPaused = true
    previousTick = nil
    frames = FrameStats()
    reportForms()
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
    let rages = wire.rages
    wire.tap(x: Int(point.x), y: Int(point.y), target: target, at: now)
    if wire.rages != rages { surveys?.did("$rage_click", at: wire.currentPath) }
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
        if let name = given ?? active.name { moved(to: name) }
      }
    }
    if let name = givenName { moved(to: name) }
    givenName = nil
    // A session starts on a screen, even on one without a name.
    if wire.pageviews == 0 { wire.screen(wire.currentPath, at: now) }
    SessionReplay.experiments.viewed(wire.currentPath)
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
    stopped = true
    surveys?.stop()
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
    forms = FormLog()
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
