import HuzurKit
import SwiftUI

/// İkinci adımın hero görseli: güneşin gün yayı ve üzerinde altı vakit işareti.
/// Konum yokken saatler "--:--" gösterir; konum gelince sırayla belirir.
struct DayArcView: View {
    let atmosphere: Atmosphere
    /// Konum seçilince doldurulur; `nil` ise yer tutucu gösterilir.
    let clocks: [Prayer: String]?
    let next: Prayer?
    let reduceMotion: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var measuredWidth: CGFloat = 327
    /// Adım ekrana geldiğinde yay soldan sağa çizilir, işaretler güneşin yolunu izleyerek belirir.
    @State private var revealed = false

    /// Adım geçişi (0,35 sn) bittikten sonra başlar ki animasyon görünsün.
    private let revealDelay: Double = 0.4
    private let drawDuration: Double = 1.1

    /// Sağ ufuktan ölçülen açılar (derece).
    private static let angles: [(prayer: Prayer, degrees: Double)] = [
        (.imsak, 172), (.gunes, 152), (.ogle, 90), (.ikindi, 48), (.aksam, 22), (.yatsi, 8)
    ]

    private let sideInset: CGFloat = 24
    private let topInset: CGFloat = 12
    private let labelWidth: CGFloat = 52
    private let labelHeight: CGFloat = 30

