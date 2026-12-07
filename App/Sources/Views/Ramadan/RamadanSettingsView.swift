import HuzurKit
import SwiftUI

/// Ramazan ayarları: mod, başlangıç kaydırması ve sahur hatırlatması. (RM-FR-003, RM-FR-005, RM-FR-030, RM-FR-032)
struct RamadanSettingsView: View {
    let model: AppModel

    private var mode: RamadanMode { model.settings.ramadanMode() }
    private var hijriYear: Int { mode.relevantHijriYear(at: AppClock.now, timeZone: model.activeTimeZone) }
    private var period: RamadanPeriod { mode.calendar.period(hijriYear: hijriYear) }
    private var offset: Int { model.settings.ramadanOffset[hijriYear] ?? 0 }

    var body: some View {
        Form {
            Section {
                Toggle(
                    "Ramazan modu",
                    isOn: Binding(
                        get: { model.settings.isRamadanModeEnabled(hijriYear: hijriYear) },
                        set: { enabled in
                            let year = hijriYear
                            model.updateSettings { $0.setRamadanMode(enabled: enabled, hijriYear: year) }
                        }
                    )
                )
                .accessibilityIdentifier("ramadanSettings.modeToggle")
            } footer: {
                Text("Ramazan'da ana ekran ve widget'lar iftar ve imsak saatini öne çıkarır. Kapatırsanız bu yılın Ramazan'ı boyunca normal görünüm kullanılır; sonraki Ramazan'da mod yeniden açılır.")
            }

            Section {
                ForEach([-1, 0, 1], id: \.self) { value in
                    SettingsSelectionRow(
                        title: offsetTitle(value),
                        subtitle: dateRange(for: value),
                        isSelected: offset == value
                    ) {
                        let year = hijriYear
                        model.updateSettings { settings in
                            if value == 0 {
                                settings.ramadanOffset[year] = nil
                            } else {
                                settings.ramadanOffset[year] = value
                            }
                        }
                    }
                }
            } header: {
                Text("Başlangıç")
            } footer: {
                if period.isEstimated {
                    Text("Tarihler tahminidir. Diyanet'in ilan ettiği tarih bir gün farklıysa başlangıcı kaydırabilirsiniz. Bu ayar yalnızca bu yılın Ramazan'ı için geçerlidir.")
                } else {
                    Text("Bu ayar yalnızca bu yılın Ramazan'ı için geçerlidir.")
                }
            }

            Section {
                ForEach(UserSettings.sahurReminderOptions, id: \.self) { minutes in
                    SettingsSelectionRow(
                        title: minutes == 0 ? String(localized: "Kapalı") : String(localized: "İmsak'tan \(minutes) dk önce"),
                        isSelected: model.settings.sahurReminderMinutes == minutes
                    ) {
                        model.updateSettings {
                            $0.sahurReminderMinutes = minutes
                            $0.sahurPromptShown = true
                        }
                    }
                }
            } header: {
                Text("Sahur hatırlatması")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    // RM-FR-030: iftar bildirimi Akşam bildiriminin Ramazan metnidir.
                    if !model.settings.preference(for: .aksam).enabled {
                        Text("Akşam bildirimi kapalı olduğu için iftar bildirimi gönderilmez.")
                            .accessibilityIdentifier("ramadanSettings.aksamOffNote")
                    } else {
                        Text("İftar bildirimi, Akşam vakti bildiriminin Ramazan'daki metnidir.")
                    }
                }
            }
        }
        .navigationTitle("Ramazan")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func offsetTitle(_ value: Int) -> String {
        switch value {
        case -1: String(localized: "Bir gün önce")
        case 1: String(localized: "Bir gün sonra")
        default: period.isEstimated ? String(localized: "Hesaplanan tarih") : String(localized: "Diyanet takvimi")
        }
    }

    /// "8 Şubat – 8 Mart"
    private func dateRange(for value: Int) -> String {
        let base = period.shifted(by: value - offset)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.timeZone = model.activeTimeZone
        formatter.dateFormat = "d MMMM"
        let start = formatter.string(from: base.start.noon(in: model.activeTimeZone))
        let end = formatter.string(from: base.end.noon(in: model.activeTimeZone))
        return "\(start) – \(end)"
    }
}
