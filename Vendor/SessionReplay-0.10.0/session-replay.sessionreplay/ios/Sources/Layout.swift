import UIKit
import WebKit

@MainActor
final class LayoutReader {
  let blocked = NSHashTable<UIView>.weakObjects()

  func excluded(_ view: UIView, maskAllInputs: Bool = true) -> Bool {
    blocked.contains(view) || view is WKWebView
      || (view as? UITextField)?.isSecureTextEntry == true
      || (view as? UITextView)?.isSecureTextEntry == true
      || isPassword((view as? UITextField)?.textContentType)
      || isPassword((view as? UITextView)?.textContentType)
      || (maskAllInputs && view is UITextInput)
  }

  /// Stays true while a "show password" button has turned secure entry off.
  private func isPassword(_ type: UITextContentType?) -> Bool {
    type == .password || type == .newPassword || type == .oneTimeCode
  }

  /// AC-213-15: shows text to cover in the frame. Unlike an excluded view, it still takes
  /// recorded taps. SwiftUI draws its texts where they cannot be read.
  func censored(_ view: UIView, maskAllText: Bool) -> Bool {
    let text: String?
    switch view {
    case let label as UILabel: text = label.text
    case let field as UITextField: text = field.text?.isEmpty == false ? field.text : field.placeholder
    case let area as UITextView: text = area.text
    default: return maskAllText && NSStringFromClass(type(of: view)).contains("HostingView")
    }
    guard let text, !text.isEmpty else { return false }
    return maskAllText || NetworkContent.personal(text)
  }

  func allowsTouch(_ view: UIView?, maskAllInputs: Bool = true) -> Bool {
    var current = view
    while let v = current {
      if excluded(v, maskAllInputs: maskAllInputs) { return false }
      current = v.superview
    }
    return view != nil
  }

  /// Collects bounding rectangles (in window coordinates) for every sensitive view to mask on-device.
  /// A private view covers its whole subtree, also the parts that lie outside its own bounds. While
  /// something animates, the screen shows the presentation layer, so both positions are covered.
  func privateRects(in root: UIWindow, maskAllInputs: Bool = true, maskAllText: Bool = false)
    -> [CGRect]?
  {
    let area = root.bounds
    let shownRoot = root.layer.presentation()
    var rects: [CGRect] = []
    var remaining = 1000
    func walk(_ v: UIView, _ clip: CGRect, _ shownClip: CGRect, _ inPrivate: Bool) {
      let shownLayer = shownRoot == nil ? nil : v.layer.presentation()
      guard !v.isHidden, v.alpha > 0 || (shownLayer?.opacity ?? 0) > 0 else { return }
      remaining -= 1
      guard remaining >= 0 else { return }
      let rect = v.convert(v.bounds, to: root).intersection(clip)
      var shown = rect
      if let shownLayer, let shownRoot {
        shown = shownLayer.convert(shownLayer.bounds, to: shownRoot).intersection(shownClip)
      }
      // A child may extend beyond a zero-sized, unclipped container.
      if rect.isEmpty && shown.isEmpty && v.clipsToBounds { return }
      let isPrivate =
        inPrivate || excluded(v, maskAllInputs: maskAllInputs)
        || censored(v, maskAllText: maskAllText)
      if isPrivate {
        if !rect.isEmpty { rects.append(rect) }
        if !shown.isEmpty && shown != rect { rects.append(shown) }
        if v.clipsToBounds { return }
      }
      for child in v.subviews {
        if remaining < 0 { break }
        walk(
          child, v.clipsToBounds ? rect : clip, v.clipsToBounds ? shown : shownClip, isPrivate)
      }
    }
    walk(root, area, area, false)
    return remaining < 0 ? nil : rects
  }

  /// Renders the window visually and paints solid privacy masks over sensitive regions before encoding JPEG.
  func captureVisual(_ root: UIWindow, maskAllInputs: Bool = true, maskAllText: Bool = false)
    -> (Data, String)?
  {
    let bounds = root.bounds
    guard bounds.width > 0, bounds.height > 0 else { return nil }
    let shortSide = min(bounds.width, bounds.height)
    let longSide = max(bounds.width, bounds.height)
    let scale = min(1.0, min(390.0 / max(1.0, shortSide), 780.0 / max(1.0, longSide)))
    guard
      let masks = privateRects(
        in: root, maskAllInputs: maskAllInputs, maskAllText: maskAllText)
    else { return nil }

    let format = UIGraphicsImageRendererFormat()
    format.scale = scale
    format.opaque = true
    let renderer = UIGraphicsImageRenderer(bounds: bounds, format: format)
    let image = renderer.image { ctx in
      if !root.drawHierarchy(in: bounds, afterScreenUpdates: false) {
        root.layer.render(in: ctx.cgContext)
      }
      if !masks.isEmpty {
        UIColor(red: 0.89, green: 0.91, blue: 0.94, alpha: 1.0).setFill()
        for rect in masks {
          ctx.cgContext.fill(rect.insetBy(dx: -1 / scale, dy: -1 / scale))
        }
      }
    }
    if let jpeg = image.jpegData(compressionQuality: 0.72), jpeg.count <= 360_000 {
      return (jpeg, "image/jpeg")
    }
    if let jpegLow = image.jpegData(compressionQuality: 0.48), jpegLow.count <= 380_000 {
      return (jpegLow, "image/jpeg")
    }
    return nil
  }

