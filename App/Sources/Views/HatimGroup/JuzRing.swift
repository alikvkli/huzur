import SwiftUI
import VakitKit

/// Her parçası bir cüz olan ilerleme halkası. Anlamı yanındaki metin ve erişilebilirlik etiketi taşır.
struct JuzRing<Center: View>: View {
    let juz: [HatimGroup.Juz]
    /// Kullanıcının sıradaki cüzü kalın ve koyu çizilir.
    var next: Int?
    let size: CGFloat
    let lineWidth: CGFloat
    let atmosphere: Atmosphere
    @ViewBuilder let center: Center

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ForEach(juz) { item in
                JuzArc(index: item.n - 1, lineWidth: lineWidth)
                    .stroke(color(item), lineWidth: item.n == next ? lineWidth + 4 : lineWidth)
            }
            center
        }
        .frame(width: size, height: size)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.45), value: juz)
        .replayMasked()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PanelText.string("30 cüzün \(readCount) tanesi okundu", arguments: [.integer(readCount)]))
    }

    private var readCount: Int { juz.count(where: \.read) }

    private func color(_ item: HatimGroup.Juz) -> Color {
        if item.read { return atmosphere.accent }
        if item.n == next { return atmosphere.ink }
        return atmosphere.ink.opacity(item.isFree ? 0.11 : 0.36)
    }
}

private struct JuzArc: Shape {
    let index: Int
    let lineWidth: CGFloat

    func path(in rect: CGRect) -> Path {
        let radius = (min(rect.width, rect.height) - lineWidth) / 2 - 2
        let step = 360.0 / Double(Hatim.juzCount)
        // Boşluk çizgi kalınlığıyla büyür; küçük halkada da parçalar ayrı görünür.
        let gap = max(step * 0.24, Double(lineWidth) * 0.55 / Double(radius) * 180 / .pi)
        let start = Double(index) * step - 90 + gap / 2
        var path = Path()
        path.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: radius,
                    startAngle: .degrees(start), endAngle: .degrees(start + step - gap), clockwise: false)
        return path
    }
}
