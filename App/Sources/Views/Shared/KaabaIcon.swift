import SwiftUI

/// Kıble düğmesinin simgesi: kuşağı ve kapısıyla Kâbe. Android'deki `HomeGlyph.KAABA` ile aynı çizim.
struct KaabaIcon: View {
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 23

    var body: some View {
        KaabaShape()
            .fill(style: FillStyle(eoFill: true))
            .frame(width: size, height: size)
    }
}

/// Yüzler 24 birimlik karede; kapı, çift-tek dolguyla sağ yüzden oyulur.
private struct KaabaShape: Shape {
    private static let faces: [[(CGFloat, CGFloat)]] = [
        [(12, 1.9), (20.3, 4.75), (12, 7.6), (3.7, 4.75)],
        [(3, 5.9), (11.55, 8.82), (11.55, 10.92), (3, 8)],
        [(12.45, 8.82), (21, 5.9), (21, 8), (12.45, 10.92)],
        [(3, 9.4), (11.55, 12.32), (11.55, 21.22), (3, 18.3)],
        [(12.45, 12.32), (21, 9.4), (21, 18.3), (12.45, 21.22)],
        [(15.2, 14.18), (18, 13.22), (18, 18.12), (15.2, 19.08)],
    ]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for face in Self.faces {
            path.addLines(face.map { CGPoint(x: rect.minX + $0.0 / 24 * rect.width, y: rect.minY + $0.1 / 24 * rect.height) })
            path.closeSubpath()
        }
        return path
    }
}
