import UIKit

/// AC-212-10: the control a tap landed on, so a click can be named and found again. Screen
/// coordinates alone say neither.
struct TapTarget: Equatable {
  let selector: String
  let label: String?

  init?(id: String?, label: String?) {
    let name = Self.clean(label)
    self.label = name
    if let id, Self.clean(id) != nil,
      id.range(of: "^[A-Za-z0-9_.:-]{1,64}$", options: .regularExpression) != nil
    {
      selector =
        "#" + id.replacingOccurrences(of: "[.:]", with: "\\\\$0", options: .regularExpression)
    } else if let name {
      let quoted = name.replacingOccurrences(of: "\\", with: "\\\\")
        .replacingOccurrences(of: "\"", with: "\\\"")
      selector = "button[aria-label=\"\(quoted)\"]"
    } else {
      return nil
    }
  }

  /// Known by its identifier alone, for an app that hides its texts.
  var unnamed: TapTarget? { selector.hasPrefix("#") ? TapTarget(hiding: self) : nil }

  private init(hiding target: TapTarget) {
    selector = target.selector
    label = nil
  }

  /// One line of at most 64 characters; nothing that looks like an address or a number of someone.
  static func clean(_ raw: String?) -> String? {
    guard let raw else { return nil }
    let text = raw.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    guard !text.isEmpty, !text.contains("@"), text.filter(\.isNumber).count < 7 else { return nil }
    return String(text.prefix(64))
  }
}

extension LayoutReader {
  /// The nearest control around the touched view. A list row is known by its identifier alone,
  /// because its text is somebody's data.
  func tapTarget(_ touched: UIView) -> TapTarget? {
    var current: UIView? = touched
    while let view = current {
      if view is UITableViewCell || view is UICollectionViewCell {
        return TapTarget(id: view.accessibilityIdentifier, label: nil)
      }
      let acts =
        view is UIControl
        || !view.accessibilityTraits.intersection([.button, .link, .tabBar]).isEmpty
      if acts || view.accessibilityIdentifier != nil {
        return TapTarget(
          id: view.accessibilityIdentifier, label: acts ? name(of: view) : view.accessibilityLabel)
      }
      current = view.superview
    }
    return nil
  }

  private func name(of view: UIView) -> String? {
    if let label = TapTarget.clean(view.accessibilityLabel) { return label }
    // Their texts are values and options, not a name.
    if view is UISegmentedControl || view is UIDatePicker || view is UITextInput { return nil }
    if let title = (view as? UIButton)?.currentTitle { return title }
    var texts: [String] = []
    var remaining = 50
    func collect(_ v: UIView) -> Bool {
      remaining -= 1
      guard remaining >= 0, !excluded(v), !(v is UITextInput) else { return false }
      if v.isHidden || v.alpha == 0 { return true }
      if let text = (v as? UILabel)?.text, !text.isEmpty { texts.append(text) }
      return v.subviews.allSatisfy(collect)
    }
    return collect(view) && texts.count == 1 ? texts[0] : nil
  }
}
