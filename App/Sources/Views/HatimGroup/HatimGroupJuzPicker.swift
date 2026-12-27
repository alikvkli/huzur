import SwiftUI
import VakitKit

/// "Cüz seç": boş cüzler yalnızca almak ya da vermek istenince görünür (HG-FR-010, 020).
struct HatimGroupJuzPicker: View {
    let model: AppModel
    let groupID: String
    /// Kişi sayfasından "Cüz ver" denince seçim o kişiye ayrılır.
    let recipient: HatimGroup.Member?
    let atmosphere: Atmosphere
    /// Hata dönerse sayfa açık kalır; dolu çıkan cüzler listeden kendiliğinden düşer.
    let claim: (Set<Int>, HatimGroup.Member?) async -> HatimGroupError?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var size
    @ScaledMetric(relativeTo: .body) private var circleSize: CGFloat = 46
    @State private var selection: Set<Int> = []
    @State private var choosesMember = false
    @State private var isBusy = false
    @State private var error: HatimGroupError?

    private var group: HatimGroup? { model.hatimGroups.group(groupID) }
    private var isOffline: Bool { model.hatimGroups.offline.contains(groupID) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(hint).font(.subheadline).foregroundStyle(atmosphere.inkSecondary)
                    grid
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .safeAreaInset(edge: .bottom) { footer }
            .background(atmosphere.top)
            .navigationTitle(recipient == nil ? PanelText.string("Cüz seç") : PanelText.string("Cüz ver"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(PanelText.string("Vazgeç")) { dismiss() }
                }
            }
            .navigationDestination(isPresented: $choosesMember) {
                if let group {
                    HatimGroupMemberPicker(group: group, juz: selection.sorted(), atmosphere: atmosphere) { member in
                        choosesMember = false
                        submit(for: member)
                    }
                    .background(atmosphere.top)
                }
            }
        }
        .foregroundStyle(atmosphere.ink)
        .tint(atmosphere.accent)
        .presentationBackground(atmosphere.top)
        .presentationDetents(detents)
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(isBusy)
        .sensoryFeedback(.selection, trigger: selection)
        .onChange(of: group?.freeJuz) { _, free in selection.formIntersection(free ?? []) }
        .alert(error?.message ?? "", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button(PanelText.string("Tamam"), role: .cancel) {}
        }
    }

    /// Az cüz kaldıysa pencere yarım açılır, altta boş alan kalmaz.
    private var detents: Set<PresentationDetent> {
        if size.isAccessibilitySize { return [.large] }
        return (group?.freeJuz.count ?? 0) <= 15 ? [.medium, .large] : [.fraction(0.7), .large]
    }

    private var hint: String {
        if isOffline { return PanelText.string("Cüz almak için bağlantı gerekiyor.") }
        if let recipient { return PanelText.string("\(recipient.nickname) için seçin.", arguments: [.text(recipient.nickname)]) }
        return PanelText.string("Almak istediklerinize dokunun.")
    }

    private var grid: some View {
        let diameter = min(max(circleSize, 46), 84)
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: diameter), spacing: 8)], alignment: .leading, spacing: 10) {
            ForEach(group?.freeJuz ?? [], id: \.self) { n in
                let isSelected = selection.contains(n)
                Button { if isSelected { selection.remove(n) } else { selection.insert(n) } } label: {
                    Text(verbatim: "\(n)")
                        .font(.body.weight(.medium).monospacedDigit())
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(isSelected ? atmosphere.onAccent : (isOffline ? atmosphere.inkSecondary : atmosphere.ink))
                        .frame(width: diameter, height: diameter)
                        .background {
                            if isSelected {
                                Circle().fill(atmosphere.accent)
                            } else {
                                Circle().strokeBorder(atmosphere.ink.opacity(isOffline ? 0.12 : 0.28), lineWidth: 1)
                            }
                        }
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(isOffline || isBusy)
                .accessibilityLabel(PanelText.string("\(n). cüz, boş", arguments: [.integer(n)]))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("hatimGroup.free.\(n)")
            }
        }
    }

    private var footer: some View {
        let buttons = size.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 10))
        let isEmpty = selection.isEmpty, count = selection.count
        return HatimGroupFooter(atmosphere: atmosphere, fill: atmosphere.top) {
            buttons {
                if let recipient {
                    Button { submit(for: recipient) } label: {
                        Text(PanelText.string("\(recipient.nickname) için ayır", arguments: [.text(recipient.nickname)])).hatimAction(atmosphere)
                    }
                    .accessibilityIdentifier("hatimGroup.give")
                } else {
                    if let group, group.isFounder, group.members.count > 1 {
                        Button { choosesMember = true } label: {
                            Text(PanelText.string("Bir üyeye ver")).hatimSecondaryAction(atmosphere)
                        }
                        .accessibilityIdentifier("hatimGroup.pick")
                    }
                    Button { submit(for: nil) } label: {
                        Text(count > 1 ? PanelText.string("\(count) cüzü al", arguments: [.integer(count)]) : PanelText.string("Cüzü al"))
                            .hatimAction(atmosphere)
                    }
                    .accessibilityIdentifier("hatimGroup.take")
                }
            }
            .buttonStyle(.plain)
            .disabled(isEmpty || isBusy || isOffline)
            .opacity(isEmpty || isOffline ? 0.4 : 1)
        }
    }

    private func submit(for member: HatimGroup.Member?) {
        guard !isBusy, !selection.isEmpty else { return }
        isBusy = true
        Task {
            error = await claim(selection, member)
            isBusy = false
        }
    }
}

extension View {
    func hatimSecondaryAction(_ atmosphere: Atmosphere) -> some View {
        font(.headline)
            .foregroundStyle(atmosphere.accent)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(atmosphere.accent.opacity(0.14), in: Capsule())
    }
}
