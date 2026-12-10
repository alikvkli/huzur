import VakitKit
import SwiftUI

/// Kısa duyuru (ör. "Kadir gecesi bu akşam"): ana ekranda tek satır, en fazla 2 satıra sarılır, kapatılabilir (RC-FR-035).
///
/// Metin düz metindir; bağlantı ya da biçim yoktur. Kapatılan duyuru bir daha gösterilmez.
struct AnnouncementRow: View {
    let announcement: Announcement
    let atmosphere: Atmosphere
    let onDismiss: () -> Void

    var body: some View {
        HomeNoticeLine(atmosphere: atmosphere, dismissLabel: PanelText.string("Duyuruyu kapat"), onDismiss: onDismiss) {
            Text(verbatim: announcement.text)
        }
        .accessibilityIdentifier("home.announcement")
    }
}
