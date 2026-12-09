import HuzurKit
import SwiftUI

/// Ayarlar kök ekranı: yalnızca gezinme satırları ve mevcut değerin özeti. (UX-FR-022)
struct SettingsView: View {
    let model: AppModel

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section {
                NavigationLink {
                    LocationSettingsView(model: model)
                } label: {
                    SettingsRootRow(title: "Konum", systemImage: "location", value: locationSummary)
                }

                NavigationLink {
                    NotificationSettingsView(model: model)
                } label: {
                    SettingsRootRow(title: "Bildirimler", systemImage: "bell", value: notificationsSummary)
                }

                NavigationLink {
                    DailyContentSettingsView(model: model)
                } label: {
                    SettingsRootRow(title: "Günün ayeti ve hadisi", systemImage: "book", value: dailyContentSummary)
                }

                NavigationLink {
                    PrayerTrackingSettingsView(model: model)
                } label: {
                    SettingsRootRow(
                        title: "Namaz takibi",
                        systemImage: "checkmark.circle",
                        value: model.tracking.enabled ? String(localized: "Açık") : String(localized: "Kapalı")
                    )
                }
                .accessibilityIdentifier("settings.prayerTracking")

                // RC-FR-030: Canlı Etkinlik uzaktan kapatılabilir; bayrak yalnızca satırı gizler.
                if model.remote.flags.liveActivity {
                    NavigationLink {
                        LockScreenSettingsView(model: model)
                    } label: {
                        SettingsRootRow(
                            title: "Kilit ekranı",
                            systemImage: "lock",
                            value: model.settings.liveActivityEnabled ? String(localized: "Açık") : String(localized: "Kapalı")
                        )
                    }
                }

                if model.remote.flags.dhikr {
                    NavigationLink {
                        DhikrSettingsView(model: model)
                    } label: {
                        SettingsRootRow(title: "Zikirmatik", systemImage: "circle.dotted", value: "")
                    }
                }
            }

            // RM-FR-005, RM-FR-010: Ramazan ayarları; İmsakiye satırı Ramazan'a 30 gün kala ve Ramazan sürerken görünür.
            if model.isRamadanFeatureAvailable {
                RamadanSettingsSection(model: model)
            }

            Section {
                NavigationLink {
                    CalculationSettingsView(model: model)
                } label: {
                    SettingsRootRow(
                        title: "Vakit hesaplama",
                        systemImage: "clock",
                        value: model.settings.method.shortName
                    )
                }
            } footer: {
                Text("Çoğu kullanıcının bunları değiştirmesi gerekmez.")
            }

            UsageStatisticsSection(model: model)

            Section {
            } footer: {
                Text("Huzur \(appVersion) · Verileriniz bu cihazda kalır.")
                    .frame(maxWidth: .infinity, alignment: .center)
                    .multilineTextAlignment(.center)
            }
        }
        .navigationTitle("Ayarlar")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Tamam") {
                    dismiss()
                }
            }
        }
        .task {
            await model.refreshHealthOnly()
        }
    }

    private var locationSummary: String {
        model.settings.location?.name ?? String(localized: "Seçilmedi")
    }

    private var notificationsSummary: String {
        if model.healthSnapshot.authorizationStatus == .denied {
            return String(localized: "İzin kapalı")
        }
        let count = Prayer.allCases.filter { model.settings.preference(for: $0).enabled }.count
        return count == 0 ? String(localized: "Kapalı") : String(localized: "\(count) vakit açık")
    }

    private var dailyContentSummary: String {
        var times: [String] = []
        if model.settings.verseEnabled { times.append(model.settings.verseTime.settingsText) }
        if model.settings.hadithEnabled { times.append(model.settings.hadithTime.settingsText) }
        return times.isEmpty ? String(localized: "Kapalı") : times.joined(separator: " · ")
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }
}

/// "Anonim kullanım istatistiği" anahtarı, tek cümlelik açıklama ve gönderilen toplamların tam listesi (RC-FR-054, 071).
private struct UsageStatisticsSection: View {
    let model: AppModel

    var body: some View {
        Section {
            Toggle(
                "Anonim kullanım istatistiği",
                isOn: Binding(
                    get: { model.metricsEnabled },
                    set: { model.setMetricsEnabled($0) }
                )
            )
            .accessibilityIdentifier("settings.usageStatistics")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text("Hangi özelliklerin kullanıldığını anlamamıza yardım eder; konumunuz, şehriniz ya da sizi tanıtan hiçbir bilgi gönderilmez.")
                Text("Açıksa günde bir kez yalnızca şu toplamlar gönderilir:")
                    .padding(.top, 4)
                ForEach(MetricsCounter.allCases, id: \.self) { counter in
                    Text(verbatim: "• \(counter.plainDescription)")
                }
            }
        }
    }
}

extension MetricsCounter {
    /// Ayarlar'daki sade açıklama; izin listesindeki her sayaç için bir satır (RC-FR-071).
    var plainDescription: String {
        switch self {
        case .appOpen: String(localized: "Uygulamanın kaç kez açıldığı")
        case .notifPermissionOn: String(localized: "Bildirim izninin açık olup olmadığı")
        case .ramadanModeOn: String(localized: "Ramazan modunun açık olup olmadığı")
        case .widgetInstalled: String(localized: "Ana ekranda Huzur widget'ı olup olmadığı")
        case .qiblaOpen: String(localized: "Kıble ekranının kaç kez açıldığı")
        }
    }
}

/// Kök ekran satırı: tek renkli küçük simge, başlık ve sağda ikincil özet.
private struct SettingsRootRow: View {
    let title: LocalizedStringKey
    let systemImage: String
    let value: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    titleLabel
                    valueLabel
                }
                .fixedSize(horizontal: false, vertical: true)
            } else {
                LabeledContent {
                    valueLabel
                } label: {
                    titleLabel
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var titleLabel: some View {
        Label {
            Text(title)
                .foregroundStyle(.primary)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(.secondary)
                .frame(width: 28)
                .accessibilityHidden(true)
        }
    }

    private var valueLabel: some View {
        Text(value)
            .foregroundStyle(.secondary)
    }
}

extension TimeOfDay {
    /// "08:00" biçimi (baştaki sıfır korunur).
    var settingsText: String {
        String(format: "%02d:%02d", hour, minute)
    }
}

extension CalculationMethod {
    /// Dar alanlar için kısa ad. (UX-FR-022)
    var shortName: String {
        switch self {
        case .diyanet: String(localized: "Diyanet")
        case .muslimWorldLeague: String(localized: "MWL")
        case .isna: String(localized: "ISNA")
        case .ummAlQura: String(localized: "Ümmü'l-Kurâ")
        case .egypt: String(localized: "Mısır")
        }
    }
}
