import VakitKit
import SwiftUI

/// Özel günde ana sayfadaki tek satırlık tebrik önerisi (TB-FR-060).
struct GreetingSuggestionRow: View {
    /// Önerilen kategorinin paneldeki adı (ör. "Cuma", "Kandil").
    let categoryName: String
    let atmosphere: Atmosphere
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(PanelText.string("\(categoryName) tebrikleri", arguments: [.text(categoryName)]))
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
