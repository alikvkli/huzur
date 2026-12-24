import VakitKit
import SwiftUI

struct DhikrListView: View {
    let model: AppModel
    let atmosphere: Atmosphere

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var editMode: EditMode = .inactive
    @State private var showingAdd = false
    @State private var editingDhikr: Dhikr?

    var body: some View {
        List {
            Section {
                ForEach(model.dhikr.items) { dhikr in
                    row(dhikr)
                        .listRowBackground(atmosphere.ink.opacity(0.05))
                        .listRowSeparatorTint(atmosphere.separator)
                }
                .onDelete(perform: delete)
                .onMove { source, destination in
                    model.updateDhikr { $0.items.move(fromOffsets: source, toOffset: destination) }
                }
            }

            Section {
                Button {
                    showingAdd = true
                } label: {
                    Label(PanelText.string("Yeni zikir ekle"), systemImage: "plus")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("dhikr.list.add")
                .listRowBackground(atmosphere.ink.opacity(0.05))
            }
        }
        .font(VakitFont.rowName)
        .foregroundStyle(atmosphere.ink)
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .environment(\.editMode, $editMode)
        .tint(atmosphere.ink)
        .atmosphereBackground(atmosphere)
        .navigationTitle(PanelText.string("Zikirlerim"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(PanelText.string("Kapat")) { dismiss() }
            }
            if !model.dhikr.items.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(PanelText.string(editMode.isEditing ? "Bitti" : "Düzenle")) {
                        withAnimation { editMode = editMode.isEditing ? .inactive : .active }
                    }
                }
            }
        }
        .sheet(isPresented: $showingAdd) {
            NavigationStack { DhikrEditView(model: model, atmosphere: atmosphere) }
        }
        .sheet(item: $editingDhikr) { dhikr in
            NavigationStack { DhikrEditView(model: model, atmosphere: atmosphere, dhikr: dhikr) }
        }
        .replayScreen("/dhikr/list")
    }

    private func row(_ dhikr: Dhikr) -> some View {
        let selected = model.dhikr.selected?.id == dhikr.id
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout())
        return Button {
            if editMode.isEditing {
                editingDhikr = dhikr
            } else {
                model.updateDhikr { $0.selectedID = dhikr.id }
                dismiss()
            }
        } label: {
            layout {
                Text(dhikr.name)
                    .foregroundStyle(atmosphere.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .replayMasked()
                if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 8) }
                HStack {
                    if selected {
                        Image(systemName: "checkmark")
                            .foregroundStyle(atmosphere.accent)
                            .accessibilityHidden(true)
                    }
                    Text(dhikr.target?.formatted() ?? PanelText.string("Hedefsiz"))
                        .font(VakitFont.rowTime)
                        .foregroundStyle(atmosphere.inkSecondary)
                        .replayMasked()
                }
                .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(dhikr.name))
        .accessibilityValue(dhikr.target.map { Text(PanelText.string("Hedef \($0)", arguments: [.integer($0)])) } ?? Text(PanelText.string("Hedef yok")))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(editMode.isEditing ? Text(PanelText.string("Zikri düzenler")) : Text(PanelText.string("Zikri seçer")))
    }

    private func delete(at offsets: IndexSet) {
        let deletedIDs = Set(offsets.map { model.dhikr.items[$0].id })
        model.updateDhikr { $0.removeItems(withIDs: deletedIDs) }
        if model.dhikr.items.isEmpty {
            editMode = .inactive
        }
    }
}
