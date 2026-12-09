import HuzurKit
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
                Text(PanelText.string("Sıradaki vakit kilit ekranında ve Dynamic Island'da görünür. Pil kullanımı çok düşüktür."))
            }

            Section {
                Text(PanelText.string("Widget eklemek için ana ekranda boş bir yere basılı tutun, sol üstteki Düzenle'ye ve ardından Widget ekle'ye dokunun, Huzur'u seçin."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .navigationTitle(PanelText.string("Kilit ekranı"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
