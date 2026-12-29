import SwiftUI
import UIKit
import VakitKit

/// Cüz değişirken sayfayı kitap gibi çevirir (CO-FR-012). Eski sayfanın görüntüsü yenisinin üstünde kıvrılır.
@MainActor final class PageTurner {
    enum Direction { case next, previous }

    fileprivate weak var view: PageTurnView?
    private(set) var isTurning = false

    /// Eski sayfayı yerinde dondurur; ardından alttaki sayfa değişebilir.
    func begin(_ direction: Direction) -> Bool {
        guard !isTurning, let view, view.cover(direction) else { return false }
        isTurning = true
        return true
    }

    func follow(_ progress: CGFloat) { view?.fold(progress) }

    func run(to end: CGFloat) async { await view?.run(to: end) }

    func end() {
        view?.clear()
        isTurning = false
    }
}

struct PageTurn: UIViewRepresentable {
    let turner: PageTurner
    let atmosphere: Atmosphere
    /// Metin yana çekilince: başlar, ilerler; sonda sayfa ya çevrilir ya yerine döner.
    let began: (PageTurner.Direction) -> Void
    let moved: (CGFloat) -> Void
    let ended: (_ isTurned: Bool) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeUIView(context: Context) -> PageTurnView { PageTurnView() }

    func updateUIView(_ view: PageTurnView, context: Context) {
        turner.view = view
        view.top = UIColor(atmosphere.top)
        view.bottom = UIColor(atmosphere.bottom)
        view.reduceMotion = reduceMotion
        view.began = began
        view.moved = moved
        view.ended = ended
    }
}

