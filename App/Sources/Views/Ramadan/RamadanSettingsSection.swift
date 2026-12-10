import VakitKit
import SwiftUI

/// Ayarlar kök ekranındaki "Ramazan · sahur özeti" ve "İmsakiye" satırları.
/// İkisi de yalnızca Ramazan'a 30 gün kala ve Ramazan sürerken görünür. (RM-FR-005, RM-FR-010, Kararlar 3)
struct RamadanSettingsSection: View {
    let model: AppModel

    private var sahurSummary: String {
        let minutes = model.settings.sahurReminderMinutes
        return minutes == 0 ? PanelText.string("Kapalı") : PanelText.string("İmsak'tan \(minutes) dk önce", arguments: [.integer(minutes)])
    }

    var body: some View {
        if let period = model.imsakiyePeriod {
            section(period: period)
        }
    }

    private func section(period: RamadanPeriod) -> some View {
        Section {
            NavigationLink {
                RamadanSettingsView(model: model)
            } label: {
                SettingsRow(title: PanelText.string("Ramazan"), systemImage: "moon.fill", color: .purple, value: sahurSummary)
            }
            .accessibilityIdentifier("settings.ramadan")

            NavigationLink {
                ImsakiyeView(model: model, period: period)
            } label: {
                SettingsRow(title: PanelText.string("İmsakiye"), systemImage: "tablecells.fill", color: .purple)
            }
            .accessibilityIdentifier("settings.imsakiye")
        }
    }
}
