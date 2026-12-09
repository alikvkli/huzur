import HuzurKit
import SwiftUI

struct PrayerTrackingSettingsView: View {
    let model: AppModel

    @Environment(\.colorScheme) private var colorScheme
    @State private var confirmsDeletion = false

    private var atmosphere: Atmosphere {
        .forPrayer(model.currentPrayer?.prayer, colorScheme: colorScheme)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Toggle(PanelText.string("Namaz takibi"), isOn: Binding(
                    get: { model.tracking.enabled },
                    set: { enabled in
                        let today = DayKey(date: AppClock.now, timeZone: model.activeTimeZone)
                        model.updateTracking { $0.setEnabled(enabled, today: today) }
                    }
                ))
                .foregroundStyle(atmosphere.ink)
                .padding(.vertical, 8)

                Rectangle()
                    .fill(atmosphere.separator)
                    .frame(height: 0.5)
                    .accessibilityHidden(true)

                Button {
                    confirmsDeletion = true
                } label: {
                    Text(PanelText.string("Tüm takip verisini sil"))
                        .foregroundStyle(atmosphere.accent)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .font(HuzurFont.rowName)
            .padding(24)
        }
        .atmosphereBackground(atmosphere)
        .tint(atmosphere.accent)
        .navigationTitle(PanelText.string("Namaz takibi"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .alert(PanelText.string("Tüm takip verisi silinsin mi?"), isPresented: $confirmsDeletion) {
            Button(PanelText.string("İptal"), role: .cancel) {}
            Button(PanelText.string("Sil"), role: .destructive) {
                model.deleteTrackingData()
            }
        } message: {
            Text(PanelText.string("Namaz işaretleri ve kaza sayıları silinecek."))
        }
    }
}