final class PageTurnView: UIView, UIGestureRecognizerDelegate {
    var began: (PageTurner.Direction) -> Void = { _ in }
    var moved: (CGFloat) -> Void = { _ in }
    var ended: (Bool) -> Void = { _ in }
    private var direction = PageTurner.Direction.next
    private lazy var pan = {
        let pan = UIPanGestureRecognizer(target: self, action: #selector(pull))
        pan.maximumNumberOfTouches = 1
        pan.delegate = self
        return pan
    }()
    var top = UIColor.white, bottom = UIColor.white
    var reduceMotion = false

    private let stage = CALayer()
    private let front = CALayer(), frontMask = CAShapeLayer()
    private let lifted = CALayer(), liftedMask = CAShapeLayer()
    private let paper = CALayer()
    private let shadow = CAShapeLayer()
    private let crease = CAGradientLayer(), sheen = CAGradientLayer()
    private var progress: CGFloat = 0
    private var run: Run?

    override init(frame: CGRect) {
        super.init(frame: frame)
        // Görünümün kendisi değil katmanı gizlenir: `isHidden` SwiftUI'ındır.
        stage.isHidden = true
        clipsToBounds = true
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
        layer.addSublayer(stage)
        crease.colors = [UIColor.clear.cgColor, UIColor.black.withAlphaComponent(0.2).cgColor]
        sheen.colors = [UIColor.clear, UIColor.white.withAlphaComponent(0.18), .clear, UIColor.black.withAlphaComponent(0.2)]
            .map(\.cgColor)
        sheen.locations = [0, 0.45, 0.7, 1]
        for gradient in [crease, sheen] {
            gradient.startPoint = CGPoint(x: 0, y: 0.5)
            gradient.endPoint = CGPoint(x: 1, y: 0.5)
            gradient.anchorPoint = CGPoint(x: 1, y: 0.5)
        }
        front.mask = frontMask
        lifted.mask = liftedMask
        lifted.anchorPoint = .zero
        paper.opacity = 0.9
        lifted.addSublayer(paper)
        lifted.addSublayer(sheen)
        shadow.fillColor = UIColor.black.cgColor
        shadow.shadowOpacity = 0.3
        shadow.shadowRadius = 14
        shadow.shadowOffset = .zero
        [crease, front, shadow, lifted].forEach(stage.addSublayer)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    /// Çekerken alttaki metin değişir; hareket metnin değil, bütün ekranın görünümüne bağlıdır ki kesilmesin.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        pan.view?.removeGestureRecognizer(pan)
        guard window != nil else { return }
        var responder: UIResponder? = self
        while let current = responder, !(current is UIViewController) { responder = current.next }
        (responder as? UIViewController)?.view.addGestureRecognizer(pan)
    }

    /// Dikey kaydırmaya karışmaz; yatay başlamayan hareketi hemen bırakır.
    override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        guard recognizer === pan else { return super.gestureRecognizerShouldBegin(recognizer) }
        let velocity = pan.velocity(in: self)
        return bounds.contains(pan.location(in: self)) && abs(velocity.x) > 1.5 * abs(velocity.y)
    }

    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
        other.view is UIScrollView
    }

    @objc private func pull() {
        let velocity = pan.velocity(in: self).x
        let way: CGFloat = direction == .next ? 1 : -1
        let share = min(1, max(0, pan.translation(in: self).x * way / max(1, bounds.width)))
        switch pan.state {
        case .began:
            // Mushafta sonraki sayfa soldan sağa çevrilir.
            direction = velocity >= 0 ? .next : .previous
            began(direction)
        case .changed:
            moved(share)
        case .ended:
            ended(velocity * way > 500 || share > 0.25 && velocity * way > -300)
        case .cancelled, .failed:
            ended(false)
        default:
            break
        }
    }

    /// Kaydırılan metnin o anki görüntüsünü alıp üstünü örter.
    fileprivate func cover(_ direction: PageTurner.Direction) -> Bool {
        guard bounds.width > 0, let window, let scroll = scrollView() else { return false }
        let mirrored = direction == .previous
        let place = scroll.convert(scroll.bounds, to: self)
        let page = convert(bounds, to: window)
        let format = UIGraphicsImageRendererFormat(for: traitCollection)
        format.opaque = false
        // `drawHierarchy` altındaki çizimi siler; metin önce tek başına alınır, sonra zeminin üstüne konur.
        let text = UIGraphicsImageRenderer(bounds: bounds, format: format).image { _ in
            scroll.drawHierarchy(in: place, afterScreenUpdates: false)
        }
        format.opaque = true
        let image = UIGraphicsImageRenderer(bounds: bounds, format: format).image { renderer in
            let context = renderer.cgContext
            if mirrored {
                context.translateBy(x: bounds.width, y: 0)
                context.scaleBy(x: -1, y: 1)
            }
            // Zemin bütün ekranın renk geçişidir.
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [top.cgColor, bottom.cgColor] as CFArray,
                                         locations: nil) {
                context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: -page.minY),
                                           end: CGPoint(x: 0, y: window.bounds.height - page.minY),
                                           options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
            text.draw(in: bounds)
        }
        let size = bounds.size
        still {
            stage.bounds = bounds
            stage.position = CGPoint(x: bounds.midX, y: bounds.midY)
            stage.setAffineTransform(mirrored ? CGAffineTransform(scaleX: -1, y: 1) : .identity)
            stage.opacity = 1
            front.contents = image.cgImage
            lifted.contents = image.cgImage
            front.frame = bounds
            lifted.setAffineTransform(.identity)
            lifted.frame = bounds
            paper.frame = bounds
            paper.backgroundColor = Self.back(top, bottom).cgColor
            crease.bounds = CGRect(x: 0, y: 0, width: 46, height: size.height * 2)
            sheen.bounds = CGRect(x: 0, y: 0, width: 90, height: size.height * 2)
        }
        fold(0)
        still { stage.isHidden = false }
        return true
    }

    func fold(_ value: CGFloat) {
        progress = value
        guard !reduceMotion else {
            still {
                frontMask.path = CGPath(rect: bounds, transform: nil)
                for layer in [lifted, shadow, crease] { layer.isHidden = true }
                stage.opacity = Float(1 - value)
            }
            return
        }
        let fold = PageFold(size: bounds.size, progress: value)
        still {
            for layer in [lifted, shadow, crease] { layer.isHidden = false }
            frontMask.path = Self.path(fold.front)
            liftedMask.path = Self.path(fold.lifted)
            lifted.setAffineTransform(fold.reflection)
            let outline = Self.path(fold.lifted, fold.reflection)
            shadow.path = outline
            shadow.shadowPath = outline
            // Kat başlarken ve biterken gölge birden belirmez.
            crease.opacity = Float(min(1, (1 - value) * 5, value * 8))
            shadow.opacity = Float(min(1, value * 8))
            for gradient in [crease, sheen] {
                gradient.position = fold.center
                gradient.setAffineTransform(CGAffineTransform(rotationAngle: fold.angle))
            }
        }
    }

    func run(to end: CGFloat) async {
        guard !stage.isHidden, progress != end else { return }
        await withCheckedContinuation { done in
            run = Run(from: progress, to: end) { [weak self] value, isLast in
                self?.fold(value)
                if isLast {
                    self?.run = nil
                    done.resume()
                }
            }
        }
    }

    fileprivate func clear() {
        still {
            stage.isHidden = true
            front.contents = nil
            lifted.contents = nil
        }
    }

    private func still(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }

    /// Aynı ekrandaki tek dikey metin.
    private func scrollView() -> UIScrollView? {
        func find(_ view: UIView) -> UIScrollView? {
            if let scroll = view as? UIScrollView { return scroll }
            return view.subviews.lazy.compactMap(find).first
        }
        var parent = superview
        while let current = parent {
            if let scroll = find(current) { return scroll }
            parent = current.superview
        }
        return nil
    }

    /// Kâğıdın arka yüzü ön yüzünden biraz açıktır.
    private static func back(_ top: UIColor, _ bottom: UIColor) -> UIColor {
        var a: (CGFloat, CGFloat, CGFloat) = (0, 0, 0), b = a
        top.getRed(&a.0, green: &a.1, blue: &a.2, alpha: nil)
        bottom.getRed(&b.0, green: &b.1, blue: &b.2, alpha: nil)
        let isDark = a.0 + a.1 + a.2 < 1.5
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat {
            let middle = (a + b) / 2
            return middle + (1 - middle) * (isDark ? 0.09 : 0.25)
        }
        return UIColor(red: mix(a.0, b.0), green: mix(a.1, b.1), blue: mix(a.2, b.2), alpha: 1)
    }

    private static func path(_ points: [CGPoint], _ transform: CGAffineTransform = .identity) -> CGPath {
        let path = CGMutablePath()
        if points.count > 2 {
            path.addLines(between: points, transform: transform)
            path.closeSubpath()
        }
        return path
    }

    /// Kalan yolla orantılı süren, yavaş başlayıp yavaş biten hareket.
    @MainActor private final class Run: NSObject {
        private let from: CGFloat, to: CGFloat
        private let step: (CGFloat, Bool) -> Void
        private var start: CFTimeInterval?
        private var link: CADisplayLink?

        init(from: CGFloat, to: CGFloat, step: @escaping (CGFloat, Bool) -> Void) {
            self.from = from
            self.to = to
            self.step = step
            super.init()
            link = CADisplayLink(target: self, selector: #selector(tick))
            link?.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
            link?.add(to: .main, forMode: .common)
        }

        @objc private func tick(_ link: CADisplayLink) {
            let begin = start ?? link.timestamp
            start = begin
            let duration = 0.26 + 0.52 * abs(to - from)
            let t = min(1, (link.targetTimestamp - begin) / duration)
            let eased = t < 0.5 ? 2 * t * t : 1 - 2 * (1 - t) * (1 - t)
            if t >= 1 { link.invalidate() }
            step(from + (to - from) * eased, t >= 1)
        }
    }
}
