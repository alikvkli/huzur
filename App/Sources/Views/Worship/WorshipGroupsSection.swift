import SwiftUI
import VakitKit

/// Grup kurma ya da kodla katılma sayfası.
enum WorshipGroupAdding: String, Identifiable {
    case create, join
    var id: String { rawValue }
}

/// "Grup kur" ve "Kodla katıl" menüsü. Sayfayı kök ekran açar; menü kaybolsa da sayfa açık kalır.
struct WorshipGroupMenu<Label: View>: View {
    @Binding var adding: WorshipGroupAdding?
    let title: String
    @ViewBuilder let label: Label

    var body: some View {
        Menu {
            Button(PanelText.string("Grup kur"), systemImage: "plus") { adding = .create }
            Button(PanelText.string("Kodla katıl"), systemImage: "number") { adding = .join }
        } label: { label }
            .accessibilityLabel(PanelText.string("Hatim grubu ekle"))
            .accessibilityInputLabels([title])
            .accessibilityIdentifier("worship.groups.add")
    }
}

/// Hatim bölümündeki gruplar; her satır grubun halkası ve kullanıcıyı ilgilendiren tek cümledir (spec 022).
struct WorshipGroupRows: View {
    let model: AppModel
    let today: DayKey
    /// Üstünde kişisel hatim varsa ilk satırdan önce de çizgi durur.
    let startsWithDivider: Bool
    let atmosphere: Atmosphere

    var body: some View {
        ForEach(model.hatimGroups.groups) { group in
            if startsWithDivider || group.id != model.hatimGroups.groups.first?.id {
                Rectangle().fill(atmosphere.separator).frame(height: 0.5).accessibilityHidden(true)
                    .padding(.top, 8)
            }
            row(group)
        }
    }

    private func row(_ group: HatimGroup) -> some View {
        let next = group.unread(of: group.me).first
        return NavigationLink(value: WorshipRoute.group(group.id)) {
            HStack(spacing: 14) {
                JuzRing(juz: group.juz, next: next, size: 40, lineWidth: 4, atmosphere: atmosphere) {
                    Text(verbatim: "\(group.readCount)")
                        .font(.system(size: 13, weight: .semibold).monospacedDigit())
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
            .padding(.top, 6)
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
