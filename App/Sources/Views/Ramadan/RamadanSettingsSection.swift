import HuzurKit
import SwiftUI

/// Ayarlar kök ekranındaki "Ramazan · Açık" ve "İmsakiye" satırları. (RM-FR-005, RM-FR-010, Kararlar 3)
struct RamadanSettingsSection: View {
    let model: AppModel

    private var modeSummary: String {
        let mode = model.ramadanMode
        let year = mode.relevantHijriYear(at: AppClock.now, timeZone: model.activeTimeZone)
        return model.settings.isRamadanModeEnabled(hijriYear: year) ? PanelText.string("Açık") : PanelText.string("Kapalı")
    }

    var body: some View {
        Section {
            NavigationLink {
                RamadanSettingsView(model: model)
            } label: {
                LabeledContent {
                    Text(modeSummary)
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

            if let period = model.imsakiyePeriod {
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
}
