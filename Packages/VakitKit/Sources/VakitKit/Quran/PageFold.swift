import CoreGraphics

/// Kitap sayfasının çevrilirkenki hâli (CO-FR-012). Sayfa sol alt köşesinden kalkar, kat çizgisi sağa ilerler ve
/// dikleşir. Önceki cüze dönerken aynı hareket aynalanır.
public struct PageFold: Equatable, Sendable {
    private static let tilt: CGFloat = 0.3

    /// Kat çizgisinin ortası ve eğimi.
    public let center: CGPoint
    public let angle: CGFloat
    /// Sayfanın henüz kalkmamış bölümü.
    public let front: [CGPoint]
    /// Kalkan bölümün sayfadaki yeri; ekranda `reflection` ile katın öbür yanına geçer.
    public let lifted: [CGPoint]
    /// Kat çizgisine göre yansıma.
    public let reflection: CGAffineTransform

    public init(size: CGSize, progress: CGFloat) {
        let p = min(1, max(0, progress))
        let start = -size.height / 2 * tan(Self.tilt)
        angle = -Self.tilt * (1 - p)
        center = CGPoint(x: start + (size.width - start) * p, y: size.height / 2)
        let nx = cos(angle), ny = sin(angle)
        front = Self.clip(size, center, nx, ny)
        lifted = Self.clip(size, center, -nx, -ny)
        let distance = 2 * (center.x * nx + center.y * ny)
        reflection = CGAffineTransform(a: 1 - 2 * nx * nx, b: -2 * nx * ny, c: -2 * nx * ny, d: 1 - 2 * ny * ny,
                                       tx: distance * nx, ty: distance * ny)
    }

    /// Sayfanın, çizginin (nx, ny) yönünde kalan bölümü.
    private static func clip(_ size: CGSize, _ center: CGPoint, _ nx: CGFloat, _ ny: CGFloat) -> [CGPoint] {
        let corners = [CGPoint.zero, CGPoint(x: size.width, y: 0), CGPoint(x: size.width, y: size.height),
                       CGPoint(x: 0, y: size.height)]
        func side(_ point: CGPoint) -> CGFloat { (point.x - center.x) * nx + (point.y - center.y) * ny }
        var result: [CGPoint] = []
        for (index, a) in corners.enumerated() {
            let b = corners[(index + 1) % 4], da = side(a), db = side(b)
            if da >= 0 { result.append(a) }
            if da * db < 0 {
                let t = da / (da - db)
                result.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
            }
        }
        return result
    }
}
