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
                    Text(PanelText.string("Açıkken uygulamadaki ekran görüntüleri ve dokunuşlarınız, sorunları bulmamız için sunucumuza gönderilir. Namaz, kaza ve zikir ekranları görüntüde yer alır. Şehriniz ve yazdığınız metinler kapatılır. Vakit saatleri ve kıble kadranı görünür; bunlardan bölgeniz yaklaşık olarak anlaşılabilir."))
                    Text(PanelText.string("İbadet sekmesi ile oruç ve hatim ekranları açıkken kayıt durur."))
                    Text(PanelText.string("Geri bildirimleriniz ve anket yanıtlarınız yalnızca siz gönderirseniz iletilir ve ekran kaydıyla birlikte incelenir."))
                }
            }
        }
        .navigationTitle(PanelText.string("Ekran kaydı"))
        .navigationBarTitleDisplayMode(.inline)
        .replayScreen("/settings/session-replay")
    }
}
