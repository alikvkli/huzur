import SwiftUI
import VakitKit

/// Grup kurma: tek sayfa, düğme hep altta. Kurulunca davet kartı aynı sayfada açılır.
struct HatimGroupCreateView: View {
    let model: AppModel
    let didCreate: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var name = ""
    @State private var nickname = ""
    @State private var choice: HatimGroupTermPicker.Choice?
    @State private var customEnd: DayKey?
    @FocusState private var nicknameIsFocused: Bool
    @State private var isBusy = false
    @State private var error: HatimGroupError?
    @State private var createdID: String?
    /// Yanıt kaybolursa aynı anahtarla yinelemek ikinci bir grup kurmaz (sözleşme §11.1).
    @State private var memberKey = HatimGroupInvite.makeMemberKey()

    private var atmosphere: Atmosphere { .forPrayer(model.currentPrayer?.prayer, colorScheme: scheme) }
    private var needsConsent: Bool { !model.hatimGroups.state.hasConsent }

    var body: some View {
        if let createdID, let group = model.hatimGroups.group(createdID) {
            HatimGroupInviteView(model: model, group: group, isNew: true) {
                dismiss()
                didCreate(createdID)
            }
        } else {
            form
        }
    }

    private var form: some View {
        TimelineView(.everyMinute) { context in
            let today = DayKey(date: AppClock.adjust(context.date), timeZone: model.activeTimeZone)
            let selected = choice ?? HatimGroupTermPicker.available(model: model, today: today).first ?? .week
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(PanelText.string("Grubun adı")).font(.subheadline).foregroundStyle(atmosphere.inkSecondary).accessibilityHidden(true)
                        TextField("", text: $name, prompt: Text(PanelText.string("Gruba bir isim verin")).foregroundStyle(atmosphere.inkSecondary.opacity(0.6)), axis: .vertical)
                            .font(.largeTitle.weight(.semibold))
                            .submitLabel(.next)
                            .onChange(of: name) { _, value in
                                let line = value.replacing("\n", with: "")
                                // Çok satırlı alanda "Sonraki" satır sonu yazar; klavyenin altındaki ad alanına geçilir.
                                if line != value { nicknameIsFocused = true }
                                if line != value || line.count > HatimGroupText.nameLimit { name = String(line.prefix(HatimGroupText.nameLimit)) }
                            }
                            .accessibilityLabel(PanelText.string("Grubun adı"))
                            .accessibilityIdentifier("hatimGroup.name")
                    }
                    .replayMasked()
                    HatimGroupTermPicker(model: model, today: today, atmosphere: atmosphere,
                                         choice: Binding(get: { selected }, set: { choice = $0 }), customEnd: $customEnd)
                    HatimGroupNicknameField(nickname: $nickname, isFocused: $nicknameIsFocused, atmosphere: atmosphere)
                    if typeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 8) { footer(today: today, choice: selected) }
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollDismissesKeyboard(.interactively)
            // Büyük yazıda altlık klavyeyle birlikte alanı kapatmasın diye içeriğin sonuna iner.
            .safeAreaInset(edge: .bottom) {
                if !typeSize.isAccessibilitySize {
                    HatimGroupFooter(atmosphere: atmosphere) { footer(today: today, choice: selected) }
                }
            }
        }
        .onAppear { if !model.hatimGroups.canAdd { error = .tooManyGroups } }
        .navigationTitle(PanelText.string("Grup kur"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(PanelText.string("İptal")) { dismiss() } } }
        .hatimGroupPage(atmosphere, scheme: scheme, error: $error)
        .interactiveDismissDisabled(isBusy)
    }

    @ViewBuilder
    private func footer(today: DayKey, choice: HatimGroupTermPicker.Choice) -> some View {
        let ready = !name.isBlank && !nickname.isBlank && !isBusy
        if needsConsent { HatimGroupConsent(atmosphere: atmosphere) }
        Button { create(today: today, choice: choice) } label: {
            Text(isBusy ? PanelText.string("Kuruluyor") : PanelText.string("Grubu kur")).hatimAction(atmosphere)
        }
        .buttonStyle(.plain)
        .disabled(!ready)
        .opacity(ready ? 1 : 0.4)
        .accessibilityIdentifier("hatimGroup.create")
    }

    private func create(today: DayKey, choice: HatimGroupTermPicker.Choice) {
        guard let cleanName = HatimGroupText.clean(name, limit: HatimGroupText.nameLimit) else { return error = .textRejected(field: "name") }
        guard let cleanNickname = HatimGroupText.clean(nickname, limit: HatimGroupText.nicknameLimit) else { return error = .textRejected(field: "nickname") }
        isBusy = true
        Task {
            do throws(HatimGroupError) {
                createdID = try await model.hatimGroups.create(
                    memberKey: memberKey, name: cleanName, nickname: cleanNickname, startsOn: today,
                    term: HatimGroupTermPicker.term(choice, customEnd: customEnd, today: today, model: model))
            } catch {
                self.error = error
            }
            isBusy = false
        }
    }
}

