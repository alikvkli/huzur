import SwiftUI
import UIKit
import VakitKit

/// Grup ekranı: sıradaki cüz ve kim ne okuyor (spec 022, onaylı taslak).
struct HatimGroupView: View {
    let model: AppModel
    let groupID: String

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 52

    @State private var sheet: Sheet?
    @State private var reading: JuzReading?
    @State private var toast: Toast?
    @State private var byJuz = false
    @State private var isBusy = false
    @State private var error: HatimGroupError?
    @State private var lastTap = Date.distantPast

    private enum Sheet: Identifiable {
        case choose(HatimGroup.Member?), member(String), invite, info, term, newRound
        var id: String {
            switch self {
            case .choose(let member): "choose-" + (member?.id ?? "")
            case .member(let id): "member-" + id
            case .invite: "invite"
            case .info: "info"
            case .term: "term"
            case .newRound: "round"
            }
        }
    }

    private struct Toast: Identifiable {
        let id = UUID()
        let text: String
        let undo: (@MainActor () async -> Void)?
    }

    private var groups: HatimGroupModel { model.hatimGroups }
    private var isOffline: Bool { groups.offline.contains(groupID) }
    private var atmosphere: Atmosphere { .forPrayer(model.currentPrayer?.prayer, colorScheme: scheme) }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let today = DayKey(date: AppClock.adjust(context.date), timeZone: model.activeTimeZone)
            if let group = groups.group(groupID) {
                content(group, today: today)
            } else {
                // Silinmiş ya da çıkarılmış; kök, ekranı kapatır ve uyarıyı gösterir.
                Color.clear
            }
        }
        .foregroundStyle(atmosphere.ink)
        .atmosphereBackground(atmosphere)
        .tint(atmosphere.accent)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarColorScheme(scheme, for: .navigationBar)
        .task(id: scenePhase == .background ? nil : groupID) {
            // Ekran açık ve uygulama öndeyken güncel tutulur (HG-FR-062).
            if scenePhase != .background { await groups.watch(groupID) }
        }
        .task(id: toast?.id) {
            // VoiceOver kullanıcısı düğmeye yetişsin diye süre işletilmez.
            guard toast != nil, !UIAccessibility.isVoiceOverRunning else { return }
            try? await Task.sleep(for: .seconds(6))
            if !Task.isCancelled { toast = nil }
        }
        .onDisappear { toast = nil }
        .juzReader($reading, edition: model.quranEdition, atmosphere: atmosphere)
        .onChange(of: groups.lostJuz[groupID], initial: true) { _, lost in
            guard let lost, !lost.isEmpty else { return }
            let list = lost.hatimList
            show(PanelText.string("\(list). cüz artık sizde değil", arguments: [.text(list)]))
            groups.lostJuz[groupID] = nil
        }
        .closesOnExternalOpen { sheet = nil }
        .sheet(item: $sheet) { item in
            sheetContent(item).replaySuspended()
        }
        .alert(error?.message ?? "", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button(PanelText.string("Tamam"), role: .cancel) {}
        }
        .replaySuspended()
    }

    // MARK: - İçerik

    private func content(_ group: HatimGroup, today: DayKey) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if group.isComplete { completed(group) } else { hero(group, today: today) }
                if group.isFounder, !group.isComplete, group.isExpired(on: today, calendar: model.ramadanMode.calendar) {
                    expiredActions
                }
                people(group)
                if !group.isComplete { share(group).padding(.top, 12) }
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: group)
        }
        .refreshable { await groups.refresh(groupID) }
        .sensoryFeedback(.success, trigger: group.readCount) { old, new in new > old }
        .safeAreaInset(edge: .bottom) {
            if let toast {
                toastView(toast)
            }
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                Button { sheet = .info } label: {
                    VStack(spacing: 0) {
                        HStack(spacing: 4) {
                            Text(group.name).font(.headline).lineLimit(1)
                            Image(systemName: "chevron.forward")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(atmosphere.inkSecondary)
                        }
                        Text(subtitle(group, today: today))
                            .font(.caption)
                            .foregroundStyle(atmosphere.inkSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(group.name), \(subtitle(group, today: today))")
                .accessibilityHint(PanelText.string("Grup bilgisini açar"))
                .accessibilityIdentifier("hatimGroup.info")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { sheet = .invite } label: {
                    Label(PanelText.string("Davet et"), systemImage: "person.badge.plus")
                }
                .accessibilityIdentifier("hatimGroup.invite")
            }
        }
    }

    private func subtitle(_ group: HatimGroup, today: DayKey) -> String {
        if isOffline, let date = groups.entry(groupID)?.fetchedAt {
            // Bugün değilse saat yanıltır; gün yazılır.
            let day = DayKey(date: date, timeZone: model.activeTimeZone)
            let time = day == today
                ? PrayerTimeFormat.clockString(for: date, timeZone: model.activeTimeZone)
                : day.hatimDate(model.activeTimeZone, template: "dMMMM")
            return PanelText.string("Bağlantı yok · Son güncelleme \(time)", arguments: [.text(time)])
        }
        let count = group.members.count
        return group.termText(today: today, model: model) + " · " + PanelText.string("\(count) üye", arguments: [.integer(count)])
    }

    private func hero(_ group: HatimGroup, today: DayKey) -> some View {
        let mine = group.unread(of: group.me)
        let next = mine.first
        let isLarge = size.isAccessibilitySize
        let layout = isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16)) : AnyLayout(HStackLayout(spacing: 12))
        return VStack(alignment: .leading, spacing: 10) {
            layout {
                VStack(alignment: .leading, spacing: 4) {
                    if let next {
                        Text(PanelText.string("Sıradaki cüzünüz"))
                            .font(.subheadline).foregroundStyle(atmosphere.inkSecondary)
                        Text(PanelText.string("\(next). cüz", arguments: [.integer(next)]))
                            .font(.system(size: heroSize, weight: .light).monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .accessibilityIdentifier("hatimGroup.next")
                        Text(caption(group, next: next, others: Array(mine.dropFirst())))
                            .font(.subheadline).foregroundStyle(atmosphere.inkSecondary)
                    } else {
                        Text(group.juz(of: group.me).isEmpty ? PanelText.string("Cüzünüzü seçin") : PanelText.string("Cüzlerinizi okudunuz"))
                            .font(.title.weight(.semibold))
                            .accessibilityAddTraits(.isHeader)
                        let free = group.freeJuz.count
                        Text(free > 0 ? PanelText.string("\(free) cüz boş", arguments: [.integer(free)]) : PanelText.string("Bütün cüzler alındı"))
                            .font(.subheadline).foregroundStyle(atmosphere.inkSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                ring(group, next: next)
            }
            .frame(minHeight: 150)
            if let next {
                if let edition = model.quranEdition {
                    let done = Set(group.juz(of: group.me).filter(\.read).map(\.n))
                    ReadingCard(edition: edition, juz: next, atmosphere: atmosphere, showsJuz: false, isReading: reading != nil,
                                readIdentifier: "hatimGroup.read") {
                        reading = JuzReading(juz: next, completed: done) { read(next) }
                    } markRead: { read(next) }
                } else {
                    Button { read(next) } label: { Text(PanelText.string("Okudum")).hatimAction(atmosphere) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(PanelText.string("\(next). cüzü okudum", arguments: [.integer(next)]))
                        .accessibilityInputLabels([PanelText.string("Okudum")])
                        .accessibilityIdentifier("hatimGroup.read")
                }
            }
            if !group.freeJuz.isEmpty { chooseButton(group, hasNext: next != nil) }
            let waiting = groups.entry(groupID)?.pending.count ?? 0
            if waiting > 0, isOffline {
                Text(PanelText.string("\(waiting) işaret bağlantı gelince gönderilecek.", arguments: [.integer(waiting)]))
                    .font(.footnote).foregroundStyle(atmosphere.inkSecondary)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("hatimGroup.pending")
            }
        }
    }

    private func ring(_ group: HatimGroup, next: Int?) -> some View {
        JuzRing(juz: group.juz, next: next, size: 136, lineWidth: 9, atmosphere: atmosphere) {
            VStack(spacing: 0) {
                Text(verbatim: "\(group.readCount)").font(.system(size: 34, weight: .light).monospacedDigit())
                Text(PanelText.string("/ 30 okundu")).font(.system(size: 13)).foregroundStyle(atmosphere.inkSecondary)
            }
        }
        .accessibilityIdentifier("hatimGroup.ring")
    }

    private func caption(_ group: HatimGroup, next: Int, others: [Int]) -> String {
        if group.juz.first(where: { $0.n == next })?.given == true { return PanelText.string("Kurucu size verdi") }
        if !others.isEmpty {
            let list = others.hatimList
            return PanelText.string("Sonra \(list). cüz", arguments: [.text(list)])
        }
        return group.lastDayText(model: model) ?? PanelText.string("Süresiz")
    }

    private func completed(_ group: HatimGroup) -> some View {
        VStack(spacing: 8) {
            JuzRing(juz: group.juz, size: 216, lineWidth: 13, atmosphere: atmosphere) {
                Image(systemName: "checkmark").font(.system(size: 56, weight: .light)).foregroundStyle(atmosphere.accent)
            }
            .padding(.top, 12)
            .padding(.bottom, 12)
            Text(PanelText.string("Hatim tamamlandı"))
                .font(.title.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            let total = group.completedRounds
            Text(total > 1
                 ? PanelText.string("Grubunuzun tamamladığı \(total). hatim.", arguments: [.integer(total)])
                 : PanelText.string("30 cüz birlikte okundu."))
                .font(.subheadline).foregroundStyle(atmosphere.inkSecondary)
            if group.isFounder {
                Button { sheet = .newRound } label: { Text(PanelText.string("Yeni tur başlat")).hatimAction(atmosphere) }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("hatimGroup.newRound")
                    .padding(.top, 16)
            } else {
                Text(PanelText.string("Yeni turu kurucu başlatır."))
                    .font(.subheadline).foregroundStyle(atmosphere.inkSecondary)
            }
            share(group)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private var expiredActions: some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 24))
        return layout {
            Button(PanelText.string("Süreyi değiştir")) { sheet = .term }.frame(minHeight: 44)
            Button(PanelText.string("Yeni tur başlat")) { sheet = .newRound }.frame(minHeight: 44)
        }
        .font(.body.weight(.medium))
        .foregroundStyle(atmosphere.accent)
        .padding(.top, 8)
    }

    /// Boş cüzler ana işin önüne geçmez: okunacak cüz varken tek satır, yoksa düğmedir.
    private func chooseButton(_ group: HatimGroup, hasNext: Bool) -> some View {
        let free = group.freeJuz.count
        let isFirst = group.juz(of: group.me).isEmpty
        return VStack(spacing: 6) {
            Button { sheet = .choose(nil) } label: {
                if hasNext {
                    HStack(spacing: 8) {
                        Text(PanelText.string("\(free) cüz boş", arguments: [.integer(free)])).foregroundStyle(atmosphere.inkSecondary)
                        Spacer(minLength: 8)
                        Text(PanelText.string("Cüz seç")).fontWeight(.medium).foregroundStyle(atmosphere.accent)
                    }
                    .font(.subheadline)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                } else if isFirst {
                    Text(PanelText.string("Cüz seç")).hatimAction(atmosphere)
                } else {
                    Text(PanelText.string("Bir cüz daha al")).hatimSecondaryAction(atmosphere)
                }
            }
            .buttonStyle(.plain)
            .disabled(isOffline)
            .opacity(isOffline ? 0.4 : 1)
            .accessibilityIdentifier("hatimGroup.choose")
            if isOffline {
                Text(PanelText.string("Cüz almak için bağlantı gerekiyor."))
                    .font(.footnote).foregroundStyle(atmosphere.inkSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func people(_ group: HatimGroup) -> some View {
        let isLarge = size.isAccessibilitySize
        let header = isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout())
        let ordered = group.members.filter { $0.id == group.me } + group.members.filter { $0.id != group.me }
        let title = byJuz ? PanelText.string("Cüz sırasıyla")
            : (group.isComplete ? PanelText.string("Kim ne okudu") : PanelText.string("Kim ne okuyor"))
        return VStack(alignment: .leading, spacing: 0) {
            header {
                HatimGroupSectionTitle(title: title, atmosphere: atmosphere)
                if !isLarge { Spacer() }
                Button(byJuz ? PanelText.string("Kişiye göre") : PanelText.string("Cüz sırasıyla")) { byJuz.toggle() }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(atmosphere.accent)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("hatimGroup.order")
            }
            if byJuz {
                juzList(group)
            } else {
                ForEach(ordered) { memberRow($0, in: group) }
                let left = group.juz.filter { $0.memberId == nil && $0.read }
                if !left.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(PanelText.string("Ayrılan üye")).foregroundStyle(atmosphere.inkSecondary)
                        MemberJuzText(juz: left, atmosphere: atmosphere)
                    }
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(.top, 24)
    }

    private func memberRow(_ member: HatimGroup.Member, in group: HatimGroup) -> some View {
        let juz = group.juz(of: member.id)
        let role = member.id == group.me ? PanelText.string("Siz") : (member.id == group.founder ? PanelText.string("Kurucu") : nil)
        return Button { sheet = .member(member.id) } label: {
            VStack(spacing: 0) {
                Rectangle().fill(atmosphere.separator).frame(height: 0.5)
                HStack(spacing: 14) {
                    MemberMonogram(nickname: member.nickname, isMe: member.id == group.me, atmosphere: atmosphere)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(member.nickname).fontWeight(.medium)
                            if let role { Text(role).font(.footnote).foregroundStyle(atmosphere.inkSecondary) }
                        }
                        MemberJuzText(juz: juz, atmosphere: atmosphere)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(atmosphere.inkSecondary)
                }
                .padding(.vertical, 12)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel([member.nickname, role].compactMap { $0 }.joined(separator: ", "))
        .accessibilityValue(spoken(juz))
        .accessibilityIdentifier("hatimGroup.member.\(member.nickname)")
    }

    private func spoken(_ juz: [HatimGroup.Juz]) -> String {
        let read = juz.filter(\.read).map(\.n), unread = juz.filter { !$0.read }.map(\.n)
        if juz.isEmpty { return PanelText.string("Henüz cüz almadı") }
        var parts: [String] = []
        if !unread.isEmpty { parts.append(PanelText.string("Okuyacağı \(unread.hatimList). cüz", arguments: [.text(unread.hatimList)])) }
        if !read.isEmpty { parts.append(PanelText.string("Okuduğu \(read.hatimList). cüz", arguments: [.text(read.hatimList)])) }
        return parts.joined(separator: ". ")
    }

    private func juzList(_ group: HatimGroup) -> some View {
        let columns = size.isAccessibilitySize ? 1 : 2
        let rows = (group.juz.count + columns - 1) / columns
        return HStack(alignment: .top, spacing: 24) {
            ForEach(0..<columns, id: \.self) { column in
                VStack(spacing: 0) {
                    ForEach(group.juz.dropFirst(column * rows).prefix(rows)) { item in
                        let owner = item.memberId.flatMap(group.nickname(of:))
                            ?? (item.read ? PanelText.string("Ayrılan üye") : PanelText.string("Boş"))
                        HStack(spacing: 10) {
                            Text(verbatim: "\(item.n)").fontWeight(.semibold).monospacedDigit().frame(minWidth: 22, alignment: .leading)
                            Text(owner).lineLimit(1).foregroundStyle(item.isFree ? atmosphere.accent : atmosphere.ink)
                            Spacer(minLength: 0)
                            if item.read { Image(systemName: "checkmark").font(.caption2.bold()).foregroundStyle(atmosphere.accent) }
                        }
                        .font(.subheadline)
                        .frame(minHeight: 38)
                        .overlay(alignment: .bottom) { Rectangle().fill(atmosphere.separator).frame(height: 0.5) }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(spoken(item, owner: owner))
                    }
                }
            }
        }
    }

    private func spoken(_ item: HatimGroup.Juz, owner: String) -> String {
        let n = item.n
        if item.isFree { return PanelText.string("\(n). cüz, boş", arguments: [.integer(n)]) }
        return item.read
            ? PanelText.string("\(n). cüz, \(owner), okundu", arguments: [.integer(n), .text(owner)])
            : PanelText.string("\(n). cüz, \(owner) aldı, okunmadı", arguments: [.integer(n), .text(owner)])
    }

    private func share(_ group: HatimGroup) -> some View {
        ShareLink(item: group.shareText()) {
            Label(PanelText.string("Listeyi paylaş"), systemImage: "square.and.arrow.up")
                .fontWeight(.medium)
                .frame(minHeight: 44)
        }
        .foregroundStyle(atmosphere.accent)
        .accessibilityIdentifier("hatimGroup.share")
    }

    // MARK: - Geri al

    private func toastView(_ toast: Toast) -> some View {
        HStack {
            Text(toast.text).frame(maxWidth: .infinity, alignment: .leading)
            if let undo = toast.undo {
                Button(PanelText.string("Geri al")) {
                    self.toast = nil
                    Task { await undo() }
                }
                .fontWeight(.semibold)
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityIdentifier("hatimGroup.undo")
            }
        }
        .foregroundStyle(atmosphere.top)
        .padding(.leading, 20)
        .padding(.trailing, 14)
        .padding(.vertical, 5)
        .frame(minHeight: 54)
        .background(atmosphere.ink, in: RoundedRectangle(cornerRadius: 27))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .transition(.opacity)
    }

    // MARK: - Eylemler

    private func show(_ text: String, undo: (@MainActor () async -> Void)? = nil) {
        hatimAnnounce(text)
        withAnimation(reduceMotion ? nil : .default) { toast = Toast(text: text, undo: undo) }
    }

    /// Sıradaki cüz hemen değiştiği için hızlı ikinci dokunuş onu da işaretlemesin.
    private func read(_ n: Int) {
        guard Date.now.timeIntervalSince(lastTap) > 0.5 else { return }
        lastTap = .now
        sheet = nil
        groups.setRead(true, juz: n, in: groupID)
        show(PanelText.string("\(n). cüz okundu", arguments: [.integer(n)])) {
            groups.setRead(false, juz: n, in: groupID)
        }
    }

    private func claim(_ selection: Set<Int>, for member: HatimGroup.Member?) async -> HatimGroupError? {
        guard let round = groups.group(groupID)?.round else { return .gone }
        let juz = selection.sorted(), list = juz.hatimList
        toast = nil
        if let failure = await groups.perform(.claim(juz: juz, member: member?.id, round: round), in: groupID) { return failure }
        sheet = nil
        show(member.map { PanelText.string("\(list). cüz \($0.nickname) için ayrıldı", arguments: [.text(list), .text($0.nickname)]) }
             ?? PanelText.string("\(list). cüz sizde", arguments: [.text(list)])) {
            for n in juz {
                if let failure = await groups.perform(.release(juz: n, round: round), in: groupID) {
                    error = failure
                    break
                }
            }
        }
        return nil
    }

    private func release(_ n: Int, from owner: String) {
        guard let group = groups.group(groupID) else { return }
        run(.release(juz: n, round: group.round)) {
            show(PanelText.string("\(n). cüz boşa çıktı", arguments: [.integer(n)])) {
                error = await groups.perform(
                    .claim(juz: [n], member: owner == group.me ? nil : owner, round: group.round), in: groupID)
            }
        }
    }

    private func run(_ action: HatimGroupAction, then done: @escaping @MainActor () -> Void) {
        guard !isBusy else { return }
        isBusy = true
        toast = nil
        Task {
            let failure = await groups.perform(action, in: groupID)
            isBusy = false
            if let failure { error = failure } else { done() }
        }
    }

    // MARK: - Sayfalar

    @ViewBuilder
    private func sheetContent(_ item: Sheet) -> some View {
        if let group = groups.group(groupID) {
            switch item {
            case .choose(let recipient):
                HatimGroupJuzPicker(model: model, groupID: groupID, recipient: recipient, atmosphere: atmosphere) {
                    await claim($0, for: $1)
                }
            case .member(let id):
                HatimGroupMemberSheet(
                    model: model, group: group, memberID: id, isOffline: isOffline, atmosphere: atmosphere,
                    read: read,
                    unread: { n in
                        sheet = nil
                        groups.setRead(false, juz: n, in: groupID)
                    },
                    release: { n in
                        sheet = nil
                        release(n, from: id)
                    },
                    give: { sheet = .choose($0) }
                )
            case .invite:
                NavigationStack {
                    HatimGroupInviteView(model: model, group: group, isNew: false) { sheet = nil }
                }
            case .info:
                NavigationStack { HatimGroupInfoView(model: model, groupID: groupID) }
            case .term:
                NavigationStack { HatimGroupTermEditView(model: model, group: group) }
            case .newRound:
                NavigationStack { HatimGroupRoundView(model: model, group: group) }
            }
        }
    }
}
