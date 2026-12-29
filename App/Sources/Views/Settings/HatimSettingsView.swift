import SwiftUI
import VakitKit

struct HatimSettingsView: View {
    let model: AppModel
    @State private var deleting = false
    @State private var denied = false
    @State private var requesting = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        Form {
            Section {
                Toggle(PanelText.string("Hatim takibi"), isOn: Binding(
                    get: { model.hatim.enabled },
                    set: { value in model.updateHatim { $0.enabled = value } }
                ))
            } footer: {
                Text(model.hatimGroups.groups.isEmpty
                     ? PanelText.string("Kapatınca kayıtlarınız silinmez.")
                     : PanelText.string("Kapatınca kayıtlarınız silinmez. Hatim gruplarınız gizlenir ama gruptan ayrılmış olmazsınız."))
            }
            Section {
                Toggle(PanelText.string("Okuma hatırlatması"), isOn: Binding(
                    get: { model.hatim.reminderEnabled },
                    set: { setReminder($0) }
                ))
                .disabled(requesting || !model.hatim.enabled)
                if model.hatim.reminderEnabled {
                    DatePicker(PanelText.string("Saat"), selection: time, displayedComponents: .hourAndMinute)
                        .environment(\.timeZone, model.activeTimeZone)
                        .disabled(!model.hatim.enabled)
                }
                if needsPermission {
                    Button(PanelText.string("Bildirim ayarlarını aç")) {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                }
            } footer: {
                if needsPermission {
                    Text(PanelText.string("Bildirim izni henüz verilmedi."))
                } else {
                    Text(PanelText.string("Günde en fazla bir bildirim gelir. Günün hedefi tamamsa gelmez."))
                }
            }
            Section {
                Button(PanelText.string("Hatim verisini sil"), role: .destructive) { deleting = true }
            } footer: {
                Text(PanelText.string("Kayıtlarınız yalnızca bu telefonda durur."))
            }
        }
        .navigationTitle(PanelText.string("Hatim takibi"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(PanelText.string("Hatim verisi silinsin mi?"), isPresented: $deleting) {
            Button(PanelText.string("İptal"), role: .cancel) {}
            Button(PanelText.string("Sil"), role: .destructive) { model.deleteHatimData() }
        } message: {
            Text(PanelText.string("Süren ve biten tüm hatimler silinecek."))
        }
        .task { await model.refreshHealthOnly() }
        .onChange(of: model.healthSnapshot.isAuthorized, initial: true) { _, authorized in
            if authorized { denied = false }
        }
        .replaySuspended()
    }

    private var needsPermission: Bool {
        denied || (model.hatim.reminderEnabled && !model.healthSnapshot.isAuthorized)
    }

    private func setReminder(_ enabled: Bool) {
        guard enabled else {
            model.updateHatim { $0.reminderEnabled = false }
            return
        }
        requesting = true
        Task {
            denied = !(await model.requestNotificationPermission())
            requesting = false
            if !denied { model.updateHatim { $0.reminderEnabled = true } }
        }
    }

    private var time: Binding<Date> {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = model.activeTimeZone
        return Binding(get: {
            calendar.date(bySettingHour: model.hatim.reminderHour, minute: model.hatim.reminderMinute,
                          second: 0, of: AppClock.now) ?? AppClock.now
        }, set: { date in
            model.updateHatim {
                $0.reminderHour = calendar.component(.hour, from: date)
                $0.reminderMinute = calendar.component(.minute, from: date)
            }
        })
    }
}
