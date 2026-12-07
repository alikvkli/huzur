import HuzurKit
import SwiftUI

struct SettingsView: View {
    let model: AppModel

    @Environment(\.dismiss) private var dismiss
    @State private var showingCityPicker = false

    var body: some View {
        Form {
            locationSection
            calculationSection
            prayerNotificationsSection
            adjustmentsSection
            dailyContentSection
            liveActivitySection
            diagnosticsSection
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
    }

    private var locationSection: some View {
        Section {
            HStack {
                Text("Seçili Konum")
                Spacer()
                Text(model.settings.location?.name ?? "Seçilmedi")
                    .foregroundStyle(.secondary)
            }

            Button {
                model.locationService.requestCurrentLocation(forceEmit: true)
            } label: {
                HStack {
                    Label("Mevcut Konumumu Kullan", systemImage: "location.fill")
                    Spacer()
                    if model.locationService.isRequestingLocation {
                        ProgressView()
                    }
                }
            }
            .disabled(model.locationService.isRequestingLocation)

            Button {
                showingCityPicker = true
            } label: {
                Label("Şehir Seç", systemImage: "building.2.fill")
            }
        } header: {
            Text("Konum")
        } footer: {
            Text("Konumunuz yalnızca cihazınızda saklanır; 5 km'den fazla yer değiştirdiğinizde vakitler otomatik güncellenir.")
        }
    }

    private var calculationSection: some View {
        Section("Vakit Hesaplama") {
            Picker(
                "Hesaplama Yöntemi",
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
                "İkindi Vakti (Mezhep)",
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
                        Label(prayer.displayName, systemImage: prayer.symbolName)
                        Spacer()
                        Text(summaryText(for: pref))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("Vakit Bildirimleri")
        } footer: {
            Text("Her vakit için bildirimi, ön hatırlatma süresini ve bildirim sesini ayrı ayrı belirleyebilirsiniz.")
        }
    }

    private var adjustmentsSection: some View {
        Section {
            NavigationLink {
                PrayerAdjustmentsView(model: model)
            } label: {
                HStack {
                    Label("Dakika Düzeltmeleri (±30 dk)", systemImage: "slider.horizontal.3")
                    Spacer()
                    let activeCount = model.settings.adjustments.values.filter { $0 != 0 }.count
                    Text(activeCount == 0 ? "Varsayılan" : "\(activeCount) vakit")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Manuel Temkin / Düzeltme")
        }
    }

    private var dailyContentSection: some View {
        Section {
            Toggle(
                "Günün Ayeti Bildirimi",
                isOn: Binding(
                    get: { model.settings.verseEnabled },
                    set: { enabled in
                        model.updateSettings { $0.verseEnabled = enabled }
                    }
                )
            )

            if model.settings.verseEnabled {
                DatePicker(
                    "Ayet Bildirim Saati",
                    selection: timeOfDayBinding(
                        get: { model.settings.verseTime },
                        set: { tod in model.updateSettings { $0.verseTime = tod } }
                    ),
                    displayedComponents: .hourAndMinute
                )
            }

            Toggle(
                "Günün Hadisi Bildirimi",
                isOn: Binding(
                    get: { model.settings.hadithEnabled },
                    set: { enabled in
                        model.updateSettings { $0.hadithEnabled = enabled }
                    }
                )
            )

            if model.settings.hadithEnabled {
                DatePicker(
                    "Hadis Bildirim Saati",
                    selection: timeOfDayBinding(
                        get: { model.settings.hadithTime },
                        set: { tod in model.updateSettings { $0.hadithTime = tod } }
                    ),
                    displayedComponents: .hourAndMinute
                )
            }
        } header: {
            Text("Günlük Ayet ve Hadis")
        } footer: {
            Text("Seçtiğiniz saatlerde her gün tekrarsız ve künyesi doğrulanmış bir ayet ile hadis bildirim panelinize düşer.")
        }
    }

    private var liveActivitySection: some View {
        Section {
            Toggle(
                "Canlı Etkinlik (Live Activity)",
                isOn: Binding(
                    get: { model.settings.liveActivityEnabled },
                    set: { enabled in
                        model.updateSettings { $0.liveActivityEnabled = enabled }
                    }
                )
            )
        } header: {
            Text("Kilit Ekranı & Dynamic Island")
        } footer: {
            Text("Açıldığında sonraki vakte canlı geri sayım ve günün ayeti kilit ekranında ve Dynamic Island'da gösterilir.")
        }
    }

    private var diagnosticsSection: some View {
        Section("Sistem ve Güvenilirlik") {
            NavigationLink {
                NotificationHealthView(model: model)
            } label: {
                HStack {
                    Label("Bildirim Sağlığı", systemImage: "heart.text.square.fill")
                    Spacer()
                    Text("\(model.healthSnapshot.pendingCount)/\(NotificationPlanner.systemLimit)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func summaryText(for pref: PrayerPreference) -> String {
        guard pref.enabled else { return "Kapalı" }
        var parts = [pref.sound.displayName]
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
                    "\(prayer.displayName) Bildirimi",
                    isOn: Binding(
                        get: { preference.enabled },
                        set: { enabled in
                            updatePreference { $0.enabled = enabled }
                        }
                    )
                )

                Picker(
                    "Ön Hatırlatma",
                    selection: Binding(
                        get: { preference.reminderMinutes },
                        set: { minutes in
                            updatePreference { $0.reminderMinutes = minutes }
                        }
                    )
                ) {
                    ForEach(PrayerPreference.reminderOptions, id: \.self) { option in
                        Text(option == 0 ? "Kapalı" : "\(option) dakika önce")
                            .tag(option)
                    }
                }
                .disabled(!preference.enabled)

                Picker(
                    "Bildirim Sesi",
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
                Text("Vakit bildirimleri Odak modunda da kaçırılmaması için Zaman Duyarlı (Time Sensitive) olarak gönderilir.")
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
                                .foregroundStyle(value == 0 ? Color.secondary : Color.accentColor)
                        }
                    }
                    .accessibilityLabel("\(prayer.displayName) dakika düzeltmesi")
                    .accessibilityValue(formattedOffset(value))
                }
            } footer: {
                Text("Seçili hesaplama yönteminin üzerine her vakit için -30 ile +30 dakika arasında ince ayar ekleyebilirsiniz.")
            }

            if model.settings.adjustments.values.contains(where: { $0 != 0 }) {
                Section {
                    Button("Tüm Düzeltmeleri Sıfırla", role: .destructive) {
                        model.updateSettings { $0.adjustments = [:] }
                    }
                }
            }
        }
        .navigationTitle("Dakika Düzeltmeleri")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func formattedOffset(_ minutes: Int) -> String {
        if minutes > 0 { return "+\(minutes) dk" }
        if minutes < 0 { return "\(minutes) dk" }
        return "0 dk"
    }
}
