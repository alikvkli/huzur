import HuzurKit
import SwiftUI

struct DhikrSettingsView: View {
    let model: AppModel

    var body: some View {
        Form {
            Toggle("Dokunsal geri bildirim", isOn: Binding(
                get: { model.dhikr.hapticsEnabled },
                set: { enabled in model.updateDhikr { $0.hapticsEnabled = enabled } }
            ))

            Button("Varsayılanları geri yükle") {
                guard let catalog = try? DhikrCatalog.bundled() else { return }
                model.updateDhikr { catalog.restoreDefaults(in: &$0) }
            }
        }
        .navigationTitle("Zikirmatik")
        .navigationBarTitleDisplayMode(.inline)
    }
}
