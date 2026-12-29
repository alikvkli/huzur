import VakitKit
import SwiftUI

struct DailyContentSettingsView: View {
    let model: AppModel

    var body: some View {
        Form {
            Section {
                Toggle(
                    PanelText.string("Bildirim gönder"),
                    isOn: Binding(
                        get: { model.settings.verseEnabled },
                        set: { enabled in
                            model.updateSettings { $0.verseEnabled = enabled }
                        }
                    )
                )

                if model.settings.verseEnabled {
                    DatePicker(
                        PanelText.string("Saat"),
                        selection: timeOfDayBinding(
                            get: { model.settings.verseTime },
                            set: { tod in model.updateSettings { $0.verseTime = tod } }
                        ),
                        displayedComponents: .hourAndMinute
                    )
                    .environment(\.timeZone, model.activeTimeZone)
                    .accessibilityLabel(PanelText.string("Günün ayeti bildirim saati"))
                }
            } header: {
                Text(PanelText.string("Günün ayeti"))
            }

            Section {
                Toggle(
                    PanelText.string("Bildirim gönder"),
                    isOn: Binding(
                        get: { model.settings.hadithEnabled },
                        set: { enabled in
                            model.updateSettings { $0.hadithEnabled = enabled }
                        }
                    )
                )

                if model.settings.hadithEnabled {
                    DatePicker(
                        PanelText.string("Saat"),
                        selection: timeOfDayBinding(
                            get: { model.settings.hadithTime },
                            set: { tod in model.updateSettings { $0.hadithTime = tod } }
                        ),
                        displayedComponents: .hourAndMinute
                    )
                    .environment(\.timeZone, model.activeTimeZone)
                    .accessibilityLabel(PanelText.string("Günün hadisi bildirim saati"))
                }
            } header: {
                Text(PanelText.string("Günün hadisi"))
            } footer: {
                Text(PanelText.string("Seçtiğiniz saatte her gün bir ayet ve bir hadis, meali ve künyesiyle gelir."))
            }
        }
        .navigationTitle(PanelText.string("Günün ayeti ve hadisi"))
        .navigationBarTitleDisplayMode(.inline)
        .replayScreen("/settings/daily-content")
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
