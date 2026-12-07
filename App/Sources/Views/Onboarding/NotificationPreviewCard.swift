import SwiftUI

/// Üçüncü adımdaki örnek bildirim kartı. Giriş animasyonu yalnızca bir kez oynar.
struct NotificationPreviewCard: View {
    let atmosphere: Atmosphere
    let prayerName: String
    let detail: String
    let reduceMotion: Bool

    @State private var appeared = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(atmosphere.accent)
                .frame(width: 38, height: 38)
                .overlay {
                    CrescentMark(color: atmosphere.onAccent, size: 22)
                }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("HUZUR")
                        .font(.caption2)
                        .foregroundStyle(atmosphere.inkSecondary)
                    Spacer(minLength: 8)
                    Text("şimdi")
                        .font(.caption2)
                        .foregroundStyle(atmosphere.inkSecondary)
                }
                Text("\(prayerName) vakti")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(atmosphere.ink)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(atmosphere.inkSecondary)
            }
        }
        .padding(14)
        .background(
            Color.white.opacity(0.12),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(atmosphere.ink.opacity(0.15), lineWidth: 0.5)
        )
        .offset(y: appeared || reduceMotion ? 0 : -12)
        .opacity(appeared || reduceMotion ? 1 : 0)
        .onAppear {
            guard !appeared else { return }
            withAnimation(.easeOut(duration: 0.5).delay(0.15)) {
                appeared = true
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Örnek bildirim: \(prayerName) vakti, \(detail)")
    }
}
