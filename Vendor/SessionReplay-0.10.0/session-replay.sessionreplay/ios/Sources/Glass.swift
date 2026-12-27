import UIKit

/// SPEC-221 §3.2: the material of the cards visitors see. Liquid Glass where the system has it, its
/// older blur elsewhere; both turn opaque by themselves for whoever reduces transparency.
@MainActor enum Glass {
  static let radius: CGFloat = 28

  static func panel() -> UIVisualEffectView {
    let panel = UIVisualEffectView()
    #if compiler(>=6.2)
      if #available(iOS 26.0, *) {
        panel.effect = UIGlassEffect(style: .regular)
        panel.cornerConfiguration = .corners(radius: .fixed(radius))
        return panel
      }
    #endif
    panel.effect = UIBlurEffect(style: .systemMaterial)
    panel.layer.cornerRadius = radius
    panel.layer.cornerCurve = .continuous
    panel.clipsToBounds = true
    return panel
  }

  /// Glass is not laid on glass: what stands on the card is a light fill.
  static func button(_ title: String, main: Bool = false, _ action: @escaping () -> Void)
    -> UIButton
  {
    let button = UIButton(type: .system, primaryAction: UIAction { _ in action() })
    var look: UIButton.Configuration = main ? .filled() : .gray()
    look.cornerStyle = .capsule
    if !main {
      look.baseBackgroundColor = .tertiarySystemFill
      look.baseForegroundColor = .label
    }
    look.contentInsets = .init(top: 11, leading: 4, bottom: 11, trailing: 4)
    look.titleAlignment = .center
    button.configuration = look
    rename(button, title)
    button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
    return button
  }

  static func rename(_ button: UIButton, _ title: String) {
    var words = AttributedString(title)
    words.font = UIFont.preferredFont(forTextStyle: .callout).withWeight(.medium)
    button.configuration?.attributedTitle = words
  }

  static func field(_ text: UITextView) {
    text.font = .preferredFont(forTextStyle: .body)
    text.adjustsFontForContentSizeCategory = true
    text.backgroundColor = .tertiarySystemFill
    text.layer.cornerRadius = 16
    text.layer.cornerCurve = .continuous
    text.textContainerInset = UIEdgeInsets(top: 12, left: 10, bottom: 12, right: 10)
  }

  /// The app stays in sight behind the card.
  static let dim = UIColor.black.withAlphaComponent(0.2)

  static func appear(_ view: UIView, _ panel: UIView) {
    view.alpha = 0
    if !UIAccessibility.isReduceMotionEnabled {
      panel.transform = CGAffineTransform(scaleX: 1.06, y: 1.06)
    }
    UIView.animate(
      withDuration: 0.35, delay: 0, usingSpringWithDamping: 0.85, initialSpringVelocity: 0
    ) {
      view.alpha = 1
      panel.transform = .identity
    }
  }
}

extension UIFont {
  fileprivate func withWeight(_ weight: UIFont.Weight) -> UIFont {
    UIFont(
      descriptor: fontDescriptor.addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: weight]]),
      size: 0)
  }
}
