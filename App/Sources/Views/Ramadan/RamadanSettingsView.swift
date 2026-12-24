import VakitKit
import SwiftUI

/// Ramazan ayarları: yalnızca sahur hatırlatması. Mod ve tarihler panelden gelir. (RM-FR-030, RM-FR-032)
struct RamadanSettingsView: View {
    let model: AppModel

    var body: some View {
        Form {
            Section {
                ForEach((model.remote.calc?.sahurReminderOptions ?? UserSettings.sahurReminderOptions), id: \.self) { minutes in
                    SettingsSelectionRow(
                        title: minutes == 0 ? PanelText.string("Kapalı") : PanelText.string("İmsak'tan \(minutes) dk önce", arguments: [.integer(minutes)]),
                        isSelected: model.settings.sahurReminderMinutes == minutes
                    ) {
                        model.updateSettings {
                            $0.sahurReminderMinutes = minutes
                            $0.sahurPromptShown = true
                        }
                    }
                }
            } header: {
                Text(PanelText.string("Sahur hatırlatması"))
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    // RM-FR-030: iftar bildirimi Akşam bildiriminin Ramazan metnidir.
                    if !model.settings.preference(for: .aksam).enabled {
                        Text(PanelText.string("Akşam bildirimi kapalı olduğu için iftar bildirimi gönderilmez."))
                            .accessibilityIdentifier("ramadanSettings.aksamOffNote")
                    } else {
                        Text(PanelText.string("İftar bildirimi, Akşam vakti bildiriminin Ramazan'daki metnidir."))
                    }
                }
            }
        }
        .navigationTitle(PanelText.string("Ramazan"))
        .navigationBarTitleDisplayMode(.inline)
        .replayScreen("/settings/ramadan")
    }
}
