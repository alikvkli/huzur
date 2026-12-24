import VakitKit
import SwiftUI

/// "Anonim kullanım istatistiği" anahtarı ve kısa açıklama (RC-FR-054).
struct UsageStatisticsSettingsView: View {
    let model: AppModel

    var body: some View {
        Form {
            Section {
                Toggle(
                    PanelText.string("Anonim kullanım istatistiği"),
                    isOn: Binding(
                        get: { model.metricsEnabled },
                        set: { model.setMetricsEnabled($0) }
                    )
                )
                .accessibilityIdentifier("settings.usageStatistics")
            } footer: {
                Text(PanelText.string("Hangi özelliklerin kullanıldığını anlamamıza yardım eder; konumunuz, şehriniz ya da sizi tanıtan hiçbir bilgi gönderilmez."))
            }
        }
        .navigationTitle(PanelText.string("Kullanım istatistiği"))
        .navigationBarTitleDisplayMode(.inline)
        .replayScreen("/settings/usage-statistics")
    }
}

