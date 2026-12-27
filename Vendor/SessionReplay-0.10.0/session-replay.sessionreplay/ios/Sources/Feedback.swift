import UIKit

/// SPEC-221 §3.1: the form a visitor writes in. It has a window of its own, so it is never recorded.
@MainActor final class FeedbackForm: UIViewController, UITextViewDelegate {
  struct Words {
    let question, bad, ok, good, comment, note, send, close, missing, thanks: String
    static let tr = Words(
      question: "Deneyiminiz nasıldı?", bad: "Kötü", ok: "İdare eder", good: "İyi",
      comment: "Neyi değiştirelim?", note: "Kart ya da şifre bilgisi yazmayın.", send: "Gönder",
      close: "Kapat", missing: "Bir seçenek seçin ya da yazın.",
      thanks: "Teşekkürler, yazınız ulaştı.")
    static let en = Words(
      question: "How was your experience?", bad: "Bad", ok: "Okay", good: "Good",
      comment: "What should we change?", note: "Do not write card details or passwords.",
      send: "Send", close: "Close", missing: "Choose an option or write something.",
      thanks: "Thank you, we have received it.")
  }
  static let moods = ["bad", "ok", "good"]
  static let longest = 1000

  private static var open: UIWindow?
  static var closed: Bool { open == nil }
  /// What was written stays when the form is closed without sending.
  private static var draft = ""

  static func show(over window: UIWindow, question: String?, send: @escaping (String?, String) -> Void)
  {
    guard open == nil, let scene = window.windowScene else { return }
    let own = UIWindow(windowScene: scene)
    let turkish = Locale.preferredLanguages.first?.lowercased().hasPrefix("tr") == true
    let form = FeedbackForm(turkish ? .tr : .en, question: question, send: send)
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

  static func dismiss() { (open?.rootViewController as? FeedbackForm)?.done?() }

  private let words: Words
  private let question: String
  private let send: (String?, String) -> Void
  private var done: (() -> Void)?
  let mood = UISegmentedControl()
  let comment = UITextView()
  let missing = UILabel()
  private let hint = UILabel()
  private let card = UIStackView()
  private let panel = Glass.panel()

  init(_ words: Words, question: String?, send: @escaping (String?, String) -> Void) {
    self.words = words
    self.question = question?.isEmpty == false ? question! : words.question
    self.send = send
    super.init(nibName: nil, bundle: nil)
  }
  required init?(coder: NSCoder) { nil }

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
    let title = label(question, .headline, .label)
    title.accessibilityTraits = .header
    for (i, name) in [words.bad, words.ok, words.good].enumerated() {
      mood.insertSegment(withTitle: name, at: i, animated: false)
    }
    Glass.field(comment)
    comment.text = Self.draft
    comment.accessibilityLabel = words.comment
    comment.delegate = self
    comment.heightAnchor.constraint(equalToConstant: 110).isActive = true
    hint.text = words.comment
    hint.font = comment.font
    hint.textColor = .secondaryLabel
    hint.isHidden = !comment.text.isEmpty
    hint.isAccessibilityElement = false
    hint.translatesAutoresizingMaskIntoConstraints = false
    comment.addSubview(hint)
    missing.text = words.missing
    missing.font = .preferredFont(forTextStyle: .footnote)
    missing.textColor = .systemRed
    missing.numberOfLines = 0
    missing.isHidden = true
    let close = Glass.button(words.close) { [weak self] in self?.cancel() }
    let go = Glass.button(words.send, main: true) { [weak self] in self?.submit() }
    let buttons = UIStackView(arrangedSubviews: [close, go])
    buttons.distribution = .fillEqually
    buttons.spacing = 8
    [title, mood, comment, label(words.note, .footnote, .secondaryLabel), missing, buttons]
      .forEach(card.addArrangedSubview)
    card.axis = .vertical
    card.spacing = 12
    card.isLayoutMarginsRelativeArrangement = true
    card.layoutMargins = UIEdgeInsets(top: 20, left: 20, bottom: 16, right: 20)
    panel.translatesAutoresizingMaskIntoConstraints = false
    card.translatesAutoresizingMaskIntoConstraints = false
    panel.contentView.addSubview(card)
    view.addSubview(panel)
    let width = panel.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -32)
    width.priority = .defaultHigh
    let middle = panel.centerYAnchor.constraint(equalTo: view.centerYAnchor)
    middle.priority = .defaultLow
    NSLayoutConstraint.activate([
      width, middle,
      card.topAnchor.constraint(equalTo: panel.contentView.topAnchor),
      card.bottomAnchor.constraint(equalTo: panel.contentView.bottomAnchor),
      card.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor),
      card.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor),
      panel.widthAnchor.constraint(lessThanOrEqualToConstant: 420),
      panel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      panel.bottomAnchor.constraint(
        lessThanOrEqualTo: view.keyboardLayoutGuide.topAnchor, constant: -16),
      hint.topAnchor.constraint(equalTo: comment.topAnchor, constant: 12),
      hint.leadingAnchor.constraint(equalTo: comment.leadingAnchor, constant: 15),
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
    cancel()
    return true
  }

  func textViewDidChange(_ textView: UITextView) {
    hint.isHidden = !comment.text.isEmpty
    Self.draft = comment.text
  }

  private func cancel() { done?() }

  func submit() {
    let text = comment.text.trimmingCharacters(in: .whitespacesAndNewlines)
    let i = mood.selectedSegmentIndex
    guard i >= 0 || !text.isEmpty else {
      missing.isHidden = false
      UIAccessibility.post(notification: .announcement, argument: words.missing)
      return
    }
    Self.draft = ""
    send(i >= 0 ? Self.moods[i] : nil, text)
    view.endEditing(true)
    card.arrangedSubviews.forEach { $0.isHidden = true }
    card.addArrangedSubview(label(words.thanks, .body, .label))
    UIAccessibility.post(notification: .announcement, argument: words.thanks)
    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.done?() }
  }
}
