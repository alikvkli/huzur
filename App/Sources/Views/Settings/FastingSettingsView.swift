import VakitKit
import SwiftUI
import UIKit

struct FastingSettingsView: View {
    let model: AppModel

    @Environment(\.openURL) private var openURL
    @State private var confirmsDeletion = false

    private var showsPermissionWarning: Bool {
        model.fasting.enabled && model.fasting.reminderEnabled
            && model.healthSnapshot.authorizationStatus == .denied
    }

    var body: some View {
        Form {
            Section {
                Toggle(PanelText.string("Oruç takibi"), isOn: Binding(
                    get: { model.fasting.enabled },
                    set: { enabled in
                        model.updateFasting { $0.enabled = enabled }
                    }
                ))
            } footer: {
                Text(PanelText.string("Kapatınca kayıtlarınız silinmez."))
            }

            Section {
                Toggle(PanelText.string("Ramazan'dan önce hatırlat"), isOn: Binding(
                    get: { model.fasting.reminderEnabled },
                    set: { enabled in
                        model.updateFasting { $0.reminderEnabled = enabled }
                        if enabled, model.healthSnapshot.authorizationStatus == .notDetermined {
                            Task { _ = await model.requestNotificationPermission() }
                        }
                    }
                ))
                .disabled(!model.fasting.enabled)

                if showsPermissionWarning {
                    Button(PanelText.string("Ayarlar'da aç")) {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                }
            } footer: {
                Text(showsPermissionWarning
                    ? PanelText.string("Bildirim izni kapalı. Hatırlatma için izin verin.")
                    : PanelText.string("Kaza borcunuz varsa Ramazan'a 30 gün kala tek bildirim gelir."))
            }

            Section {
                Button(PanelText.string("Oruç verisini sil"), role: .destructive) {
                    confirmsDeletion = true
                }
            } footer: {
                Text(PanelText.string("Kayıtlarınız yalnızca bu telefonda durur."))
            }
        }
        .navigationTitle(PanelText.string("Oruç takibi"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(PanelText.string("Oruç verisi silinsin mi?"), isPresented: $confirmsDeletion) {
            Button(PanelText.string("İptal"), role: .cancel) {}
            Button(PanelText.string("Sil"), role: .destructive) {
                model.deleteFastingData()
            }
        } message: {
            Text(PanelText.string("Kaza orucu borcu, yıllık sayı ve Ramazan işaretleri silinecek."))
        }
        .replayScreen("/settings/fasting")
    }
}
