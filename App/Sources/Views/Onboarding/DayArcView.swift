import SwiftUI

/// "Vakitleriniz hazır" adımının görseli: günün yayı üzerinde altı vaktin gerçek aralıklarıyla işaretleri.
/// Yalnızca süslemedir; adlar ve saatler yayın altındaki ızgarada okunur, bu yüzden etiket çakışması olmaz.
struct DayArcView: View {
    /// İlk vakitten son vakte 0...1 aralığında konumlar (gün sırasıyla).
    let positions: [Double]
    /// Sıradaki vaktin `positions` içindeki sırası; bugünün vakitleri bittiyse `nil`.
    let nextIndex: Int?
    let reduceMotion: Bool

    @State private var revealed = false

    private let width: CGFloat = 280
    private let height: CGFloat = 104
    private let markerInset: CGFloat = 12

    var body: some View {
        ZStack {
            arcPath
                .trim(from: 0, to: revealed ? 1 : 0)
                .stroke(Color.primary.opacity(0.18), style: StrokeStyle(lineWidth: 2, lineCap: .round))

            Path { path in
                path.move(to: CGPoint(x: 0, y: baseline))
                path.addLine(to: CGPoint(x: width, y: baseline))
            }
            .stroke(Color(.separator), lineWidth: 1)

            ForEach(Array(positions.enumerated()), id: \.offset) { index, position in
                marker(index)
                    .position(point(at: position))
                    .opacity(revealed ? 1 : 0)
            }
        }
        .frame(width: width, height: height)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.8), value: revealed)
        .onAppear { revealed = true }
        .accessibilityHidden(true)
    }

    private var baseline: CGFloat { height - 10 }
    private var radius: CGSize { CGSize(width: width / 2 - 16, height: baseline - 12) }

    private var arcPath: Path {
        Path { path in
            let steps = 90
            for step in 0...steps {
                let point = point(degrees: 180 - 180 * Double(step) / Double(steps))
                if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        }
    }

    private func point(degrees: Double) -> CGPoint {
        let radians = degrees * .pi / 180
        return CGPoint(x: width / 2 + radius.width * cos(radians), y: baseline - radius.height * sin(radians))
    }

    /// Uçtaki işaretler ufuk çizgisinin biraz üstünde kalsın diye yay iki yandan içeriden başlar.
    private func point(at position: Double) -> CGPoint {
        point(degrees: 180 - markerInset - (180 - 2 * markerInset) * position)
    }

    @ViewBuilder
    private func marker(_ index: Int) -> some View {
        if index == nextIndex {
            Circle()
                .fill(Color.accentColor)
                .frame(width: 14, height: 14)
                .padding(5)
                .background(Color(.systemBackground), in: Circle())
                .overlay { Circle().strokeBorder(Color.accentColor.opacity(0.35), lineWidth: 1.5) }
        } else {
            let passed = nextIndex.map { index < $0 } ?? true
            Circle()
                .fill(passed ? Color.accentColor : Color(.systemBackground))
                .overlay { Circle().strokeBorder(Color.accentColor.opacity(passed ? 0 : 0.55), lineWidth: 1.5) }
                .frame(width: 9, height: 9)
        }
    }
}