/// Davet kartı; yeni kurulan grupta bir sonraki adımı da gösterir.
struct HatimGroupInviteView: View {
    let model: AppModel
    let group: HatimGroup
    let isNew: Bool
    let done: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let atmosphere = Atmosphere.forPrayer(model.currentPrayer?.prayer, colorScheme: scheme)
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                if isNew { Text(PanelText.string("Grubunuz hazır")).font(.largeTitle.weight(.semibold)).accessibilityAddTraits(.isHeader) }
                Text(PanelText.string("Okuyacak kişileri davet edin. Herkes cüzünü kendisi seçebilir."))
                    .foregroundStyle(atmosphere.inkSecondary)
                HatimGroupInviteCard(group: group, term: group.lastDayText(model: model) ?? PanelText.string("Süresiz"), atmosphere: atmosphere)
                    .padding(.top, 16)
            }
            .padding(24)
        }
        .safeAreaInset(edge: .bottom) {
            HatimGroupFooter(atmosphere: atmosphere) {
                ShareLink(item: HatimGroupInvite.url(code: group.code),
                          message: Text(PanelText.string("\(group.name) hatmine katılın. Davet kodu: \(HatimGroupInvite.display(group.code))",
                                                         arguments: [.text(group.name), .text(HatimGroupInvite.display(group.code))]))) {
                    Label(PanelText.string("Daveti gönder"), systemImage: "square.and.arrow.up").hatimAction(atmosphere)
                }
                .accessibilityIdentifier("hatimGroup.sendInvite")
                if isNew {
                    Button(PanelText.string("Cüzümü seç"), action: done)
                        .fontWeight(.medium)
                        .foregroundStyle(atmosphere.accent)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .accessibilityIdentifier("hatimGroup.chooseJuz")
                }
            }
        }
        .navigationTitle(isNew ? "" : PanelText.string("Davet et"))
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar { if !isNew { ToolbarItem(placement: .cancellationAction) { Button(PanelText.string("Kapat"), action: done) } } }
        .hatimGroupPage(atmosphere, scheme: scheme, error: .constant(nil))
    }
}

/// Yeni tur: üyeler kalır, cüzler boşalır (HG-FR-031).
struct HatimGroupRoundView: View {
    let model: AppModel
    let group: HatimGroup
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var choice: HatimGroupTermPicker.Choice?
    @State private var customEnd: DayKey?
    @State private var confirms = false
    @State private var isBusy = false
    @State private var error: HatimGroupError?

    var body: some View {
        let atmosphere = Atmosphere.forPrayer(model.currentPrayer?.prayer, colorScheme: scheme)
        TimelineView(.everyMinute) { context in
            let today = DayKey(date: AppClock.adjust(context.date), timeZone: model.activeTimeZone)
            let selected = choice ?? HatimGroupTermPicker.available(model: model, today: today).first ?? .week
            let missing = Hatim.juzCount - group.readCount
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text(PanelText.string("Üyeler kalır, 30 cüz yeniden boşalır.")).foregroundStyle(atmosphere.inkSecondary)
                    HatimGroupTermPicker(model: model, today: today, atmosphere: atmosphere,
                                         choice: Binding(get: { selected }, set: { choice = $0 }), customEnd: $customEnd)
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .safeAreaInset(edge: .bottom) {
                HatimGroupFooter(atmosphere: atmosphere) {
                    Button { if missing > 0 { confirms = true } else { start(today, selected) } } label: {
                        Text(PanelText.string("Yeni turu başlat")).hatimAction(atmosphere)
                    }
                    .buttonStyle(.plain)
                    .disabled(isBusy)
                    .accessibilityIdentifier("hatimGroup.startRound")
                }
            }
            .alert(PanelText.string("\(missing) cüz okunmadı", arguments: [.integer(missing)]), isPresented: $confirms) {
                Button(PanelText.string("Yeni turu başlat"), role: .destructive) { start(today, selected) }
                Button(PanelText.string("Vazgeç"), role: .cancel) {}
            } message: {
                Text(PanelText.string("Bu tur tamamlanmış sayılmaz ve dağılımı silinir."))
            }
        }
        .navigationTitle(PanelText.string("Yeni tur"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(PanelText.string("İptal")) { dismiss() } } }
        .hatimGroupPage(atmosphere, scheme: scheme, error: $error)
    }

    private func start(_ today: DayKey, _ choice: HatimGroupTermPicker.Choice) {
        isBusy = true
        Task {
            let term = HatimGroupTermPicker.term(choice, customEnd: customEnd, today: today, model: model)
            error = await model.hatimGroups.perform(.startRound(from: group.round, startsOn: today, term: term), in: group.id)
            isBusy = false
            if error == nil { dismiss() }
        }
    }
}

extension String {
    var isBlank: Bool { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

extension View {
    /// Grup sayfalarının ortak zemini ve hata uyarısı.
    func hatimGroupPage(_ atmosphere: Atmosphere, scheme: ColorScheme, error: Binding<HatimGroupError?>) -> some View {
        foregroundStyle(atmosphere.ink)
            .tint(atmosphere.accent)
            .atmosphereBackground(atmosphere)
            .toolbarColorScheme(scheme, for: .navigationBar)
            .alert(error.wrappedValue?.message ?? "", isPresented: Binding(get: { error.wrappedValue != nil }, set: { if !$0 { error.wrappedValue = nil } })) {
                Button(PanelText.string("Tamam"), role: .cancel) {}
            }
            .replaySuspended()
    }
}
