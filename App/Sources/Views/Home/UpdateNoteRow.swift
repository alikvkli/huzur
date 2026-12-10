import VakitKit
import SwiftUI

/// Uygulama eskiyse ana ekranda tek satırlık, kapatılabilir güncelleme notu (RC-FR-031).
///
/// Kart ya da rozet yoktur; ana ekranın yazı ve renk kuralları kullanılır. Uygulama hiçbir koşulda kilitlenmez:
/// not yalnızca bilgi verir ve kapatılınca aynı sürüm eşiği için bir daha görünmez.
struct UpdateNoteRow: View {
    let notice: UpdateNotice
    let atmosphere: Atmosphere
    let onDismiss: () -> Void

    @Environment(\.openURL) private var openURL

    private var message: Text {
        if let title = notice.title, let body = notice.body {
            return Text(verbatim: title).fontWeight(.medium) + Text(verbatim: " \(body)")
        }
        return Text(PanelText.string("Vakit'in yeni bir sürümü var."))
    }

    var body: some View {
        HomeNoticeLine(atmosphere: atmosphere, dismissLabel: PanelText.string("Güncelleme notunu kapat"), onDismiss: onDismiss) {
            if let url = notice.url {
                Button {
                    openURL(url)
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        message
                        Image(systemName: "arrow.up.right")
                            .font(.caption2.weight(.semibold))
                            .accessibilityHidden(true)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityHint(PanelText.string("App Store'da açar"))
            } else {
                message
            }
        }
        .accessibilityIdentifier("home.updateNote")
    }
}

/// Ana ekrandaki tek satırlık bilgi satırı: metin (en fazla 2 satır) ve sağda kapatma düğmesi.
struct HomeNoticeLine<Content: View>: View {
    let atmosphere: Atmosphere
    let dismissLabel: String
    let onDismiss: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                content
                    .font(.subheadline)
                    .foregroundStyle(atmosphere.ink)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(atmosphere.inkSecondary)
                        .frame(width: 44, height: 44, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(dismissLabel))
            }
            .frame(minHeight: 44)

            Rectangle()
                .fill(atmosphere.separator)
                .frame(height: 0.5)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .contain)
    }
}
