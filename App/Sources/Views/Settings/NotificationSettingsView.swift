import HuzurKit
import SwiftUI

/// Bildirim ayarları: durum cümlesi, vakit listesi ve sorun giderme. (UX-FR-022, UX-FR-023)
struct NotificationSettingsView: View {
    let model: AppModel

    var body: some View {
        Form {
            NotificationStatusSection(model: model)

            Section {
                ForEach(Prayer.allCases) { prayer in
                    NavigationLink {
                        PrayerPreferenceDetailView(model: model, prayer: prayer)
                    } label: {
                        LabeledContent(prayer.displayName) {
                            Text(summaryText(for: model.settings.preference(for: prayer)))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("Vakitler")
            } footer: {
                Text("Her vakit için bildirimi, hatırlatmayı ve sesi ayrı ayarlayabilirsiniz.")
            }

            Section {
                NavigationLink("Sorun giderme") {
                    NotificationHealthView(model: model)
                }
            }
        }
        .navigationTitle("Bildirimler")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await model.refreshHealthOnly()
        }
    }

    private func shortSoundName(_ sound: NotificationSound) -> String {
        switch sound {
        case .adhan: String(localized: "Ezan")
        case .system: String(localized: "Sistem sesi")
        case .silent: String(localized: "Sessiz")
        }
    }

    private func summaryText(for pref: PrayerPreference) -> String {
        guard pref.enabled else { return String(localized: "Kapalı") }
        var parts = [shortSoundName(pref.sound)]
        if pref.reminderMinutes > 0 {
            parts.append(String(localized: "\(pref.reminderMinutes) dk önce"))
        }
        return parts.joined(separator: " · ")
    }
}

private struct PrayerPreferenceDetailView: View {
    let model: AppModel
    let prayer: Prayer

    private var preference: PrayerPreference {
        model.settings.preference(for: prayer)
    }

    var body: some View {
        Form {
            Section {
                Toggle(
                    "Bildirim",
                    isOn: Binding(
                        get: { preference.enabled },
                        set: { enabled in
                            updatePreference { $0.enabled = enabled }
                        }
                    )
                )

                Picker(
                    "Hatırlatma",
                    selection: Binding(
                        get: { preference.reminderMinutes },
                        set: { minutes in
                            updatePreference { $0.reminderMinutes = minutes }
                        }
                    )
                ) {
                    ForEach(PrayerPreference.reminderOptions, id: \.self) { option in
                        reminderOptionText(option)
                            .tag(option)
                    }
                }
                .pickerStyle(.navigationLink)
                .disabled(!preference.enabled)
            } footer: {
                Text("Vakit bildirimleri Odak modundayken de gelir (Zamana Duyarlı).")
            }

            Section {
                Picker(
                    "Ses",
                    selection: Binding(
                        get: { preference.sound },
                        set: { sound in
                            updatePreference { $0.sound = sound }
                        }
                    )
                ) {
                    ForEach(NotificationSound.allCases, id: \.self) { sound in
                        Text(sound.displayName).tag(sound)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                .disabled(!preference.enabled)
            } header: {
                Text("Ses")
            }
        }
        .navigationTitle(prayer.displayName)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func reminderOptionText(_ option: Int) -> Text {
        option == 0 ? Text("Yok") : Text("\(option) dakika önce")
    }

    private func updatePreference(_ mutate: (inout PrayerPreference) -> Void) {
        model.updateSettings { settings in
            var pref = settings.preference(for: prayer)
            mutate(&pref)
            settings.prayerPreferences[prayer] = pref
        }
    }
}
