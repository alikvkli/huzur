import SwiftUI
import VakitKit

/// İbadet'te katılınan gruplar; her satır grubun halkası ve kullanıcıyı ilgilendiren tek cümledir (spec 022).
struct WorshipGroupsSection: View {
    let model: AppModel
    let today: DayKey
    let atmosphere: Atmosphere
    let open: (String) -> Void

    @Environment(\.dynamicTypeSize) private var size
    @State private var adds: Adding?

    private enum Adding: String, Identifiable { case create, join; var id: String { rawValue } }

    var body: some View {
        let groups = model.hatimGroups.groups
        VStack(alignment: .leading, spacing: 2) {
            Rectangle().fill(atmosphere.separator).frame(height: 0.5).accessibilityHidden(true)
            HStack {
                HatimGroupSectionTitle(title: PanelText.string("Hatim grupları"), atmosphere: atmosphere)
                Spacer(minLength: 8)
                if model.hatimGroups.canAdd {
                    Menu {
                        Button(PanelText.string("Grup kur"), systemImage: "plus") { adds = .create }
                        Button(PanelText.string("Kodla katıl"), systemImage: "number") { adds = .join }
                    } label: {
                        Text(PanelText.string("Ekle"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(atmosphere.accent)
                            .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(PanelText.string("Hatim grubu ekle"))
                    .accessibilityInputLabels([PanelText.string("Ekle")])
                    .accessibilityIdentifier("worship.groups.add")
                }
            }
            .frame(minHeight: 44)
            if groups.isEmpty {
                Text(PanelText.string("30 cüzü aileniz ya da arkadaşlarınızla paylaşın."))
                    .font(VakitFont.rowName)
                    .foregroundStyle(atmosphere.ink)
                    .frame(minHeight: 44, alignment: .leading)
            }
            ForEach(groups) { row($0) }
        }
        .padding(.bottom, 12)
        .closesOnExternalOpen { adds = nil }
        .sheet(item: $adds) { item in
            NavigationStack {
                switch item {
                case .create: HatimGroupCreateView(model: model, didCreate: open)
                case .join: HatimGroupJoinView(model: model, didJoin: open)
                }
            }
            .replaySuspended()
        }
    }

    private func row(_ group: HatimGroup) -> some View {
        let next = group.unread(of: group.me).first
        return NavigationLink(value: WorshipRoute.group(group.id)) {
            HStack(spacing: 14) {
                JuzRing(juz: group.juz, next: next, size: 46, lineWidth: 4, atmosphere: atmosphere) {
                    Text(verbatim: "\(group.readCount)")
                        .font(.system(size: 14, weight: .semibold).monospacedDigit())
                        .foregroundStyle(atmosphere.ink)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(group.name).font(VakitFont.rowName).foregroundStyle(atmosphere.ink)
                    Text(status(group, next: next)).font(.subheadline).foregroundStyle(atmosphere.inkSecondary)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(atmosphere.inkSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .replayMasked()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("worship.group.\(group.name)")
    }

    private func status(_ group: HatimGroup, next: Int?) -> String {
        if group.isComplete { return PanelText.string("Hatim tamamlandı") }
        if group.isExpired(on: today, calendar: model.ramadanMode.calendar) { return PanelText.string("Süre doldu") }
        if let next { return PanelText.string("Sıradaki cüzünüz \(next)", arguments: [.integer(next)]) }
        let free = group.freeJuz.count
        if free > 0 { return PanelText.string("\(free) cüz boş", arguments: [.integer(free)]) }
        return group.juz(of: group.me).isEmpty ? PanelText.string("Bütün cüzler alındı") : PanelText.string("Cüzlerinizi okudunuz")
    }
}
