import VakitKit
import SwiftUI

/// İnce çizgili kadran (K işareti + 30°'lik çentikler) ve kıble oku. (K-FR-051)
/// Kart, rozet ve illüstrasyon yoktur; vurgu rengi yalnızca hizalı durumdaki okta kullanılır.
struct QiblaDial: View {
    let atmosphere: Atmosphere
    let dialRotation: Double
    let arrowRotation: Double
    let isAligned: Bool
    let size: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            dial
                .rotationEffect(.degrees(dialRotation))

            QiblaArrow()
                .fill(isAligned ? atmosphere.accent : atmosphere.ink)
                .frame(width: 18, height: size * 0.78)
                .rotationEffect(.degrees(arrowRotation))

            Circle()
                .fill(atmosphere.ink)
                .frame(width: 5, height: 5)
        }
        .frame(width: size, height: size)
        // Hareketi azalt: dönüş doğrudan, hizalı geçişi anlık. (K-FR-042)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: arrowRotation)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: dialRotation)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: isAligned)
    }

    private var dial: some View {
        let line = atmosphere.ink.opacity(0.12)
        return ZStack {
            Circle()
                .stroke(line, lineWidth: 1)

            ForEach(1..<12, id: \.self) { index in
                Rectangle()
                    .fill(line)
                    .frame(width: 1, height: 10)
                    .offset(y: -size / 2 + 5)
                    .rotationEffect(.degrees(Double(index) * 30))
            }

            Text(PanelText.string("K"))
                .font(.footnote)
                // Kadran içindeki işaret; AX boyutlarında kadranı taşırmasın.
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .foregroundStyle(atmosphere.inkSecondary)
                .offset(y: -size / 2 + 20)
        }
    }
}

/// İnce gövdeli, tek uçlu ok; merkezden yukarı bakar.
struct QiblaArrow: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let midX = rect.midX
        let shaftWidth: CGFloat = 1.5
        let headHeight = min(rect.width * 1.1, rect.height * 0.2)
        // Gövde: merkezden başın tabanına.
        path.addRect(CGRect(x: midX - shaftWidth / 2, y: rect.minY + headHeight - 1, width: shaftWidth, height: rect.midY - rect.minY - headHeight + 1))
        // Baş.
        path.move(to: CGPoint(x: midX, y: rect.minY))
        path.addLine(to: CGPoint(x: midX + rect.width / 2, y: rect.minY + headHeight))
        path.addLine(to: CGPoint(x: midX, y: rect.minY + headHeight * 0.78))
        path.addLine(to: CGPoint(x: midX - rect.width / 2, y: rect.minY + headHeight))
        path.closeSubpath()
        return path
    }
}
