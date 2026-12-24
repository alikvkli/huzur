import VakitKit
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
                            Text(summaryText(for: prayer))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text(PanelText.string("Vakitler"))
            } footer: {
                Text(PanelText.string("Her vakit için bildirimi, hatırlatmayı ve sesi ayrı ayarlayabilirsiniz."))
            }

            if model.remote.flags.kerahat {
                Section {
                    Toggle(
                        PanelText.string("Kerahat vakti bildirimi"),
                        isOn: Binding(
                            get: { model.settings.kerahatNotificationsEnabled },
                            set: { enabled in model.updateSettings { $0.kerahatNotificationsEnabled = enabled } }
                        )
                    )
                    .accessibilityIdentifier("notificationSettings.kerahatToggle")
                } footer: {
                    Text(PanelText.string("Kerahat vakitlerinin başlangıcında sessiz bir bildirim gönderir."))
                }
            }

            if model.remote.flags.religiousDays {
                Section {
                    Toggle(
                        PanelText.string("Dini günler"),
                        isOn: Binding(
                            get: { model.settings.religiousDaysNotificationsEnabled },
                            set: { enabled in model.updateSettings { $0.religiousDaysNotificationsEnabled = enabled } }
                        )
                    )
                    .accessibilityIdentifier("notificationSettings.religiousDaysToggle")
                } footer: {
                    Text(PanelText.string("Kandil, bayram ve özel günlerde sabah 09.00"))
                }
            }

            Section {
                NavigationLink("Sorun giderme") {
                    NotificationHealthView(model: model)
                }
            }
        }
        .navigationTitle(PanelText.string("Bildirimler"))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await model.refreshHealthOnly()
        }
        .replayScreen("/settings/notifications")
    }

    private func shortSoundName(_ sound: NotificationSound) -> String {
        switch sound {
        case .adhan: PanelText.string("Ezan")
        case .system: PanelText.string("Sistem sesi")
        case .silent: PanelText.string("Sessiz")
        }
    }

    private func summaryText(for prayer: Prayer) -> String {
        let pref = model.settings.preference(for: prayer)
        guard pref.enabled else { return PanelText.string("Kapalı") }
        var parts = [isAlarm(prayer) ? PanelText.string("Alarm") : shortSoundName(pref.sound)]
        if pref.reminderMinutes > 0 {
            parts.append(PanelText.string("\(pref.reminderMinutes) dk önce", arguments: [.integer(pref.reminderMinutes)]))
        }
        return parts.joined(separator: " · ")
    }

    private func isAlarm(_ prayer: Prayer) -> Bool {
        if #available(iOS 26.0, *) { return model.alarmPrayers.contains(prayer) }
        return false
    }
}

private struct PrayerPreferenceDetailView: View {
    let model: AppModel
    let prayer: Prayer

    @Environment(\.scenePhase) private var scenePhase
    @State private var soundPreview = NotificationSoundPreview()

    private var preference: PrayerPreference {
        model.settings.preference(for: prayer)
    }

    var body: some View {
        Form {
            Section {
                Toggle(
                    PanelText.string("Bildirim"),
                    isOn: Binding(
                        get: { preference.enabled },
                        set: { enabled in
                            updatePreference { $0.enabled = enabled }
                        }
                    )
                )

                Picker(
                    PanelText.string("Hatırlatma"),
                    selection: Binding(
                        get: { preference.reminderMinutes },
                        set: { minutes in
                            updatePreference { $0.reminderMinutes = minutes }
                        }
                    )
                ) {
                    ForEach((model.remote.calc?.reminderOptions ?? PrayerPreference.reminderOptions), id: \.self) { option in
                        reminderOptionText(option)
                            .tag(option)
                    }
                }
                .pickerStyle(.navigationLink)
                .disabled(!preference.enabled)
            } footer: {
                Text(PanelText.string("Vakit bildirimleri Odak modundayken de gelir (Zamana Duyarlı)."))
            }

            if #available(iOS 26.0, *) {
                PrayerAlarmSection(model: model, prayer: prayer, notificationsEnabled: preference.enabled)
            }

            Section {
                ForEach(NotificationSound.allCases, id: \.self) { sound in
                    Button {
                        updatePreference { $0.sound = sound }
                        soundPreview.play(sound)
                    } label: {
                        HStack {
                            Text(sound.displayName)
                            Spacer()
                            if soundPreview.playing == sound {
                                Image(systemName: "speaker.wave.2")
                                    .foregroundStyle(.secondary)
                                    .accessibilityHidden(true)
                            }
                            if preference.sound == sound {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.tint)
                                    .accessibilityHidden(true)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(preference.sound == sound ? .isSelected : [])
                }
                .disabled(!preference.enabled)
            } header: {
                Text(PanelText.string("Ses"))
            }
        }
        .navigationTitle(prayer.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { soundPreview.stop() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { soundPreview.stop() }
        }
        .onChange(of: preference.enabled) { _, enabled in
            if !enabled { soundPreview.stop() }
        }
        .replayScreen("/settings/notifications/prayer")
    }

    private func reminderOptionText(_ option: Int) -> Text {
        option == 0 ? Text(PanelText.string("Yok")) : Text(PanelText.string("\(option) dakika önce", arguments: [.integer(option)]))
    }

    private func updatePreference(_ mutate: (inout PrayerPreference) -> Void) {
        model.updateSettings { settings in
            var pref = settings.preference(for: prayer)
            mutate(&pref)
            settings.prayerPreferences[prayer] = pref
        }
    }
}

/// "Alarm olarak çal" satırı (iOS 26+). (AK-FR-001, AK-FR-003)
@available(iOS 26.0, *)
private struct PrayerAlarmSection: View {
    let model: AppModel
    let prayer: Prayer
    let notificationsEnabled: Bool

    @State private var permissionDenied = false

    var body: some View {
        Section {
            Toggle(
                isOn: Binding(
                    get: { model.alarmPrayers.contains(prayer) },
                    set: { enabled in
                        Task {
                            let applied = await model.setAlarm(enabled, for: prayer)
                            permissionDenied = !applied
                        }
                    }
                )
            ) {
                Text(PanelText.string("Alarm olarak çal"))
                Text(PanelText.string("Telefon sessizdeyken de saat alarmı gibi çalar; bu vakit için ayrıca bildirim gelmez."))
            }
            .disabled(!notificationsEnabled)
        } footer: {
            if permissionDenied {
                Text(PanelText.string("Alarm izni verilmedi. Ayarlar'da Vakit için Alarmlar'ı açıp yeniden deneyin."))
            }
        }
    }
}
