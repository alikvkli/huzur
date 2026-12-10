import HuzurKit
import SwiftUI

/// "Anonim kullanım istatistiği" anahtarı, kısa açıklama ve gönderilen toplamların tam listesi (RC-FR-054, 071).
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
                ForEach(MetricsCounter.allCases, id: \.self) { counter in
                    Text(verbatim: counter.plainDescription)
                }
            } header: {
                Text(PanelText.string("Açıksa günde bir kez yalnızca şu toplamlar gönderilir:"))
            }
        }
        .navigationTitle(PanelText.string("Kullanım istatistiği"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension MetricsCounter {
    /// Ayarlar'daki sade açıklama; izin listesindeki her sayaç için bir satır (RC-FR-071).
    var plainDescription: String {
        switch self {
        case .appOpen: PanelText.string("Uygulamanın kaç kez açıldığı")
        case .notifPermissionOn: PanelText.string("Bildirim izninin açık olup olmadığı")
        case .ramadanModeOn: PanelText.string("Ramazan modunun açık olup olmadığı")
        case .widgetInstalled: PanelText.string("Ana ekranda Huzur widget'ı olup olmadığı")
        case .qiblaOpen: PanelText.string("Kıble ekranının kaç kez açıldığı")
        }
    }
}
