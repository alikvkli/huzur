import SwiftUI
import VakitKit

/// Okunan satırın yanındaki işaretin yeri (CO-FR-011). Kaydırırken değişir; yalnızca `LineMarkerView` izler.
@MainActor @Observable final class LineMarker {
    /// Ekrandaki yükseklik: durunca satırın tam ortası.
    var y: CGFloat = 0
    /// Okuyanın bıraktığı yükseklik; satıra oturmalar üst üste binip işareti kaydırmaz.
    @ObservationIgnored var rest: CGFloat = 0
    @ObservationIgnored var height: CGFloat = 0
    var isDragging = false
    /// Yeniden açılınca satır kısa süre belirir.
    var isShown = false

    func put(_ y: CGFloat) {
        self.y = y
        rest = y
    }
}

struct LineMarkerView: View {
    let marker: LineMarker
    let progress: JuzProgress
    let lineHeight: CGFloat
    let atmosphere: Atmosphere
    /// Çekilirken ve bırakılınca.
    let moved: (_ ended: Bool) -> Void
    @State private var start: CGFloat?

    private static let size = CGSize(width: 15, height: 28)

    var body: some View {
        ZStack(alignment: .topTrailing) {
            UnevenRoundedRectangle(topLeadingRadius: 14, bottomLeadingRadius: 14)
                .fill(atmosphere.accent)
                .opacity(marker.isShown || marker.isDragging ? 0.14 : 0)
                // Yalnızca belirişi yumuşar; yeri işaretle birlikte değişir.
                .animation(.easeOut(duration: 0.4), value: marker.isShown || marker.isDragging)
                .frame(height: lineHeight * 0.86)
                .padding(.leading, 12)
                .offset(y: marker.y - lineHeight * 0.43)
                .allowsHitTesting(false)
            HStack(spacing: 10) {
                if marker.isDragging {
                    Text(verbatim: QuranIndex.label(progress.place))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(atmosphere.onAccent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(atmosphere.accent, in: Capsule())
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }
                Pointer()
                    .fill(atmosphere.accent)
                    .shadow(color: .black.opacity(0.18), radius: 3, y: 1)
                    .frame(width: Self.size.width, height: Self.size.height)
                    // Dar: satırın ilk kelimesine dokunulabilir.
                    .frame(width: 32, height: 48, alignment: .trailing)
                    .contentShape(Rectangle())
                    .gesture(drag)
            }
            .frame(height: 48)
            .offset(y: marker.y - 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        .clipped()
        .sensoryFeedback(.selection, trigger: marker.isDragging)
        // Ekran okuyucu metni ayet ayet gezer; orada işaret yoktur.
        .accessibilityHidden(true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { marker.height = $0 }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .global)
            .onChanged { value in
                let from = start ?? marker.y
                start = from
                if !marker.isDragging { withAnimation(.easeOut(duration: 0.15)) { marker.isDragging = true } }
                marker.put(min(max(lineHeight / 2, marker.height - lineHeight / 2), max(lineHeight / 2, from + value.translation.height)))
                moved(false)
            }
            .onEnded { _ in
                start = nil
                moved(true)
                withAnimation(.easeOut(duration: 0.4).delay(0.5)) { marker.isDragging = false }
            }
    }

    /// Kenara yaslı, ucu satırı gösteren yumuşak köşeli işaret.
    private struct Pointer: Shape {
        func path(in rect: CGRect) -> Path {
            let shoulder = rect.minX + rect.width * 0.28
            var path = Path()
            path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addArc(tangent1End: CGPoint(x: shoulder + 6, y: rect.minY), tangent2End: CGPoint(x: rect.minX, y: rect.midY), radius: 4)
            path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.midY), tangent2End: CGPoint(x: shoulder + 6, y: rect.maxY), radius: 3)
            path.addArc(tangent1End: CGPoint(x: shoulder + 6, y: rect.maxY), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY), radius: 4)
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.closeSubpath()
            return path
        }
    }
}
