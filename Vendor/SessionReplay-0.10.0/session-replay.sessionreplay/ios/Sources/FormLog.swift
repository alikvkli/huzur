import UIKit

/// SPEC-222 §2.1: where people give up on the form of a screen and which field holds them up.
/// Never what they typed.
struct FormLog {
  struct Input: Equatable {
    let key: String
    let label: String?
    let type: String
    let pos: Int
  }
  private struct Field {
    let input: Input
    var dur: Int64 = 0
    var edits = 0
  }
  private struct Attempt {
    let path: String
    let pv: Int
    let n: Int
    let start: Int64
    var seen: Int64
    var sent = false
    var last = ""
    var fields: [Field] = []
    var changed = true
  }
  private static let longest: Int64 = 300_000

  private var attempt: Attempt?
  private var count = 0
  private var focus: (input: Input, at: Int64, changed: Bool)?

  private mutating func index(of input: Input) -> Int? {
    if let i = attempt?.fields.firstIndex(where: { $0.input.key == input.key }) { return i }
    guard let now = attempt, now.fields.count < 50 else { return nil }
    attempt?.fields.append(Field(input: input))
    return now.fields.count
  }

  /// Counts the time in the open field up to now.
  private mutating func settle(_ now: Int64) {
    guard let open = focus else { return }
    focus?.at = now
    guard let start = attempt?.start, let i = index(of: open.input) else { return }
    attempt?.fields[i].dur += max(0, min(now - max(open.at, start), Self.longest))
  }

  mutating func enter(_ input: Input, at now: Int64) {
    leave(at: now)
    focus = (input, now, false)
    // Going back into a form that was sent says nothing until something changes.
    guard let open = attempt, !open.sent, index(of: input) != nil else { return }
    attempt?.last = input.key
    attempt?.changed = true
  }

  mutating func edit(path: String, pv: Int, at now: Int64) {
    guard let open = focus else { return }
    if attempt == nil || attempt?.sent == true {
      guard begin(path: path, pv: pv, start: open.at, now: now) else { return }
    }
    focus?.changed = true
    attempt?.seen = now
    attempt?.changed = true
    if index(of: open.input) != nil { attempt?.last = open.input.key }
  }

  mutating func leave(at now: Int64) {
    guard let open = focus else { return }
    if attempt?.sent == false {
      settle(now)
      if open.changed, let i = index(of: open.input) { attempt?.fields[i].edits += 1 }
    }
    focus = nil
  }

  /// The app says that what was filled in has arrived. False when it had said so before.
  mutating func send(path: String, pv: Int, at now: Int64) -> Bool {
    if attempt?.sent == true { return false }
    if attempt == nil {
      guard begin(path: path, pv: pv, start: now, now: now) else { return false }
    }
    let open = focus?.input
    leave(at: now)
    if let open { focus = (open, now, false) }
    attempt?.sent = true
    attempt?.seen = now
    attempt?.changed = true
    return true
  }

  private mutating func begin(path: String, pv: Int, start: Int64, now: Int64) -> Bool {
    guard count < 10 else { return false }
    count += 1
    attempt = Attempt(path: path, pv: pv, n: count, start: start, seen: now)
    return true
  }

  /// What changed since the last time, as the properties of a `$form` event.
  mutating func take(at now: Int64) -> Wire.Object? {
    if attempt?.sent == false { settle(now) }
    guard let a = attempt, a.changed else { return nil }
    attempt?.changed = false
    return [
      "pv": a.pv, "path": a.path, "form": "form:0", "n": a.n, "sent": a.sent,
      "dur": a.seen - a.start, "ago": now - a.start, "last": a.last,
      "fields": a.fields.map { f -> Wire.Object in
        var field: Wire.Object = [
          "key": f.input.key, "type": f.input.type, "pos": f.input.pos, "dur": f.dur,
          "edits": f.edits, "error": false,
        ]
        if let label = f.input.label { field["label"] = label }
        return field
      },
    ]
  }
}

extension LayoutReader {
  /// The field somebody types in, or nil where nothing is to be known of it.
  func input(_ view: UIView, unnamed: Bool) -> FormLog.Input? {
    guard let window = view.window, view is UITextInput, !(view is UISearchTextField) else {
      return nil
    }
    var parent: UIView? = view
    while let v = parent {
      if blocked.contains(v) || v is UISearchBar { return nil }
      parent = v.superview
    }
    // A search is not a form.
    if (view as? UITextInputTraits)?.returnKeyType == .search { return nil }
    let type = Self.type(of: view)
    let pos = fields(in: window).firstIndex(of: view) ?? 0
    let id = view.accessibilityIdentifier.flatMap { id in
      id.range(of: "^[A-Za-z0-9_.:-]{1,64}$", options: .regularExpression) != nil
        && id.range(of: "[0-9]{4}", options: .regularExpression) == nil ? id : nil
    }
    let label =
      TapTarget.clean(view.accessibilityLabel) ?? TapTarget.clean((view as? UITextField)?.placeholder)
    return .init(
      key: id ?? type + ":" + String(pos), label: unnamed ? nil : label, type: type, pos: pos)
  }

  private static func type(of view: UIView) -> String {
    guard let traits = view as? UITextInputTraits else { return "text" }
    if traits.isSecureTextEntry == true { return "password" }
    if view is UITextView { return "textarea" }
    switch traits.keyboardType {
    case .emailAddress?: return "email"
    case .phonePad?: return "tel"
    case .numberPad?, .decimalPad?, .asciiCapableNumberPad?: return "number"
    case .URL?: return "url"
    default: return "text"
    }
  }

  private func fields(in root: UIView) -> [UIView] {
    var found: [UIView] = []
    var remaining = 2000
    func walk(_ v: UIView) {
      remaining -= 1
      guard remaining >= 0, !v.isHidden else { return }
      if v is UITextField || (v as? UITextView)?.isEditable == true {
        found.append(v)
      } else {
        v.subviews.forEach(walk)
      }
    }
    walk(root)
    return found
  }
}
