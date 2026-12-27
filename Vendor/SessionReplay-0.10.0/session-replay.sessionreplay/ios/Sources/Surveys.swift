import UIKit

/// SPEC-227 §2, as the collector serves it.
struct Survey: Decodable, Equatable {
  struct Question: Decodable, Equatable {
    let kind: String, text: String
    var choices: [String]? = nil
    var low: String? = nil
    var high: String? = nil
    /// Only for those who gave question `q` one of these values.
    var when: When? = nil
  }
  struct When: Decodable, Equatable {
    let q: Int, values: [Int]
  }
  let id: Int
  let questions: [Question]
  var pages: [String]? = nil
  var device: String? = nil
  var place: String? = nil
  var delay: Double? = nil
  var share: Double? = nil
  /// What has to happen first (§2.1); without it the screen only has to be open.
  var event: String? = nil
  var audience: [Experiment.Rule]? = nil

  static func == (a: Survey, b: Survey) -> Bool { a.id == b.id }
}

/// Asks at most once a week, and every survey once.
@MainActor final class Surveys {
  static let week: Double = 7 * 86_400

  /// When each was shown, in seconds; 0: this visitor was left out of it, -1: chosen, not asked yet.
  typealias Met = [String: Double]
  private let load: () -> Data?
  private let save: (Data) -> Void
  /// False: not now, ask again in a while.
  var show: (Survey) -> Bool = { _ in true }
  var fits: ([Experiment.Rule]?) -> Bool = { $0 == nil }
  private var list: [Survey] = []
  private var path: String?
  private var waiting: Task<Void, Never>?
  /// The wait began with something that was done, so another screen does not end it.
  private var done = false

  init(load: @escaping () -> Data?, save: @escaping (Data) -> Void) {
    self.load = load
    self.save = save
  }

  static func onDisk() -> Surveys {
    let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
      .first?.appendingPathComponent("SessionReplay", isDirectory: true)
    let file = folder?.appendingPathComponent("surveys.json")
    return Surveys(
      load: { file.flatMap { try? Data(contentsOf: $0) } },
      save: { data in
        guard let folder, let file else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
      })
  }

  var met: Met {
    get { load().flatMap { try? JSONDecoder().decode(Met.self, from: $0) } ?? [:] }
    set { if let data = try? JSONEncoder().encode(newValue) { save(data) } }
  }

  /// The survey to ask here. What is drawn here is written into `met`.
  static func due(
    _ list: [Survey], _ met: inout Met, now: Double, device: String, path: String,
    event: String? = nil, fits: ([Experiment.Rule]?) -> Bool = { _ in true }, draw: () -> Double
  ) -> Survey? {
    if met.values.contains(where: { now - $0 < week }) { return nil }
    for s in list {
      let id = String(s.id)
      let pages = s.pages ?? []
      if let known = met[id], known >= 0 { continue }
      if s.event != event || s.place == "web" || (s.device != nil && s.device != device) { continue }
      if !pages.isEmpty,
        !pages.contains(where: { Experiment.matches(path, op: "wildcard", pattern: $0) })
      { continue }
      if !fits(s.audience) { continue }
      // Drawn once: with every screen anew nearly everybody would be asked in the end.
      let chosen = met[id] != nil || draw() * 100 < (s.share ?? 100)
      met[id] = chosen ? -1 : 0
      if chosen { return s }
    }
    return nil
  }

  func update(_ list: [Survey], at path: String) {
    self.list = list
    // Whoever comes back is known to do so only if they were met before it is due.
    list.forEach { _ = fits($0.audience) }
    self.path = nil
    page(path)
  }

  /// Every screen starts the wait again.
  func page(_ path: String) {
    guard path != self.path else { return }
    self.path = path
    guard !done else { return }
    waiting?.cancel()
    wait(path)
  }

  func did(_ event: String, at path: String) {
    if !done { wait(path, after: event) }
  }

