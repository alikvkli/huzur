import HuzurKit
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
                LabeledContent {
                    Text(sahurSummary)
                        .foregroundStyle(.secondary)
                } label: {
                    Label {
                        Text(PanelText.string("Ramazan"))
                            .foregroundStyle(.primary)
                    } icon: {
                        Image(systemName: "moon")
                            .foregroundStyle(.secondary)
                            .frame(width: 28)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            .accessibilityIdentifier("settings.ramadan")

            NavigationLink {
                    ImsakiyeView(model: model, period: period)
                } label: {
                    Label {
                        Text(PanelText.string("İmsakiye"))
                            .foregroundStyle(.primary)
                    } icon: {
                        Image(systemName: "tablecells")
                            .foregroundStyle(.secondary)
                            .frame(width: 28)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityIdentifier("settings.imsakiye")
        }
    }
}
