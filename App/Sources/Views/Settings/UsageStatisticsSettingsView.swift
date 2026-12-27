import VakitKit
import SwiftUI

/// "Anonim kullanım istatistiği" (RC-FR-054) ve "Uygulama iyileştirme verileri" (spec 018, FR-002) anahtarları.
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

            Section {
                Toggle(
                    PanelText.string("Uygulama iyileştirme verileri"),
                    isOn: Binding(
                        get: { model.sessionReplayEnabled },
                        set: { model.setSessionReplayEnabled($0) }
                    )
                )
                .accessibilityIdentifier("settings.sessionReplay")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(PanelText.string("Sorunları bulmamıza ve uygulamayı geliştirmemize yardım eder. Hangi verilerin toplandığını gizlilik politikasında okuyabilirsiniz."))
                    Link(PanelText.string("Gizlilik politikası"), destination: AboutView.privacyURL)
                        .font(.footnote)
                        .underline()
                        .accessibilityIdentifier("settings.sessionReplay.privacy")
                }
            }
        }
        .navigationTitle(PanelText.string("Kullanım istatistiği"))
        .navigationBarTitleDisplayMode(.inline)
        .replayScreen("/settings/usage-statistics")
    }
}

