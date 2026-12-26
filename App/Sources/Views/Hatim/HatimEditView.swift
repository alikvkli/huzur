import SwiftUI
import VakitKit

struct HatimEditView: View {
    let model: AppModel
    let item: Hatim
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var name: String
    @State private var isOpen: Bool
    /// "Süresiz" açılıp kapanınca aynı tarih geri gelir.
    @State private var end: DayKey
    @State private var deleting = false

    init(model: AppModel, item: Hatim, choosesNewEnd: Bool = false) {
        self.model = model
        self.item = item
        _name = State(initialValue: item.name ?? "")
        let renewed = Hatim.monthlyEnd(from: DayKey(date: AppClock.now, timeZone: model.activeTimeZone))
        _isOpen = State(initialValue: item.term == .open)
        if case .until(let end) = item.term, !choosesNewEnd {
            _end = State(initialValue: end)
        } else {
            _end = State(initialValue: renewed)
        }
    }

    private var atmosphere: Atmosphere { .forPrayer(model.currentPrayer?.prayer, colorScheme: scheme) }

    var body: some View {
        let today = DayKey(date: AppClock.now, timeZone: model.activeTimeZone)
        Form {
            Section { HatimNameField(name: $name) }
            if !item.isRamadan {
                Section {
                    Toggle(PanelText.string("Süresiz"), isOn: $isOpen)
                    if !isOpen {
                        if end < today {
                            Button(PanelText.string("Yeni bitiş tarihi seç")) { end = Hatim.monthlyEnd(from: today) }
                        } else {
                            HatimDatePicker(today: today, zone: model.activeTimeZone, end: end) { end = $0 }
                        }
                    }
                } footer: {
                    if !isOpen, item.term != .until(end) {
                        Text(PanelText.string("Kalan cüzler bugünden bu tarihe yeniden dağıtılır."))
                    }
                }
            }
            Section {
                Button(PanelText.string("Hatmi sil"), role: .destructive) { deleting = true }
            }
        }
        .navigationTitle(PanelText.string("Hatmi düzenle"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button(PanelText.string("İptal")) { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button(PanelText.string("Kaydet")) {
                    model.updateHatim { state in
                        state.update(id: item.id) {
                            $0.name = name
                            $0.setEnd(isOpen ? nil : end, today: today)
                        }
                    }
                    dismiss()
                }
            }
        }
        .alert(PanelText.string("Hatim silinsin mi?"), isPresented: $deleting) {
            Button(PanelText.string("İptal"), role: .cancel) {}
            Button(PanelText.string("Sil"), role: .destructive) {
                model.updateHatim { $0.deleteActive(id: item.id) }
                dismiss()
            }
        } message: {
            Text(PanelText.string("İşaretleriniz silinir, geçmişe eklenmez."))
        }
        .scrollContentBackground(.hidden)
        .atmosphereBackground(atmosphere)
        .tint(atmosphere.accent)
        .toolbarColorScheme(scheme, for: .navigationBar)
        .replaySuspended()
    }
}