  private func wait(_ path: String, after event: String? = nil) {
    guard !list.isEmpty else { return }
    var met = self.met
    let device = UIDevice.current.userInterfaceIdiom == .pad ? "tablet" : "mobile"
    let due = Self.due(
      list, &met, now: Date().timeIntervalSince1970, device: device, path: path,
      event: event, fits: fits, draw: { Double.random(in: 0..<1) })
    if met != self.met { self.met = met }
    guard let due else { return }
    waiting?.cancel()
    done = event != nil
    waiting = Task { [weak self] in
      var wait = min(300, max(0, due.delay ?? 0))
      while true {
        try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
        guard !Task.isCancelled, let self else { return }
        if self.show(due) {
          self.done = false
          self.met[String(due.id)] = Date().timeIntervalSince1970
          return
        }
        wait = 3
      }
    }
  }

  func stop() {
    done = false
    waiting?.cancel()
  }
}

/// SPEC-227 §3.1: one question after the other, in a window of its own, so it is never recorded.
@MainActor final class SurveyForm: UIViewController, UITextViewDelegate {
  private static var open: UIWindow?
  static var closed: Bool { open == nil }

  static func show(
    over window: UIWindow, questions: [Survey.Question], send: @escaping (Wire.Object) -> Bool
  ) {
    guard open == nil, let scene = window.windowScene else { return }
    let own = UIWindow(windowScene: scene)
    let turkish = Locale.preferredLanguages.first?.lowercased().hasPrefix("tr") == true
    let form = SurveyForm(turkish: turkish, questions: questions, send: send)
    form.done = { [weak window] in
      own.isHidden = true
      open = nil
      window?.makeKey()
    }
    own.tintColor = window.tintColor
    own.windowLevel = .normal + 1
    own.rootViewController = form
    open = own
    own.makeKeyAndVisible()
  }

  static func dismiss() { (open?.rootViewController as? SurveyForm)?.done?() }

  static func top(of window: UIWindow) -> UIViewController? {
    var top = window.rootViewController
    while let next = top?.presentedViewController { top = next }
    return top
  }

  /// Whether a field in the window has the keyboard.
  static func writing(in view: UIView) -> Bool {
    view.isFirstResponder && view is UITextInput || view.subviews.contains(where: writing)
  }

  private let turkish: Bool
  private let questions: [Survey.Question]
  private let send: (Wire.Object) -> Bool
  private var done: (() -> Void)?
  private(set) var at = 0
  private var answered = false
  private var given: [Int: Int] = [:]
  let comment = UITextView()
  let card = UIStackView()
  private lazy var go = Glass.button("", main: true) { [weak self] in self?.submit() }
  private let panel = Glass.panel()

  init(turkish: Bool, questions: [Survey.Question], send: @escaping (Wire.Object) -> Bool) {
    self.turkish = turkish
    self.questions = questions
    self.send = send
    super.init(nibName: nil, bundle: nil)
  }
  required init?(coder: NSCoder) { nil }

  private func word(_ tr: String, _ en: String) -> String { turkish ? tr : en }

