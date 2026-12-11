import VakitKit
import SwiftUI

/// Pusula kadranı: sabit üst işaretçi (telefonun baktığı yön), dönen K/D/G/B kadranı,
/// kadrandaki Kâbe işareti, işaretçiden Kâbe'ye kalan dönüş yayı ve ortada yön oku. (K-FR-051)
/// Hizalanınca işaretçi, Kâbe işareti ve orta daire yeşile döner.
struct QiblaDial: View {
    enum Mode {
        /// Canlı pusula.
        case live
        /// İlk okuma bekleniyor: ok, yay ve Kâbe işareti çizilmez.
        case waiting
        /// Pusula yok: üst kuzeydir, telefon işaretçisi çizilmez.
        case northUp
    }

    let atmosphere: Atmosphere
    let alignedColor: Color
    let onAlignedColor: Color
    /// −başlık, sarılmamış.
    let dialRotation: Double
    /// Kâbe'nin ekrandaki açısı (kıble − başlık), sarılmamış.
    let qiblaRotation: Double
    let isAligned: Bool
    let mode: Mode

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let badgeSize: CGFloat = 46
    private static let indicatorHeight: CGFloat = 16
    private static let ringWidth: CGFloat = 8

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            // Halka yarıçapı: dışında Kâbe işaretinin yarısı ve üst işaretçi için yer kalır.
            let radius = max(0, side / 2 - Self.badgeSize / 2 - Self.indicatorHeight - 4)

            ZStack {
                Circle()
                    .stroke(atmosphere.separator, lineWidth: Self.ringWidth)
                    .frame(width: radius * 2, height: radius * 2)

                face(radius: radius)
                    .rotationEffect(.degrees(dialRotation))

                if mode != .waiting {
                    TurnArc(rotation: qiblaRotation)
                        .stroke(atmosphere.ink, style: StrokeStyle(lineWidth: Self.ringWidth, lineCap: .round))
                        .frame(width: radius * 2, height: radius * 2)
                        .opacity(isAligned ? 0 : 1)

                    center(radius: radius)

                    kaabaBadge
                        // Halkada döner, simgenin kendisi dik kalır.
                        .rotationEffect(.degrees(-qiblaRotation))
                        .offset(y: -radius)
                        .rotationEffect(.degrees(qiblaRotation))
                }

                if mode != .northUp {
                    PointerTriangle()
                        .fill(isAligned ? alignedColor : atmosphere.ink)
                        .frame(width: 22, height: Self.indicatorHeight)
                        .offset(y: -(radius + Self.badgeSize / 2 + Self.indicatorHeight / 2 + 3))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        // Hareketi azalt: dönüş doğrudan, hizalı geçişi anlık. (K-FR-042)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: qiblaRotation)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: dialRotation)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: isAligned)
    }

    private func face(radius: CGFloat) -> some View {
        let tickRadius = radius - Self.ringWidth / 2 - 5
        let letters = [PanelText.string("K"), PanelText.string("D"), PanelText.string("G"), PanelText.string("B")]
        return ZStack {
            Ticks(step: 5, skipping: 30, length: 6)
                .stroke(atmosphere.ink.opacity(0.25), lineWidth: 1)
                .frame(width: tickRadius * 2, height: tickRadius * 2)
            Ticks(step: 30, skipping: nil, length: 11)
                .stroke(atmosphere.ink.opacity(0.7), lineWidth: 2)
                .frame(width: tickRadius * 2, height: tickRadius * 2)

            ForEach(letters.indices, id: \.self) { index in
                let angle = Double(index) * 90
                Text(letters[index])
                    .font(index == 0 ? .title3.weight(.bold) : .callout.weight(.semibold))
                    // Kadran içindeki işaret; AX boyutlarında kadranı taşırmasın.
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    .foregroundStyle(index == 0 ? atmosphere.ink : atmosphere.inkSecondary)
                    // Kadranla birlikte dönse de harf dik okunur.
                    .rotationEffect(.degrees(-angle - dialRotation))
                    .offset(y: -(tickRadius - 28))
                    .rotationEffect(.degrees(angle))
            }
        }
    }

    private func center(radius: CGFloat) -> some View {
        let diameter = max(0, (radius - 58) * 2)
        return ZStack {
            Circle()
                .fill(isAligned ? alignedColor : atmosphere.ink.opacity(0.06))
                .frame(width: diameter, height: diameter)
            Image(systemName: "arrow.up")
                .resizable()
                .scaledToFit()
                .fontWeight(.semibold)
                .foregroundStyle(isAligned ? onAlignedColor : atmosphere.ink)
                .frame(width: diameter * 0.56, height: diameter * 0.56)
                .rotationEffect(.degrees(qiblaRotation))
        }
    }

    private var kaabaBadge: some View {
        let fill = isAligned ? alignedColor : atmosphere.ink
        let glyph = isAligned ? onAlignedColor : atmosphere.top
        return ZStack {
            Circle()
                .fill(fill)
            Circle()
                .strokeBorder(atmosphere.top, lineWidth: 2)
            KaabaGlyph(color: glyph, band: fill)
        }
        .frame(width: Self.badgeSize, height: Self.badgeSize)
    }
}

/// Kâbe'nin sade köşeden görünüşü: üç yüzlü küp ve kuşak.
private struct KaabaGlyph: View {
    let color: Color
    /// Kuşağın rengi (işaretin zemini).
    let band: Color

