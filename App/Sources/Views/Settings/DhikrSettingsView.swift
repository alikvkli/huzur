import HuzurKit
import SwiftUI

struct DhikrSettingsView: View {
    let model: AppModel

    var body: some View {
        Form {
            Toggle(PanelText.string("Dokunsal geri bildirim"), isOn: Binding(
                get: { model.dhikr.hapticsEnabled },
                set: { enabled in model.updateDhikr { $0.hapticsEnabled = enabled } }
            ))

            Button(PanelText.string("Varsayılanları geri yükle")) {
                guard let catalog = model.remote.dhikr?.catalog else { return }
                model.updateDhikr { catalog.restoreDefaults(in: &$0) }
            }
        }
        .navigationTitle(PanelText.string("Zikirmatik"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
