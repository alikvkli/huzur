import VakitKit
import SwiftUI

/// "Ekran kaydı" anahtarı ve neyin kaydedildiğinin açıklaması (spec 018, FR-002).
struct SessionReplaySettingsView: View {
    let model: AppModel

    var body: some View {
        Form {
            Section {
                Toggle(
                    PanelText.string("Ekran kaydı"),
                    isOn: Binding(
                        get: { model.sessionReplayEnabled },
                        set: { model.setSessionReplayEnabled($0) }
                    )
                )
                .accessibilityIdentifier("settings.sessionReplay")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(PanelText.string("Açıkken uygulamadaki ekran görüntüleri ve dokunuşlarınız, sorunları bulmamız için sunucumuza gönderilir. Şehriniz, namaz, kaza ve zikir kayıtlarınız görüntüde kapatılır. Vakit saatleri ve kıble kadranı görünür; bunlardan bölgeniz yaklaşık olarak anlaşılabilir."))
                    Text(PanelText.string("Oruç takibi ekranı açıkken kayıt durur."))
                    Text(PanelText.string("Hatim ekranı açıkken kayıt durur."))
                }
            }
        }
        .navigationTitle(PanelText.string("Ekran kaydı"))
        .navigationBarTitleDisplayMode(.inline)
        .replayScreen("/settings/session-replay")
    }
}
