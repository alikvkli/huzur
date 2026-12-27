import SwiftUI
import VakitKit

/// "Kime verilsin?": herkesin okuyacağı cüzler aynı yerde görünür.
struct HatimGroupMemberPicker: View {
    let group: HatimGroup
    let juz: [Int]
    let atmosphere: Atmosphere
    let pick: (HatimGroup.Member) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(PanelText.string("Kime verilsin?"))
                    .font(.title2.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                let list = juz.hatimList
                Text(PanelText.string("\(list). cüz. Üye bunu grubu açınca görür, isterse bırakabilir.", arguments: [.text(list)]))
                    .font(.subheadline)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .padding(.top, 2)
                    .padding(.bottom, 14)
                ForEach(group.members.filter { $0.id != group.me }) { member in
                    let unread = group.unread(of: member.id)
                    Button { pick(member) } label: {
                        VStack(spacing: 0) {
                            Rectangle().fill(atmosphere.separator).frame(height: 0.5)
                            HStack(spacing: 14) {
                                MemberMonogram(nickname: member.nickname, isMe: false, atmosphere: atmosphere)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(member.nickname).fontWeight(.medium)
                                    Text(unread.isEmpty
                                         ? PanelText.string("Okuyacağı cüz yok")
                                         : PanelText.string("Okuyacağı \(unread.hatimList). cüz", arguments: [.text(unread.hatimList)]))
                                        .font(.subheadline)
                                        .foregroundStyle(atmosphere.inkSecondary)
                                }
                                .multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 12)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("hatimGroup.pick.\(member.nickname)")
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(atmosphere.ink)
        .presentationBackground(atmosphere.top)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

/// Bir kişinin cüzleri ve o kişi için izin verilen eylemler (HG-FR-012, 013, 020…024).
struct HatimGroupMemberSheet: View {
    let model: AppModel
    let group: HatimGroup
    let memberID: String
    let isOffline: Bool
    let atmosphere: Atmosphere
    let read: (Int) -> Void
    let unread: (Int) -> Void
    let release: (Int) -> Void
    let give: (HatimGroup.Member) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var size
    @State private var confirmsRemoval = false
    @State private var confirmsTransfer = false
    @State private var isBusy = false
    @State private var error: HatimGroupError?

    private var isMe: Bool { memberID == group.me }

    var body: some View {
        ScrollView {
            if let member = group.members.first(where: { $0.id == memberID }) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 14) {
                        MemberMonogram(nickname: member.nickname, isMe: isMe, atmosphere: atmosphere)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(member.nickname).font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                            Text(isMe ? PanelText.string("Siz") : (memberID == group.founder ? PanelText.string("Kurucu") : PanelText.string("Üye")))
                                .font(.subheadline).foregroundStyle(atmosphere.inkSecondary)
                        }
                    }
                    .padding(.bottom, 14)
                    let juz = group.juz(of: memberID)
                    if juz.isEmpty {
                        Text(PanelText.string("Henüz cüz almadı")).foregroundStyle(atmosphere.inkSecondary).frame(minHeight: 44)
                    }
                    ForEach(juz) { row($0) }
                    if group.isFounder, !isMe {
                        if !group.freeJuz.isEmpty {
                            Button { give(member) } label: { Text(PanelText.string("Cüz ver")).hatimAction(atmosphere) }
                                .buttonStyle(.plain)
                                .disabled(isOffline)
                                .opacity(isOffline ? 0.4 : 1)
                                .accessibilityIdentifier("hatimGroup.giveTo")
                                .padding(.top, 18)
                        }
                        founderActions(member)
                    }
                    if isOffline, group.isFounder || isMe {
                        Text(PanelText.string("Cüz bırakmak ve vermek için bağlantı gerekiyor."))
                            .font(.footnote).foregroundStyle(atmosphere.inkSecondary).padding(.top, 12)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .foregroundStyle(atmosphere.ink)
        .disabled(isBusy)
        .presentationBackground(atmosphere.top)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .alert(error?.message ?? "", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button(PanelText.string("Tamam"), role: .cancel) {}
        }
    }

    private func row(_ juz: HatimGroup.Juz) -> some View {
        let n = juz.n
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 20))
        return VStack(spacing: 0) {
            Rectangle().fill(atmosphere.separator).frame(height: 0.5)
            layout {
                Text(juz.read ? PanelText.string("\(n). cüz okundu", arguments: [.integer(n)]) : PanelText.string("\(n). cüz", arguments: [.integer(n)]))
                    .foregroundStyle(juz.read ? atmosphere.inkSecondary : atmosphere.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isMe, !juz.read {
                    action(PanelText.string("Okudum"), PanelText.string("\(n). cüzü okudum", arguments: [.integer(n)]), "hatimGroup.sheetRead.\(n)") { read(n) }
                }
                if isMe, juz.read {
                    action(PanelText.string("İşareti kaldır"), PanelText.string("\(n). cüzün işaretini kaldır", arguments: [.integer(n)]), "hatimGroup.unread.\(n)") { unread(n) }
                } else if !juz.read, isMe || group.isFounder, !isOffline {
                    if isMe {
                        action(PanelText.string("Bırak"), PanelText.string("\(n). cüzü bırak", arguments: [.integer(n)]), "hatimGroup.release.\(n)") { release(n) }
                    } else {
                        action(PanelText.string("Boşa çıkar"), PanelText.string("\(n). cüzü boşa çıkar", arguments: [.integer(n)]), "hatimGroup.release.\(n)") { release(n) }
                    }
                }
            }
            .frame(minHeight: 52)
        }
    }

    private func action(_ title: String, _ label: String, _ id: String, perform: @escaping () -> Void) -> some View {
        Button(title, action: perform)
            .fontWeight(.medium)
            .foregroundStyle(atmosphere.accent)
            .frame(minHeight: 44)
            .accessibilityLabel(label)
            .accessibilityInputLabels([title])
            .accessibilityIdentifier(id)
    }

    private func founderActions(_ member: HatimGroup.Member) -> some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout())
        let name = member.nickname
        return layout {
            Button(PanelText.string("Kuruculuğu devret")) { confirmsTransfer = true }
                .foregroundStyle(atmosphere.accent)
                .frame(minHeight: 44)
                .confirmationDialog(PanelText.string("Kuruculuk \(name) adlı üyeye geçsin mi?", arguments: [.text(name)]),
                                    isPresented: $confirmsTransfer, titleVisibility: .visible) {
                    Button(PanelText.string("Devret")) { run(.transferFounder(member: member.id)) }
                    Button(PanelText.string("Vazgeç"), role: .cancel) {}
                } message: {
                    Text(PanelText.string("Bundan sonra cüzleri o dağıtır, yeni turu o başlatır."))
                }
            if !size.isAccessibilitySize { Spacer() }
            Button(PanelText.string("Gruptan çıkar"), role: .destructive) { confirmsRemoval = true }
                .foregroundStyle(atmosphere.destructive)
                .frame(minHeight: 44)
                .accessibilityIdentifier("hatimGroup.remove")
                .confirmationDialog(PanelText.string("\(name) gruptan çıkarılsın mı?", arguments: [.text(name)]),
                                    isPresented: $confirmsRemoval, titleVisibility: .visible) {
                    Button(PanelText.string("Çıkar"), role: .destructive) { run(.remove(member: member.id)) }
                    Button(PanelText.string("Vazgeç"), role: .cancel) {}
                } message: {
                    Text(PanelText.string("Okumadığı cüzler boşa çıkar ve davet kodu yenilenir."))
                }
        }
        .fontWeight(.medium)
        .disabled(isOffline)
        .padding(.top, 6)
    }

    private func run(_ action: HatimGroupAction) {
        isBusy = true
        Task {
            error = await model.hatimGroups.perform(action, in: group.id)
            isBusy = false
            if error == nil { dismiss() }
        }
    }
}
