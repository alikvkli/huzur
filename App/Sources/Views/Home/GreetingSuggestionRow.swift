import HuzurKit
import SwiftUI

/// Özel günde ana sayfadaki tek satırlık tebrik önerisi (TB-FR-060).
struct GreetingSuggestionRow: View {
    /// Önerilen kategori cuma mı; metin buna göre seçilir.
    let isFriday: Bool
    let atmosphere: Atmosphere
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(isFriday
                    ? PanelText.string("Bugün Cuma — paylaşmak için tebrikler")
                    : PanelText.string("Bugün özel bir gün — paylaşmak için tebrikler"))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.forward")
                    .font(.caption.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(atmosphere.accent)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.greetingSuggestion")
    }
}
