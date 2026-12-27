import SwiftUI
import VakitKit

/// Bağlantı ya da kodla katılma. Katılmadan önce üye adları görünmez (HG-FR-005).
struct HatimGroupJoinView: View {
    let model: AppModel
    /// Bağlantıyla gelindiyse dolu; yoksa önce kod sorulur.
    var initialCode: String?
    let didJoin: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var input = ""
    @State private var code: String?
    @State private var preview: HatimGroupPreview?
    @State private var nickname = ""
    @FocusState private var nicknameIsFocused: Bool
    @State private var isBusy = false
    @State private var error: HatimGroupError?
    @State private var memberKey = HatimGroupInvite.makeMemberKey()

    private var atmosphere: Atmosphere { .forPrayer(model.currentPrayer?.prayer, colorScheme: scheme) }
    private var needsConsent: Bool { !model.hatimGroups.state.hasConsent }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let preview { joinForm(preview) } else if initialCode != nil, isBusy { loading } else { codeForm }
                if typeSize.isAccessibilitySize { VStack(alignment: .leading, spacing: 8) { footer }.padding(.top, 24) }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        // Büyük yazıda altlık klavyeyle birlikte alanı kapatmasın diye içeriğin sonuna iner.
        .safeAreaInset(edge: .bottom) {
            if !typeSize.isAccessibilitySize { HatimGroupFooter(atmosphere: atmosphere) { footer } }
        }
        .navigationTitle(preview == nil ? PanelText.string("Gruba katıl") : "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(PanelText.string("İptal")) { dismiss() } } }
        .hatimGroupPage(atmosphere, scheme: scheme, error: $error)
        .interactiveDismissDisabled(isBusy)
        .task {
            guard let initialCode, preview == nil else { return }
            input = HatimGroupInvite.display(initialCode)
            // Rıza yalnızca katılırken gerekir; önizleme kullanıcı hakkında veri taşımaz.
            await load(initialCode)
        }
    }

    private var loading: some View {
        ProgressView(PanelText.string("Davet açılıyor")).frame(maxWidth: .infinity, minHeight: 200)
    }

    private var codeForm: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(PanelText.string("Davet kodunu girin")).font(.title.weight(.semibold)).accessibilityAddTraits(.isHeader)
            Text(PanelText.string("Kod, size gönderilen davet bağlantısında yazar.")).foregroundStyle(atmosphere.inkSecondary)
            TextField("", text: $input, prompt: Text(verbatim: "ABCD 2345").foregroundStyle(atmosphere.inkSecondary))
                .font(.system(.title, design: .monospaced, weight: .semibold))
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .keyboardType(.asciiCapable)
                .submitLabel(.go)
                .onSubmit(next)
                .frame(minHeight: 60)
                .accessibilityLabel(PanelText.string("Davet kodu"))
                .accessibilityIdentifier("hatimGroup.codeField")
                .padding(.top, 20)
            Divider().overlay(atmosphere.separator)
        }
        .padding(.top, 12)
        .replayMasked()
    }

    private func joinForm(_ preview: HatimGroupPreview) -> some View {
        let count = preview.memberCount
        return VStack(alignment: .leading, spacing: 0) {
            Text(PanelText.string("Bir hatme davetlisiniz")).font(.subheadline).foregroundStyle(atmosphere.inkSecondary)
            Text(preview.name).font(.system(.largeTitle, weight: .light)).accessibilityAddTraits(.isHeader)
            Text(term(preview) + " · " + PanelText.string("\(count) üye", arguments: [.integer(count)]))
                .font(.subheadline).foregroundStyle(atmosphere.inkSecondary)
                .padding(.top, 4)
            HatimGroupNicknameField(nickname: $nickname, isFocused: $nicknameIsFocused, atmosphere: atmosphere).padding(.top, 44)
        }
        .padding(.top, 12)
        .replayMasked()
    }

    private func term(_ preview: HatimGroupPreview) -> String {
        let end: DayKey
        switch preview.term {
        case .open: return PanelText.string("Süresiz")
        case .until(let day): end = day
        case .ramadan(let year): end = DayKey(model.ramadanMode.calendar.period(hijriYear: year).end)
        }
        let date = end.hatimDate(model.activeTimeZone, template: "dMMMM")
        return PanelText.string("Son gün \(date)", arguments: [.text(date)])
    }

    @ViewBuilder
    private var footer: some View {
        if preview != nil {
            let ready = !nickname.isBlank && !isBusy
            if needsConsent { HatimGroupConsent(atmosphere: atmosphere) }
            Button(action: join) { Text(isBusy ? PanelText.string("Katılıyorsunuz") : PanelText.string("Gruba katıl")).hatimAction(atmosphere) }
                .buttonStyle(.plain)
                .disabled(!ready)
                .opacity(ready ? 1 : 0.4)
                .accessibilityIdentifier("hatimGroup.join")
        } else {
            let ready = HatimGroupInvite.normalize(input) != nil && !isBusy
            Button(action: next) { Text(PanelText.string("Devam et")).hatimAction(atmosphere) }
                .buttonStyle(.plain)
                .disabled(!ready)
                .opacity(ready ? 1 : 0.4)
                .accessibilityIdentifier("hatimGroup.codeNext")
        }
    }

    private func next() {
        guard !isBusy, let code = HatimGroupInvite.normalize(input) else { return }
        Task { await load(code) }
    }

    private func load(_ code: String) async {
        // Zaten üyeyse ikinci kez katılmak yerine grubu açar.
        if let existing = model.hatimGroups.group(code: code) { return finish(existing.id) }
        guard model.hatimGroups.canAdd else { return error = .tooManyGroups }
        isBusy = true
        do {
            preview = try await model.hatimGroups.preview(code: code)
            self.code = code
        } catch {
            self.error = error
        }
        isBusy = false
    }

    private func join() {
        guard let code else { return }
        guard let clean = HatimGroupText.clean(nickname, limit: HatimGroupText.nicknameLimit) else { return error = .textRejected(field: "nickname") }
        isBusy = true
        Task {
            do throws(HatimGroupError) {
                finish(try await model.hatimGroups.join(memberKey: memberKey, code: code, nickname: clean))
            } catch {
                self.error = error
            }
            isBusy = false
        }
    }

    private func finish(_ id: String) {
        dismiss()
        didJoin(id)
    }
}
