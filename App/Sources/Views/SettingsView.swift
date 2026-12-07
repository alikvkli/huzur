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
                    LockScreenSettingsView(model: model)
                } label: {
                    SettingsRootRow(
                        title: "Kilit ekranı",
                        systemImage: "lock",
                        value: model.settings.liveActivityEnabled ? String(localized: "Açık") : String(localized: "Kapalı")
                    )
                }
            }

            // RM-FR-005, RM-FR-010: Ramazan ayarları; İmsakiye satırı Ramazan'a 30 gün kala ve Ramazan sürerken görünür.
            RamadanSettingsSection(model: model)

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

/// Kök ekran satırı: tek renkli küçük simge, başlık ve sağda ikincil özet.
private struct SettingsRootRow: View {
    let title: LocalizedStringKey
    let systemImage: String
    let value: String

    var body: some View {
        LabeledContent {
            Text(value)
                .foregroundStyle(.secondary)
        } label: {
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
        .accessibilityElement(children: .combine)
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
        case .diyanet: "Diyanet"
        case .muslimWorldLeague: "MWL"
        case .isna: "ISNA"
        case .ummAlQura: "Ümmü'l-Kurâ"
        case .egypt: "Mısır"
        }
    }
}
