import SwiftUI
import VakitKit

struct HatimEditView: View {
    let model: AppModel
    let item: Hatim
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var term: HatimTerm
    @State private var deleting = false

    init(model: AppModel, item: Hatim) {
        self.model = model
        self.item = item
        _name = State(initialValue: item.name ?? "")
        _term = State(initialValue: item.term)
    }

    var body: some View {
        let today = DayKey(date: AppClock.now, timeZone: model.activeTimeZone)
        Form {
            Section { HatimNameField(name: $name) }
            if !item.isRamadan {
                Section {
                    Toggle(PanelText.string("Süresiz"), isOn: Binding(
                        get: { term == .open },
                        set: { term = $0 ? .open : .until(Hatim.monthlyEnd(from: today)) }
                    ))
                    if case .until(let end) = term {
                        if end < today {
                            Button(PanelText.string("Yeni bitiş tarihi seç")) { term = .until(today) }
                        } else {
                            HatimDatePicker(today: today, zone: model.activeTimeZone, end: end) { term = .until($0) }
                        }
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
                            $0.term = term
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
        }
        .replaySuspended()
    }
}
