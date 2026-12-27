import SwiftUI
import VakitKit

struct HatimHistoryView: View {
    let model: AppModel
    @Environment(\.colorScheme) private var scheme
    @State private var deleting: UUID?

    private var atmosphere: Atmosphere { .forPrayer(model.currentPrayer?.prayer, colorScheme: scheme) }

    var body: some View {
        List(model.hatim.finished) { item in
            let start = item.startedOn.hatimDate(model.activeTimeZone, template: "dMMMMy")
            let end = item.finishedOn.hatimDate(model.activeTimeZone, template: "dMMMMy")
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    if let name = item.name { Text(name).font(.headline) }
                    if case .ramadan = item.term {
                        Text(PanelText.string("Ramazan mukabelesi"))
                    } else {
                        Text(PanelText.string("Kişisel hatim"))
                    }
                    Text(verbatim: "\(start) – \(end)").font(.subheadline).foregroundStyle(atmosphere.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button(role: .destructive) { deleting = item.id } label: {
                    Image(systemName: "trash").frame(width: 44, height: 44)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(PanelText.string("Hatmi sil"))
            }
            .listRowBackground(Color.clear)
            .listRowSeparatorTint(atmosphere.separator)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .foregroundStyle(atmosphere.ink)
        .atmosphereBackground(atmosphere)
        .toolbarColorScheme(scheme, for: .navigationBar)
        .overlay {
            if model.hatim.finished.isEmpty { Text(PanelText.string("Henüz biten hatim yok.")).foregroundStyle(atmosphere.inkSecondary) }
        }
        .navigationTitle(PanelText.string("Biten hatimler"))
        .alert(PanelText.string("Hatim silinsin mi?"), isPresented: Binding(
            get: { deleting != nil }, set: { if !$0 { deleting = nil } }
        ), presenting: deleting) { id in
            Button(PanelText.string("İptal"), role: .cancel) {}
            Button(PanelText.string("Sil"), role: .destructive) { model.updateHatim { $0.deleteFinished(id: id) } }
        }
        .replaySuspended()
    }
}
