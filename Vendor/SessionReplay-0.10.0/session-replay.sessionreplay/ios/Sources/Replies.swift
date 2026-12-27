import UIKit

/// SPEC-221 §4.5: the secrets of what this device sent, which open the team's replies.
@MainActor final class Replies {
  struct Kept: Codable, Equatable {
    struct Key: Codable, Equatable {
      let id: String
      let at: Double
    }
    var ids: [Key] = []
    /// Not asked again before, in seconds.
    var next: Double = 0
  }
  struct Reply: Codable, Equatable {
    let id: String, text: String
  }
  struct Answer: Decodable { let replies: [Reply] }

  static let longest: Double = 90 * 86_400
  static let pause: Double = 300
  private let load: () -> Data?
  private let save: (Data?) -> Void

  init(load: @escaping () -> Data?, save: @escaping (Data?) -> Void) {
    self.load = load
    self.save = save
  }

  static let onDisk: Replies = {
    let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
      .first?.appendingPathComponent("SessionReplay", isDirectory: true)
    let file = folder?.appendingPathComponent("replies.json")
    return Replies(
      load: { file.flatMap { try? Data(contentsOf: $0) } },
      save: { data in
        guard let folder, let file else { return }
        guard let data else {
          try? FileManager.default.removeItem(at: file)
          return
        }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
      })
  }()

  private var kept: Kept {
    get { load().flatMap { try? JSONDecoder().decode(Kept.self, from: $0) } ?? Kept() }
    set { save(newValue.ids.isEmpty ? nil : try? JSONEncoder().encode(newValue)) }
  }

  nonisolated private static func now() -> Double { Date().timeIntervalSince1970 }

  /// A new secret for the message being sent.
  func key(at now: Double = now()) -> String {
    let id = (0..<16).map { _ in String(format: "%02x", UInt8.random(in: 0...255)) }.joined()
    let live = kept.ids.filter { now - $0.at < Self.longest }
    kept = Kept(ids: Array((live + [.init(id: id, at: now)]).suffix(5)))
    return id
  }

  /// The secrets to ask for now; asking pauses it.
  func due(at now: Double = now()) -> [String] {
    var kept = self.kept
    kept.ids.removeAll { now - $0.at >= Self.longest }
    guard now >= kept.next, !kept.ids.isEmpty else { return [] }
    kept.next = now + Self.pause
    self.kept = kept
    return kept.ids.map(\.id)
  }

  /// Until it is closed it is shown again when the app is opened.
  func shown() { kept.next = 0 }
  func closed(_ id: String) { kept.ids.removeAll { $0.id == id } }
  func clear() { save(nil) }
}

/// The team's words in a window of their own, so they are never recorded.
@MainActor final class ReplyCard: UIViewController {
  private static var open: UIWindow?
  static var closed: Bool { open == nil }

  /// `writes`: there is a form to write in again. `done` tells whether the
  /// visitor writes again; nil: the card went away with the recording, nobody closed it.
  static func show(
    over window: UIWindow, text: String, writes: Bool, done: @escaping (_ again: Bool?) -> Void
  ) {
    guard open == nil, let scene = window.windowScene else { return }
    let own = UIWindow(windowScene: scene)
    let turkish = Locale.preferredLanguages.first?.lowercased().hasPrefix("tr") == true
    let card = ReplyCard(turkish: turkish, text: text, writes: writes)
    card.done = { [weak window] again in
      own.isHidden = true
      open = nil
      window?.makeKey()
      done(again)
    }
    own.tintColor = window.tintColor
    own.windowLevel = .normal + 1
    own.rootViewController = card
    open = own
    own.makeKeyAndVisible()
  }

  static func dismiss() { (open?.rootViewController as? ReplyCard)?.done?(nil) }

  private let turkish: Bool, text: String, writes: Bool
  private var done: ((Bool?) -> Void)?
  let card = UIStackView()
  private let panel = Glass.panel()

  init(turkish: Bool, text: String, writes: Bool) {
    self.turkish = turkish
    self.text = text
    self.writes = writes
    super.init(nibName: nil, bundle: nil)
  }
  required init?(coder: NSCoder) { nil }

  private func word(_ tr: String, _ en: String) -> String { turkish ? tr : en }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = Glass.dim
    view.accessibilityViewIsModal = true
    let title = UILabel()
    title.text = word("Geri bildiriminize cevap", "A reply to your feedback")
    title.font = .preferredFont(forTextStyle: .headline)
    title.adjustsFontForContentSizeCategory = true
    title.numberOfLines = 0
    title.accessibilityTraits = .header
    let body = UITextView()
    body.text = text
    body.font = .preferredFont(forTextStyle: .body)
    body.adjustsFontForContentSizeCategory = true
    body.textColor = .label
    body.backgroundColor = .clear
    body.isEditable = false
    body.isScrollEnabled = false
    body.textContainerInset = .zero
    body.textContainer.lineFragmentPadding = 0
    let buttons = UIStackView()
    buttons.distribution = .fillEqually
    buttons.spacing = 8
    if writes {
      buttons.addArrangedSubview(
        Glass.button(word("Yeniden yaz", "Write again")) { [weak self] in self?.done?(true) })
    }
    buttons.addArrangedSubview(
      Glass.button(word("Tamam", "OK"), main: true) { [weak self] in self?.done?(false) })
    let scroll = UIScrollView()
    [scroll, body, panel, card].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }
    scroll.addSubview(body)
    [title, scroll, buttons].forEach(card.addArrangedSubview)
    card.axis = .vertical
    card.spacing = 12
    card.isLayoutMarginsRelativeArrangement = true
    card.layoutMargins = UIEdgeInsets(top: 20, left: 20, bottom: 16, right: 20)
    panel.contentView.addSubview(card)
    view.addSubview(panel)
    let width = panel.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -32)
    width.priority = .defaultHigh
    // As tall as the text, until the screen leaves less room.
    let height = scroll.heightAnchor.constraint(equalTo: body.heightAnchor)
    height.priority = .defaultHigh
    NSLayoutConstraint.activate([
      width, height,
      card.topAnchor.constraint(equalTo: panel.contentView.topAnchor),
      card.bottomAnchor.constraint(equalTo: panel.contentView.bottomAnchor),
      card.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor),
      card.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor),
      body.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
      body.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
      body.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
      body.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
      body.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
      panel.widthAnchor.constraint(lessThanOrEqualToConstant: 420),
      panel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      panel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
      panel.topAnchor.constraint(
        greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
    ])
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    Glass.appear(view, panel)
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    UIAccessibility.post(notification: .screenChanged, argument: card.arrangedSubviews.first)
  }

  override func accessibilityPerformEscape() -> Bool {
    done?(false)
    return true
  }
}
