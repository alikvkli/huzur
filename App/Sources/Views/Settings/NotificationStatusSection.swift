import VakitKit
import SwiftUI
import UIKit

/// Bildirimler ekranının üstündeki tek cümlelik durum ve eylem. (UX-FR-023)
struct NotificationStatusSection: View {
    let model: AppModel

    @Environment(\.openURL) private var openURL

    var body: some View {
        Section {
            Text(NotificationHealthView.summarySentence(model: model))
                .fixedSize(horizontal: false, vertical: true)

            if model.healthSnapshot.authorizationStatus == .denied {
                Button(PanelText.string("Ayarlar'da aç")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
            } else if model.healthSnapshot.authorizationStatus == .notDetermined {
                Button(PanelText.string("İzin ver")) {
                    Task { _ = await model.requestNotificationPermission() }
                }
            }
        }
    }
}
