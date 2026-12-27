import SwiftUI
import VakitKit

/// Hangi sekmede olunursa olunsun gösterilen grup sayfası ve uyarıları: davet ve artık var olmayan grup.
struct HatimGroupInvitation: ViewModifier {
    struct Code: Identifiable { let id: String }

    let model: AppModel
    @Binding var invite: Code?
    @Binding var notice: String?
    let open: (String) -> Void

    func body(content: Content) -> some View {
        let gone = model.hatimGroups.goneName ?? ""
        content
            .sheet(item: $invite) { item in
                NavigationStack { HatimGroupJoinView(model: model, initialCode: item.id, didJoin: open) }
                    .replaySuspended()
            }
            .alert(notice ?? "", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
                Button(PanelText.string("Tamam"), role: .cancel) {}
            }
            .alert(
                PanelText.string("\(gone) artık listenizde değil", arguments: [.text(gone)]),
                isPresented: Binding(get: { model.hatimGroups.goneName != nil }, set: { if !$0 { model.hatimGroups.goneName = nil } })
            ) {
                Button(PanelText.string("Tamam"), role: .cancel) {}
            } message: {
                Text(PanelText.string("Grup silindi ya da gruptan çıkarıldınız. Kişisel hatminiz etkilenmez."))
            }
    }
}