    private var radius: CGFloat { max(measuredWidth / 2 - sideInset, 80) }
    private var totalHeight: CGFloat { radius + topInset + 48 }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Prayer.allCases, id: \.self) { prayer in
                        let clock = clocks?[prayer]
                        Text(PanelText.string("\(prayer.displayName) \(clock ?? "--:--")", arguments: [.text("\(prayer.displayName)"), .text("\(clock ?? "--:--")")]))
                            .font(.body.weight(prayer == next ? .semibold : .regular))
                            .foregroundStyle(atmosphere.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityLabel(spokenTime(prayer, clock: clock))
                    }
                }
            } else {
                arc
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var arc: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let r = max(width / 2 - sideInset, 80)
            let cx = width / 2
            let base = r + topInset

            ZStack(alignment: .topLeading) {
                arcPath(cx: cx, base: base, r: r)
                    .trim(from: 0, to: revealed ? 1 : 0)
                    .stroke(atmosphere.ink.opacity(0.22), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .animation(reduceMotion ? nil : .easeInOut(duration: drawDuration).delay(revealDelay), value: revealed)
                    .accessibilityHidden(true)

                Path { path in
                    path.move(to: CGPoint(x: cx - r - 12, y: base))
                    path.addLine(to: CGPoint(x: cx + r + 12, y: base))
                }
                .stroke(atmosphere.separator, lineWidth: 0.75)
                .accessibilityHidden(true)

                ForEach(Array(Self.angles.enumerated()), id: \.offset) { index, item in
                    let dot = point(degrees: item.degrees, cx: cx, base: base, r: r)
                    let delay = markerDelay(degrees: item.degrees)
                    marker(item.prayer, at: dot)
                        .scaleEffect(revealed ? 1 : 0.2)
                        .opacity(revealed ? 1 : 0)
                        .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.6).delay(delay), value: revealed)
                        .position(dot)
                    label(item.prayer, index: index, dot: dot, width: width, base: base)
                        .opacity(revealed ? 1 : 0)
                        .offset(y: revealed ? 0 : 6)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.4).delay(delay + 0.05), value: revealed)
                }
            }
        }
        .frame(height: totalHeight)
        // Saat etiketleri sabit çerçevelidir; çok büyük yazı boyutlarında üst üste binmesin. Bilgi VoiceOver etiketlerinde tamdır.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .onAppear { revealed = true }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { measuredWidth = $0 }
    }

    /// İşaret, yayın çizgisi o noktaya ulaştığında belirir (yay 180°'den 0°'ye çizilir).
    private func markerDelay(degrees: Double) -> Double {
        revealDelay + drawDuration * (180 - degrees) / 180
    }

    // MARK: - Geometry

    private func point(degrees: Double, cx: CGFloat, base: CGFloat, r: CGFloat) -> CGPoint {
        let radians = degrees * .pi / 180
        return CGPoint(x: cx + r * cos(radians), y: base - r * sin(radians))
    }

    private func arcPath(cx: CGFloat, base: CGFloat, r: CGFloat) -> Path {
        Path { path in
            let steps = 90
            for step in 0...steps {
                let degrees = 180 - 180 * Double(step) / Double(steps)
                let p = point(degrees: degrees, cx: cx, base: base, r: r)
                if step == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
        }
    }

    // MARK: - Marker & label

    @ViewBuilder
    private func marker(_ prayer: Prayer, at dot: CGPoint) -> some View {
        if prayer == next && clocks != nil {
            ZStack {
                PulseRing(color: atmosphere.accent, reduceMotion: reduceMotion)
                Circle()
                    .fill(atmosphere.accent.opacity(0.45))
                    .frame(width: 12, height: 12)
                    .blur(radius: 7)
                Circle()
                    .fill(atmosphere.accent)
                    .frame(width: 12, height: 12)
            }
            .frame(width: 12, height: 12)
            .accessibilityHidden(true)
        } else {
            Circle()
                .fill(atmosphere.ink.opacity(0.5))
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)
        }
    }

    private func labelCenter(_ prayer: Prayer, dot: CGPoint, width: CGFloat, base: CGFloat) -> CGPoint {
        switch prayer {
        case .imsak, .yatsi:
            // Uçlardaki etiketler ufkun altına, kenarlara taşmayacak şekilde yerleşir.
            let half = labelWidth / 2
            return CGPoint(
                x: min(max(dot.x, half), width - half),
                y: base + 10 + labelHeight / 2
            )
        case .ogle:
            return CGPoint(x: dot.x, y: dot.y + 12 + labelHeight / 2)
        default:
            // Yayın içine doğru, işaretin yanına.
            let inward: CGFloat = dot.x < width / 2 ? 1 : -1
            let dx = inward * (labelWidth / 2 + 4)
            return CGPoint(x: dot.x + dx, y: dot.y + 10 + labelHeight / 2 - 4)
        }
    }

    private func label(_ prayer: Prayer, index: Int, dot: CGPoint, width: CGFloat, base: CGFloat) -> some View {
        let isNext = prayer == next && clocks != nil
        let clock = clocks?[prayer]
        let center = labelCenter(prayer, dot: dot, width: width, base: base)
        let ready = clocks != nil
        return VStack(spacing: 2) {
            Text(prayer.displayName)
                .font(.caption2.weight(isNext ? .semibold : .regular))
                .foregroundStyle(isNext ? atmosphere.ink : atmosphere.inkSecondary)
            Text(clock ?? "--:--")
                .font(.caption.monospacedDigit().weight(isNext ? .semibold : .regular))
                .foregroundStyle(atmosphere.ink)
                .opacity(ready ? 1 : 0.45)
                .offset(y: ready || reduceMotion ? 0 : 4)
                .animation(
                    reduceMotion ? nil : .easeOut(duration: 0.35).delay(Double(index) * 0.05),
                    value: ready
                )
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(width: labelWidth, height: labelHeight)
        .position(center)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenTime(prayer, clock: clock))
        // Yay üzerindeki konumdan bağımsız olarak VoiceOver vakitleri gün sırasıyla okusun.
        .accessibilitySortPriority(Double(Self.angles.count - index))
    }

    private func spokenTime(_ prayer: Prayer, clock: String?) -> String {
        if let clock {
            return PanelText.string("\(prayer.displayName) \(clock)", arguments: [.text("\(prayer.displayName)"), .text("\(clock)")])
        }
        return PanelText.string("\(prayer.displayName) henüz hesaplanmadı", arguments: [.text("\(prayer.displayName)")])
    }
}

/// Sıradaki vaktin işaretinden yayılan sakin bir halka.
private struct PulseRing: View {
    let color: Color
    let reduceMotion: Bool
    @State private var pulsing = false

    var body: some View {
        Circle()
            .stroke(color, lineWidth: 1.5)
            .frame(width: 12, height: 12)
            .scaleEffect(pulsing ? 2.8 : 1)
            .opacity(reduceMotion ? 0 : (pulsing ? 0 : 0.8))
            .animation(
                reduceMotion ? nil : .easeOut(duration: 2).repeatForever(autoreverses: false),
                value: pulsing
            )
            .onAppear { if !reduceMotion { pulsing = true } }
    }
}
