import VakitKit
import SwiftUI

struct PrayerTrackingSettingsView: View {
    let model: AppModel

    @State private var confirmsDeletion = false

    var body: some View {
        Form {
            Section {
                Toggle(PanelText.string("Namaz takibi"), isOn: Binding(
                    get: { model.tracking.enabled },
                    set: { enabled in
                        let today = DayKey(date: AppClock.now, timeZone: model.activeTimeZone)
                        model.updateTracking { $0.setEnabled(enabled, today: today) }
                    }
                ))
            }

            Section {
                Button(PanelText.string("Tüm takip verisini sil"), role: .destructive) {
                    confirmsDeletion = true
                }
            } footer: {
                Text(PanelText.string("Namaz işaretleri ve kaza sayıları silinecek."))
            }
        }
        .navigationTitle(PanelText.string("Namaz takibi"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(PanelText.string("Tüm takip verisi silinsin mi?"), isPresented: $confirmsDeletion) {
            Button(PanelText.string("İptal"), role: .cancel) {}
            Button(PanelText.string("Sil"), role: .destructive) {
                model.deleteTrackingData()
            }
        } message: {
            Text(PanelText.string("Namaz işaretleri ve kaza sayıları silinecek."))
        }
        .replayScreen("/settings/prayer-tracking")
    }
}
