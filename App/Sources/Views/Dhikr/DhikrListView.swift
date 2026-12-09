import HuzurKit
import SwiftUI

struct DhikrListView: View {
    let model: AppModel
    let atmosphere: Atmosphere

    @Environment(\.dismiss) private var dismiss
    @State private var editMode: EditMode = .inactive
    @State private var showingAdd = false
    @State private var editingDhikr: Dhikr?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(PanelText.string("Kapat")) { dismiss() }
                    .frame(minHeight: 44)
                Spacer()
                if !model.dhikr.items.isEmpty {
                    Button {
                        withAnimation { editMode = editMode.isEditing ? .inactive : .active }
                    } label: {
                        Text(PanelText.string(editMode.isEditing ? "Bitti" : "Düzenle"))
                            .frame(minHeight: 44)
                    }
                }
            }
            .font(HuzurFont.rowName)
            .foregroundStyle(atmosphere.accent)
            .padding(.horizontal, 24)

            Text(PanelText.string("Zikirler"))
                .font(HuzurFont.heroName)
                .foregroundStyle(atmosphere.ink)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.vertical, 8)

            List {
                ForEach(model.dhikr.items) { dhikr in
                    row(dhikr)
                        .listRowBackground(Color.clear)
                        .listRowSeparatorTint(atmosphere.separator)
                }
                .onDelete(perform: delete)
                .onMove { source, destination in
                    model.updateDhikr { $0.items.move(fromOffsets: source, toOffset: destination) }
                }

                Button {
                    showingAdd = true
                } label: {
                    Text(PanelText.string("Yeni zikir ekle"))
                        .font(HuzurFont.rowName)
                        .foregroundStyle(atmosphere.accent)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("dhikr.list.add")
                .listRowInsets(EdgeInsets(top: 8, leading: 24, bottom: 8, trailing: 24))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.editMode, $editMode)
        }
        .buttonStyle(.plain)
        .tint(atmosphere.accent)
        .atmosphereBackground(atmosphere)
        .sheet(isPresented: $showingAdd) {
            DhikrEditView(model: model, atmosphere: atmosphere)
        }
        .sheet(item: $editingDhikr) { dhikr in
            DhikrEditView(model: model, atmosphere: atmosphere, dhikr: dhikr)
        }
    }

    private func row(_ dhikr: Dhikr) -> some View {
        let selected = model.dhikr.selected?.id == dhikr.id
        return Button {
            if editMode.isEditing {
                editingDhikr = dhikr
            } else {
                model.updateDhikr { $0.selectedID = dhikr.id }
                dismiss()
            }
        } label: {
            HStack {
                Text(dhikr.name)
                    .font(HuzurFont.rowName)
                    .foregroundStyle(atmosphere.ink)
                Spacer()
                Text(dhikr.target?.formatted() ?? "—")
                    .font(HuzurFont.rowTime)
                    .foregroundStyle(atmosphere.inkSecondary)
                Image(systemName: "checkmark")
                    .foregroundStyle(atmosphere.accent)
                    .opacity(selected ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(dhikr.name))
        .accessibilityValue(dhikr.target.map { Text(PanelText.string("Hedef \($0)", arguments: [.integer($0)])) } ?? Text(PanelText.string("Hedef yok")))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(editMode.isEditing ? Text(PanelText.string("Zikri düzenler")) : Text(PanelText.string("Zikri seçer")))
    }

    private func delete(at offsets: IndexSet) {
        model.updateDhikr { state in
            state.items.remove(atOffsets: offsets)
            state.selectedID = state.selected?.id
        }
        if model.dhikr.items.isEmpty {
            editMode = .inactive
        }
    }
}