  private func label(_ text: String, _ style: UIFont.TextStyle, _ color: UIColor) -> UILabel {
    let label = UILabel()
    label.text = text
    label.font = .preferredFont(forTextStyle: style)
    label.adjustsFontForContentSizeCategory = true
    label.textColor = color
    label.numberOfLines = 0
    return label
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = Glass.dim
    view.accessibilityViewIsModal = true
    Glass.field(comment)
    comment.accessibilityLabel = word("Yanıtınız", "Your answer")
    comment.delegate = self
    comment.heightAnchor.constraint(equalToConstant: 110).isActive = true
    card.axis = .vertical
    card.spacing = 12
    card.isLayoutMarginsRelativeArrangement = true
    card.layoutMargins = UIEdgeInsets(top: 20, left: 20, bottom: 16, right: 20)
    card.translatesAutoresizingMaskIntoConstraints = false
    let scroll = UIScrollView()
    scroll.translatesAutoresizingMaskIntoConstraints = false
    panel.translatesAutoresizingMaskIntoConstraints = false
    scroll.addSubview(card)
    panel.contentView.addSubview(scroll)
    view.addSubview(panel)
    let width = panel.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -32)
    width.priority = .defaultHigh
    let middle = panel.centerYAnchor.constraint(equalTo: view.centerYAnchor)
    middle.priority = .defaultLow
    // As tall as the card, until the screen or the keyboard leaves less room.
    let height = panel.heightAnchor.constraint(equalTo: card.heightAnchor)
    height.priority = .defaultHigh
    NSLayoutConstraint.activate([
      width, middle, height,
      scroll.topAnchor.constraint(equalTo: panel.contentView.topAnchor),
      scroll.bottomAnchor.constraint(equalTo: panel.contentView.bottomAnchor),
      scroll.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor),
      scroll.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor),
      panel.widthAnchor.constraint(lessThanOrEqualToConstant: 420),
      panel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      panel.topAnchor.constraint(
        greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
      panel.bottomAnchor.constraint(
        lessThanOrEqualTo: view.keyboardLayoutGuide.topAnchor, constant: -16),
      card.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
      card.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
      card.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
      card.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
      card.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
    ])
    ask()
  }

  private func button(_ title: String, _ value: Int) -> UIButton {
    Glass.button(title) { [weak self] in self?.answer(["value": value]) }
  }

  private func row(_ views: [UIView], axis: NSLayoutConstraint.Axis = .horizontal) -> UIStackView {
    let row = UIStackView(arrangedSubviews: views)
    row.axis = axis
    row.distribution = axis == .horizontal ? .fillEqually : .fill
    row.spacing = 6
    return row
  }

  private func ask() {
    view.endEditing(true)
    card.arrangedSubviews.forEach { $0.removeFromSuperview() }
    while questions.indices.contains(at), let when = questions[at].when,
      given[when.q].map(when.values.contains) != true
    { at += 1 }
    guard questions.indices.contains(at) else {
      guard answered else {
        done?()
        return
      }
      let thanks = word("Teşekkürler, yanıtınız ulaştı.", "Thank you, we have received it.")
      card.addArrangedSubview(label(thanks, .body, .label))
      UIAccessibility.post(notification: .announcement, argument: thanks)
      DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.done?() }
      return
    }
    let q = questions[at]
    let title = label(q.text, .headline, .label)
    title.accessibilityTraits = .header
    card.addArrangedSubview(title)
    let close = Glass.button(word("Kapat", "Close")) { [weak self] in self?.cancel() }
    var bottom = [close]
    switch q.kind {
    case "nps":
      let empty = UIView()
      card.addArrangedSubview(
        row([row((0...5).map { button("\($0)", $0) }), row((6...10).map { button("\($0)", $0) } + [empty])],
          axis: .vertical))
      func end(_ own: String?, _ usual: String) -> String { own?.isEmpty == false ? own! : usual }
      let low = label(
        "0: " + end(q.low, word("Hiç olası değil", "Not likely")), .footnote, .secondaryLabel)
      let high = label(
        "10: " + end(q.high, word("Çok olası", "Very likely")), .footnote, .secondaryLabel)
      high.textAlignment = .right
      card.addArrangedSubview(row([low, high]))
    case "mood":
      card.addArrangedSubview(
        row([word("Kötü", "Bad"), word("İdare eder", "Okay"), word("İyi", "Good")].enumerated()
          .map { button($1, $0) }))
    case "choice":
      card.addArrangedSubview(
        row((q.choices ?? []).enumerated().map { button($1, $0) }, axis: .vertical))
    default:
      comment.text = ""
      textViewDidChange(comment)
      card.addArrangedSubview(comment)
      card.addArrangedSubview(
        label(
          word("Kart ya da şifre bilgisi yazmayın.", "Do not write card details or passwords."),
          .footnote, .secondaryLabel))
      bottom.append(go)
    }
    card.addArrangedSubview(row(bottom))
    UIAccessibility.post(notification: .screenChanged, argument: title)
  }

  func answer(_ said: Wire.Object?) {
    guard questions.indices.contains(at) else { return }
    if var said {
      said["q"] = at
      said["kind"] = questions[at].kind
      guard send(said) else {
        done?()
        return
      }
      answered = true
      given[at] = said["value"] as? Int
    }
    at += 1
    ask()
  }

  func textViewDidChange(_ textView: UITextView) {
    let empty = comment.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    Glass.rename(go, empty ? word("Atla", "Skip") : word("Gönder", "Send"))
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    Glass.appear(view, panel)
  }

  override func accessibilityPerformEscape() -> Bool {
    cancel()
    return true
  }

  private func cancel() { done?() }

  func submit() {
    answer(SessionReplay.feedbackProps(mood: nil, comment: comment.text))
  }
}
