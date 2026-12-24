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
                Text(PanelText.string("Açıkken uygulamadaki ekran görüntüleri ve dokunuşlarınız, sorunları bulmamız için sunucumuza gönderilir. Şehriniz, namaz, kaza ve zikir kayıtlarınız görüntüde kapatılır. Vakit saatleri ve kıble kadranı görünür; bunlardan bölgeniz yaklaşık olarak anlaşılabilir."))
            }
        }
        .navigationTitle(PanelText.string("Ekran kaydı"))
        .navigationBarTitleDisplayMode(.inline)
        .replayScreen("/settings/session-replay")
    }
}
