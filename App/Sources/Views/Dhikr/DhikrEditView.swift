import VakitKit
import SwiftUI

struct DhikrEditView: View {
    let model: AppModel
    let atmosphere: Atmosphere
    let dhikr: Dhikr?

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var targetText: String

    init(model: AppModel, atmosphere: Atmosphere, dhikr: Dhikr? = nil) {
        self.model = model
        self.atmosphere = atmosphere
        self.dhikr = dhikr
        _name = State(initialValue: dhikr?.name ?? "")
        _targetText = State(initialValue: dhikr?.target.map { String($0) } ?? "")
    }

    private var draft: (name: String, target: Int?)? {
        guard let validatedName = try? Dhikr.validateName(name) else { return nil }
        let targetInput = targetText.trimmingCharacters(in: .whitespacesAndNewlines)
        let target = Int(targetInput)
        guard targetInput.isEmpty || target != nil else { return nil }
        guard (try? Dhikr.validateTarget(target)) != nil else { return nil }
        return (validatedName, target)
    }

    var body: some View {
        Form {
            Section {
                TextField(PanelText.string("Zikir adı"), text: $name)
                    .onChange(of: name) { _, value in
                        if value.count > Dhikr.maxNameLength {
                            name = String(value.prefix(Dhikr.maxNameLength))
                        }
                    }
                    .listRowBackground(atmosphere.ink.opacity(0.05))
                    .listRowSeparatorTint(atmosphere.separator)
                TextField(PanelText.string("Hedef (isteğe bağlı)"), text: $targetText)
                    .keyboardType(.numberPad)
                    .listRowBackground(atmosphere.ink.opacity(0.05))
                    .listRowSeparatorTint(atmosphere.separator)
            } footer: {
                Text(PanelText.string("Ad en fazla 40 karakter olabilir. Hedef girerseniz 1 ile 9999 arasında olmalı."))
                    .font(VakitFont.heroLabel)
                    .foregroundStyle(atmosphere.inkSecondary)
            }
        }
        .formStyle(.grouped)
        .font(VakitFont.rowName)
        .foregroundStyle(atmosphere.ink)
        .scrollContentBackground(.hidden)
        .tint(atmosphere.ink)
        .atmosphereBackground(atmosphere)
        .navigationTitle(PanelText.string(dhikr == nil ? "Yeni zikir" : "Zikri düzenle"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(PanelText.string("Vazgeç")) { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(PanelText.string("Kaydet"), action: save)
                    .disabled(draft == nil)
            }
        }
    }

    private func save() {
        guard let draft else { return }
        model.updateDhikr { state in
            if let dhikr {
                guard let index = state.items.firstIndex(where: { $0.id == dhikr.id }) else { return }
                state.items[index].name = draft.name
                state.items[index].target = draft.target
            } else {
                state.items.append(Dhikr(name: draft.name, target: draft.target))
                if state.selectedID == nil {
                    state.selectedID = state.selected?.id
                }
            }
        }
        SessionRecording.formSent()
        dismiss()
    }
}
