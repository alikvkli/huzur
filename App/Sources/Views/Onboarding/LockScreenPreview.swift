import SwiftUI

/// Üçüncü adımın hero görseli: kilit ekranında vakit bildirimi örneği.
struct LockScreenPreview: View {
    let atmosphere: Atmosphere
    let prayerName: String
    let detail: String
    /// Kilit ekranındaki saat; bildirimin "şimdi" düştüğü vakitle aynı olmalı.
    let clock: String
    let reduceMotion: Bool

    @State private var appeared = false

    private let phoneWidth: CGFloat = 270
    private let phoneHeight: CGFloat = 290

    private var dateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
        return formatter.string(from: .now).capitalized(with: formatter.locale)
    }

    private var timeText: String { clock }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 44, style: .continuous)
        ZStack(alignment: .top) {
            shape
                .fill(Atmosphere.forPrayer(.yatsi, colorScheme: .dark).background)
            shape
                .fill(Color.black.opacity(0.25))
            shape
                .stroke(atmosphere.ink.opacity(0.18), lineWidth: 3)

            Capsule()
                .fill(Color.black)
                .frame(width: 80, height: 22)
                .padding(.top, 12)

            VStack(spacing: 0) {
                Text(dateText)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white.opacity(0.85))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(timeText)
                    .font(.system(size: 64, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.top, -2)

                notificationStack
                    .padding(.top, 16)
                    .padding(.horizontal, 12)
            }
            .padding(.top, 52)
        }
        .frame(width: phoneWidth, height: phoneHeight)
        // Sabit boyutlu telefon çizimi; büyük yazı boyutlarında içerik taşmasın. Bilgi VoiceOver etiketinde tamdır.
        .dynamicTypeSize(...DynamicTypeSize.large)
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0),
                    .init(color: .black, location: 0.7),
                    .init(color: .clear, location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .environment(\.colorScheme, .dark)
        .onAppear {
            guard !appeared else { return }
            if reduceMotion {
                withAnimation(.easeOut(duration: 0.3).delay(0.2)) { appeared = true }
            } else {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.75).delay(0.7)) { appeared = true }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Örnek bildirim: \(prayerName) vakti, \(detail.replacingOccurrences(of: " · ", with: ", "))")
    }

    private var notificationStack: some View {
        let card = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return HStack(alignment: .top, spacing: 10) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(atmosphere.accent)
                .frame(width: 32, height: 32)
                .overlay { CrescentMark(color: atmosphere.onAccent, size: 18) }

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Huzur")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.white)
                    Spacer(minLength: 8)
                    Text("şimdi")
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.6))
                }
                Text("\(prayerName) vakti")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.white)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(Color.white.opacity(0.85))
            }
            .lineLimit(1)
        }
        .padding(12)
        .background(.ultraThinMaterial, in: card)
        .background {
            card
                .fill(.ultraThinMaterial)
                .scaleEffect(0.92, anchor: .bottom)
                .offset(y: 10)
                .opacity(0.55)
        }
        .offset(y: appeared || reduceMotion ? 0 : -40)
        .scaleEffect(appeared || reduceMotion ? 1 : 0.94)
        .opacity(appeared ? 1 : 0)
    }
}
