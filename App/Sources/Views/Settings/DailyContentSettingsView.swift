import HuzurKit
import SwiftUI

struct DailyContentSettingsView: View {
    let model: AppModel

    var body: some View {
        Form {
            Section {
                Toggle(
                    "Bildirim gönder",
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
            } header: {
                Text("Günün ayeti")
            }

            Section {
                Toggle(
                    "Bildirim gönder",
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
                Text("Günün hadisi")
            } footer: {
                Text("Seçtiğiniz saatte her gün bir ayet ve bir hadis, meali ve künyesiyle gelir.")
            }
        }
        .navigationTitle("Günün ayeti ve hadisi")
        .navigationBarTitleDisplayMode(.inline)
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
