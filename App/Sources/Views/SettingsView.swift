import HuzurKit
import SwiftUI

struct SettingsView: View {
    let model: AppModel

    @Environment(\.dismiss) private var dismiss
    @State private var showingCityPicker = false

    var body: some View {
        Form {
            locationSection
            prayerNotificationsSection
            dailyContentSection
            lockScreenSection
            advancedSection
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
        .sheet(isPresented: $showingCityPicker) {
            CityPickerView(selectedLocationName: model.settings.location?.name) { city in
                model.selectCity(city)
            }
        }
        .task {
            await model.refreshHealthOnly()
        }
    }

    private var locationSection: some View {
        Section {
            HStack {
                Text("Şehir")
                Spacer()
                Text(model.settings.location?.name ?? "Seçilmedi")
                    .foregroundStyle(.secondary)
            }

            Button {
                model.locationService.requestCurrentLocation(forceEmit: true)
            } label: {
                HStack {
                    Text("Bulunduğum yeri kullan")
                    Spacer()
                    if model.locationService.isRequestingLocation {
                        ProgressView()
                    }
                }
            }
            .disabled(model.locationService.isRequestingLocation)

            Button("Şehir listesinden seçin") {
                showingCityPicker = true
            }
        } header: {
            Text("Konum")
        } footer: {
            Text("Konumunuz yalnızca bu cihazda kalır. 5 km'den fazla yer değiştirdiğinizde vakitler kendiliğinden güncellenir.")
        }
    }

    private var prayerNotificationsSection: some View {
        Section {
            ForEach(Prayer.allCases) { prayer in
                NavigationLink {
                    PrayerPreferenceDetailView(model: model, prayer: prayer)
                } label: {
                    let pref = model.settings.preference(for: prayer)
                    HStack {
                        Text(prayer.displayName)
                        Spacer()
                        Text(summaryText(for: pref))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            NavigationLink {
                NotificationHealthView(model: model)
            } label: {
                HStack {
                    Text("Bildirimler çalışıyor mu?")
                    Spacer()
                    Text(notificationHealthShortStatus)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Vakit bildirimleri")
        } footer: {
            Text("Her vakit için bildirimi, hatırlatmayı ve sesi ayrı ayarlayabilirsiniz.")
        }
    }

    private var dailyContentSection: some View {
        Section {
            Toggle(
                "Günün ayeti",
                isOn: Binding(
                    get: { model.settings.verseEnabled },
                    set: { enabled in
                        model.updateSettings { $0.verseEnabled = enabled }
                    }
                )
            )

            if model.settings.verseEnabled {
                DatePicker(
                    "Saat",
                    selection: timeOfDayBinding(
                        get: { model.settings.verseTime },
                        set: { tod in model.updateSettings { $0.verseTime = tod } }
                    ),
                    displayedComponents: .hourAndMinute
                )
                .accessibilityLabel("Günün ayeti bildirim saati")
            }

            Toggle(
                "Günün hadisi",
                isOn: Binding(
                    get: { model.settings.hadithEnabled },
                    set: { enabled in
                        model.updateSettings { $0.hadithEnabled = enabled }
                    }
                )
            )

            if model.settings.hadithEnabled {
                DatePicker(
                    "Saat",
                    selection: timeOfDayBinding(
                        get: { model.settings.hadithTime },
                        set: { tod in model.updateSettings { $0.hadithTime = tod } }
                    ),
                    displayedComponents: .hourAndMinute
                )
                .accessibilityLabel("Günün hadisi bildirim saati")
            }
        } header: {
            Text("Günün ayeti ve hadisi")
        } footer: {
            Text("Seçtiğiniz saatte her gün bir ayet ve bir hadis, meali ve künyesiyle gelir.")
        }
    }

    private var lockScreenSection: some View {
        Section {
            Toggle(
                "Canlı Etkinlik",
                isOn: Binding(
                    get: { model.settings.liveActivityEnabled },
                    set: { enabled in
                        model.updateSettings { $0.liveActivityEnabled = enabled }
                    }
                )
            )
        } header: {
            Text("Kilit ekranı")
        } footer: {
            Text("Sıradaki vakit kilit ekranında ve Dynamic Island'da görünür.")
        }
    }

    private var advancedSection: some View {
        Section {
            Picker(
                "Hesaplama yöntemi",
                selection: Binding(
                    get: { model.settings.method },
                    set: { newMethod in
                        model.updateSettings { $0.method = newMethod }
                    }
                )
            ) {
                ForEach(CalculationMethod.allCases) { method in
                    Text(method.displayName).tag(method)
                }
            }

            Picker(
                "İkindi hesabı",
                selection: Binding(
                    get: { model.settings.asrMethod },
                    set: { newAsr in
                        model.updateSettings { $0.asrMethod = newAsr }
                    }
                )
            ) {
                ForEach(AsrMethod.allCases, id: \.self) { asr in
                    Text(asr.displayName).tag(asr)
                }
            }

            NavigationLink {
                PrayerAdjustmentsView(model: model)
            } label: {
                HStack {
                    Text("Vakitlere dakika ekle/çıkar")
                    Spacer()
                    let activeCount = model.settings.adjustments.values.filter { $0 != 0 }.count
                    Text(activeCount == 0 ? "Yok" : "\(activeCount) vakit")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Gelişmiş")
        } footer: {
            Text(model.settings.asrMethod.caption)
        }
    }

    private var hasAnyEnabledNotification: Bool {
        let anyPrayer = Prayer.allCases.contains { model.settings.preference(for: $0).enabled }
        return anyPrayer || model.settings.verseEnabled || model.settings.hadithEnabled
    }

    private var notificationHealthShortStatus: String {
        guard model.healthSnapshot.isAuthorized, hasAnyEnabledNotification else {
            return "Kapalı"
        }
        if model.healthSnapshot.pendingCount > 0,
           let lastDate = model.healthSnapshot.lastFireDate,
           lastDate > .now {
            return "Planlı"
        }
        if model.settings.location == nil {
            return "Kapalı"
        }
        return "Sorun var"
    }

    private func shortSoundName(_ sound: NotificationSound) -> String {
        switch sound {
        case .adhan: "Ezan"
        case .system: "Sistem sesi"
        case .silent: "Sessiz"
        }
    }

    private func summaryText(for pref: PrayerPreference) -> String {
        guard pref.enabled else { return "Kapalı" }
        var parts = [shortSoundName(pref.sound)]
        if pref.reminderMinutes > 0 {
            parts.append("\(pref.reminderMinutes) dk önce")
        }
        return parts.joined(separator: " · ")
    }

    private func timeOfDayBinding(
        get: @escaping () -> TimeOfDay,
        set: @escaping (TimeOfDay) -> Void
    ) -> Binding<Date> {
        Binding<Date>(
            get: {
                let tod = get()
                var calendar = Calendar.current
                calendar.timeZone = model.activeTimeZone
                return calendar.date(bySettingHour: tod.hour, minute: tod.minute, second: 0, of: .now) ?? .now
            },
            set: { newDate in
                var calendar = Calendar.current
                calendar.timeZone = model.activeTimeZone
                let comps = calendar.dateComponents([.hour, .minute], from: newDate)
                set(TimeOfDay(hour: comps.hour ?? 8, minute: comps.minute ?? 0))
            }
        )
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
                        Text(option == 0 ? "Yok" : "\(option) dakika önce")
                            .tag(option)
                    }
                }
                .disabled(!preference.enabled)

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
                .disabled(!preference.enabled)
            } footer: {
                Text("Vakit bildirimleri Odak modundayken de gelir (Zamana Duyarlı).")
            }
        }
        .navigationTitle(prayer.displayName)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func updatePreference(_ mutate: (inout PrayerPreference) -> Void) {
        model.updateSettings { settings in
            var pref = settings.preference(for: prayer)
            mutate(&pref)
            settings.prayerPreferences[prayer] = pref
        }
    }
}

private struct PrayerAdjustmentsView: View {
    let model: AppModel

    var body: some View {
        Form {
            Section {
                ForEach(Prayer.allCases) { prayer in
                    let value = model.settings.adjustments[prayer] ?? 0
                    Stepper(
                        value: Binding(
                            get: { value },
                            set: { newValue in
                                let clamped = max(-30, min(30, newValue))
                                model.updateSettings { settings in
                                    if clamped == 0 {
                                        settings.adjustments.removeValue(forKey: prayer)
                                    } else {
                                        settings.adjustments[prayer] = clamped
                                    }
                                }
                            }
                        ),
                        in: -30...30
                    ) {
                        HStack {
                            Text(prayer.displayName)
                            Spacer()
                            Text(formattedOffset(value))
                                .font(.body.monospacedDigit())
                                .foregroundStyle(value == 0 ? Color.secondary : Color.primary)
                        }
                    }
                    .accessibilityLabel("\(prayer.displayName) dakika ayarı")
                    .accessibilityValue(accessibilityOffset(value))
                }
            } footer: {
                Text("Hesaplanan vakte en fazla 30 dakika ekleyebilir ya da çıkarabilirsiniz. Camiinizin takvimiyle küçük farkları gidermek için kullanın.")
            }

            if model.settings.adjustments.values.contains(where: { $0 != 0 }) {
                Section {
                    Button("Hepsini sıfırla", role: .destructive) {
                        model.updateSettings { $0.adjustments = [:] }
                    }
                }
            }
        }
        .navigationTitle("Dakika ayarı")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func formattedOffset(_ minutes: Int) -> String {
        if minutes > 0 { return "+\(minutes) dk" }
        if minutes < 0 { return "\u{2212}\(abs(minutes)) dk" }
        return "0"
    }

    private func accessibilityOffset(_ minutes: Int) -> String {
        if minutes > 0 { return "artı \(minutes) dakika" }
        if minutes < 0 { return "eksi \(abs(minutes)) dakika" }
        return "0 dakika"
    }
}
