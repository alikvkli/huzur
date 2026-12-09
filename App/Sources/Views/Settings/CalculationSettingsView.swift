import HuzurKit
import SwiftUI

/// Vakit hesaplama: yöntem, ikindi hesabı ve dakika ayarı. (UX-FR-022)
struct CalculationSettingsView: View {
    let model: AppModel

    var body: some View {
        Form {
            Section {
                ForEach(CalculationMethod.allCases, id: \.self) { method in
                    SettingsSelectionRow(
                        title: model.remote.calc?.methods.first { $0.id == method }?.name ?? method.displayName,
                        isSelected: model.settings.method == method
                    ) {
                        model.updateSettings { $0.method = method }
                    }
                }
            } footer: {
                Text(PanelText.string("Türkiye'de Diyanet takvimiyle aynı sonucu almak için Diyanet'i seçin."))
            }

            Section {
                ForEach(AsrMethod.allCases, id: \.self) { asr in
                    SettingsSelectionRow(
                        title: asr.displayName,
                        subtitle: asr.caption,
                        isSelected: model.settings.asrMethod == asr
                    ) {
                        model.updateSettings { $0.asrMethod = asr }
                    }
                }
            } header: {
                Text(PanelText.string("İkindi hesabı"))
            }

            Section {
                NavigationLink {
                    PrayerAdjustmentsView(model: model)
                } label: {
                    LabeledContent("Dakika ayarı") {
                        Text(adjustmentSummary)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle(PanelText.string("Vakit hesaplama"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var adjustmentSummary: String {
        let count = model.settings.adjustments.values.filter { $0 != 0 }.count
        return count == 0 ? PanelText.string("Yok") : PanelText.string("\(count) vakit", arguments: [.integer(count)])
    }
}

struct PrayerAdjustmentsView: View {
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
                    .accessibilityLabel(PanelText.string("\(prayer.displayName) dakika ayarı", arguments: [.text("\(prayer.displayName)")]))
                    .accessibilityValue(accessibilityOffset(value))
                }
            } footer: {
                Text(PanelText.string("Hesaplanan vakte en fazla 30 dakika ekleyebilir ya da çıkarabilirsiniz. Camiinizin takvimiyle küçük farkları gidermek için kullanın."))
            }

            if model.settings.adjustments.values.contains(where: { $0 != 0 }) {
                Section {
                    Button(PanelText.string("Hepsini sıfırla"), role: .destructive) {
                        model.updateSettings { $0.adjustments = [:] }
                    }
                }
            }
        }
        .navigationTitle(PanelText.string("Dakika ayarı"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func formattedOffset(_ minutes: Int) -> String {
        if minutes > 0 { return PanelText.string("+\(minutes) dk", arguments: [.integer(minutes)]) }
        if minutes < 0 { return String(localized: "\u{2212}\(abs(minutes)) dk") }
        return "0"
    }

    private func accessibilityOffset(_ minutes: Int) -> String {
        if minutes > 0 { return PanelText.string("artı \(minutes) dakika", arguments: [.integer(minutes)]) }
        if minutes < 0 { return PanelText.string("eksi \(abs(minutes)) dakika", arguments: [.integer(abs(minutes))]) }
        return PanelText.string("0 dakika")
    }
}