    var body: some View {
        ZStack {
            CubeFace.top.fill(color.opacity(0.55))
            CubeFace.left.fill(color)
            CubeFace.right.fill(color.opacity(0.8))
            CubeFace.band.stroke(band, lineWidth: 2)
        }
        .frame(width: 24, height: 26)
    }
}

/// Küpün yüzleri, birim karede köşe noktalarıyla.
private struct CubeFace: Shape {
    let points: [CGPoint]
    var closed = true

    static let top = CubeFace(points: [CGPoint(x: 0.5, y: 0), CGPoint(x: 1, y: 0.22), CGPoint(x: 0.5, y: 0.44), CGPoint(x: 0, y: 0.22)])
    static let left = CubeFace(points: [CGPoint(x: 0, y: 0.22), CGPoint(x: 0.5, y: 0.44), CGPoint(x: 0.5, y: 1), CGPoint(x: 0, y: 0.78)])
    static let right = CubeFace(points: [CGPoint(x: 0.5, y: 0.44), CGPoint(x: 1, y: 0.22), CGPoint(x: 1, y: 0.78), CGPoint(x: 0.5, y: 1)])
    static let band = CubeFace(points: [CGPoint(x: 0, y: 0.41), CGPoint(x: 0.5, y: 0.63), CGPoint(x: 1, y: 0.41)], closed: false)

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addLines(points.map { CGPoint(x: rect.minX + $0.x * rect.width, y: rect.minY + $0.y * rect.height) })
        if closed { path.closeSubpath() }
        return path
    }
}

/// Üst işaretçiden (12 yönü) Kâbe işaretine en kısa yay.
private struct TurnArc: Shape {
    /// Sarılmamış açı; animasyon boyunca Kâbe işaretiyle aynı değerden geçer.
    var rotation: Double

    var animatableData: Double {
        get { rotation }
        set { rotation = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let relative = Qibla.relativeAngle(qibla: rotation, heading: 0)
        var path = Path()
        path.addArc(
            center: CGPoint(x: rect.midX, y: rect.midY),
            radius: rect.width / 2,
            startAngle: .degrees(-90),
            endAngle: .degrees(-90 + relative),
            // SwiftUI'nin y ekseni aşağı baktığı için `false` ekranda saat yönüdür.
            clockwise: relative < 0
        )
        return path
    }
}

private struct Ticks: Shape {
    let step: Int
    let skipping: Int?
    let length: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let radius = rect.width / 2
        for degrees in stride(from: 0, to: 360, by: step) {
            if let skipping, degrees.isMultiple(of: skipping) { continue }
            let angle = Double(degrees) * .pi / 180
            let direction = CGPoint(x: sin(angle), y: -cos(angle))
            path.move(to: CGPoint(x: rect.midX + direction.x * radius, y: rect.midY + direction.y * radius))
            path.addLine(to: CGPoint(x: rect.midX + direction.x * (radius - length), y: rect.midY + direction.y * (radius - length)))
        }
        return path
    }
}

/// Aşağı bakan, sabit üst işaretçi.
private struct PointerTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
