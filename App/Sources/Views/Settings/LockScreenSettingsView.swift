import VakitKit
import SwiftUI

struct LockScreenSettingsView: View {
    let model: AppModel

    var body: some View {
        Form {
            Section {
                Toggle(
                    "Canlı Etkinlik",
                    isOn: Binding(
                        get: { model.settings.liveActivityEnabled },
                        set: { enabled in
                            model.updateSettings { $0.liveActivityEnabled = enabled }
                        }
                    )
                )
            } footer: {
                Text(PanelText.string("Sıradaki vakte kalan süre kilit ekranında ve Dynamic Island’da görünür."))
            }

            Section {
                Text(PanelText.string("Widget eklemek için ana ekranda boş bir yere basılı tutun, sol üstteki Düzenle'ye ve ardından Widget ekle'ye dokunun, Vakit'i seçin."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .navigationTitle(PanelText.string("Vakit geri sayımı"))
        .navigationBarTitleDisplayMode(.inline)
        .replayScreen("/settings/lock-screen")
    }
}