  /// The view controller on top, and a screen path from its class. The path is nil when the class
  /// says nothing (plain or SwiftUI): then only the app can name it with `SessionReplay.screen`.
  func activeScreen(in window: UIWindow) -> (controller: UIViewController, name: String?)? {
    guard var vc = window.rootViewController else { return nil }
    // Standing for a nameless page of a tab: the app's own word on its tab bar.
    var tabTitle: String?
    while true {
      if let presented = vc.presentedViewController, !presented.isBeingDismissed,
        !(presented is UIAlertController), !(presented is UISearchController)
      {
        vc = presented
        tabTitle = nil
      } else if let nav = vc as? UINavigationController, let top = nav.topViewController {
        if top !== nav.viewControllers.first { tabTitle = nil }
        vc = top
      } else if let tab = vc as? UITabBarController, let selected = tab.selectedViewController {
        tabTitle = selected.tabBarItem?.title
        vc = selected
      } else {
        break
      }
    }
    let name = Self.screenName(String(describing: type(of: vc))) ?? TapTarget.clean(tabTitle)
    return (vc, name.map(Wire.normalizePath))
  }

  /// `TenantsViewController` → `Tenants`, `UIHostingController<CartView>` → `Cart`.
  static func screenName(_ type: String) -> String? {
    var name = type
    var suffixes = ["ViewController", "Controller"]
    if let open = type.firstIndex(of: "<") {
      name = String(type[type.index(after: open)...].dropLast())
      guard type[..<open].hasSuffix("HostingController"), name != "AnyView",
        name.range(of: "^[A-Z][A-Za-z0-9]*$", options: .regularExpression) != nil
      else { return nil }
      suffixes = ["View"]
    }
    if name == "UIViewController" { return nil }
    for suffix in suffixes where name.hasSuffix(suffix) && name.count > suffix.count {
      name = String(name.dropLast(suffix.count))
    }
    return name
  }

  func read(_ root: UIWindow) -> Layout {
    let area = root.bounds
    var result = Layout(width: Int(area.width), height: Int(area.height))
    var remaining = 250
    func walk(_ v: UIView, _ clip: CGRect) {
      guard !v.isHidden, v.alpha > 0 else { return }
      remaining -= 1
      let rect = v.convert(v.bounds, to: root).intersection(clip)
      guard !rect.isEmpty, !rect.isInfinite, !blocked.contains(v) else { return }
      let kind: Layout.Box.Kind?
      switch v {
      case is UITextInput: kind = .input
      case is WKWebView: return
      case is UILabel: kind = .label
      case is UISwitch: kind = .toggle
      case is UIControl: kind = .button
      case is UIImageView: kind = .image
      default:
        kind =
          v !== root && rect.width * rect.height < area.width * area.height * 0.85
            && v.backgroundColor != nil ? .panel : nil
      }
      if let kind {
        let h = kind == .label ? min(10, rect.height) : rect.height
        result.boxes.append(
          .init(
            x: Int(rect.minX), y: Int(rect.midY - h / 2), w: Int(rect.width), h: Int(h), kind: kind)
        )
        if kind != .panel { return }
      }
      for child in v.subviews {
        if remaining <= 0 { break }
        walk(child, v.clipsToBounds ? rect : clip)
      }
    }
    walk(root, area)
    return result
  }
}

final class TapObserver: UIGestureRecognizer {
  var handler: ((UITouch) -> Void)?
  var maskAllInputs = true
  private var start: CGPoint = .zero
  private var began: TimeInterval = 0
  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
    guard let touch = touches.first, event.allTouches?.count == 1,
      SessionReplay.reader.allowsTouch(touch.view, maskAllInputs: maskAllInputs)
    else {
      state = .failed
      return
    }
    start = touch.location(in: view)
    began = touch.timestamp
  }
  private func withinTap(_ touch: UITouch) -> Bool {
    let point = touch.location(in: view)
    return touch.timestamp - began <= 0.5 && hypot(point.x - start.x, point.y - start.y) <= 10
  }
  override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
    if let touch = touches.first, !withinTap(touch) { state = .failed }
  }
  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
    state = .failed
  }
  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
    if let touch = touches.first, withinTap(touch) { handler?(touch) }
    state = .failed
  }
  override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
  override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool {
    false
  }
}
