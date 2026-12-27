import SwiftUI
import VakitKit

/// Davet, ad, süre, kullanıcının kendi adı ve gruptan çıkış. Üye işlemleri kişi sayfasındadır.
struct HatimGroupInfoView: View {
    let model: AppModel
    let groupID: String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var edited: Field?
    @State private var text = ""
    @State private var editsTerm = false
    @State private var confirmsCode = false
    @State private var confirmsExit = false
    @State private var reports = false
    @State private var reported = false
    @State private var isBusy = false
    @State private var error: HatimGroupError?

    private enum Field { case name, nickname }
    private var atmosphere: Atmosphere { .forPrayer(model.currentPrayer?.prayer, colorScheme: scheme) }

    var body: some View {
        Group {
            if let group = model.hatimGroups.group(groupID) { list(group) }
        }
        .navigationTitle(PanelText.string("Grup bilgisi"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(PanelText.string("Kapat")) { dismiss() } } }
        .disabled(isBusy)
        .hatimGroupPage(atmosphere, scheme: scheme, error: $error)
    }

    private func list(_ group: HatimGroup) -> some View {
        // Kurucu, başkası varken ayrılamaz; tek kişiyse ayrılmak grubu siler (HG-FR-041).
        let deletes = group.isFounder
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 18) {
                    JuzRing(juz: group.juz, size: 76, lineWidth: 6, atmosphere: atmosphere) {
                        Text(verbatim: "\(group.readCount)").font(.system(size: 20, weight: .medium).monospacedDigit())
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(group.name).font(.title2.weight(.semibold))
                        let round = group.round
                        Text(PanelText.string("\(round). tur", arguments: [.integer(round)]))
                            .font(.subheadline).foregroundStyle(atmosphere.inkSecondary)
                    }
                }
                section(PanelText.string("Davet")) {
                    value(PanelText.string("Davet kodu"), HatimGroupInvite.display(group.code))
                    if group.isFounder { button(PanelText.string("Kodu yenile")) { confirmsCode = true } }
                }
                section(PanelText.string("Hatim")) {
                    if group.isFounder {
                        button(PanelText.string("Grubun adı"), group.name) { edit(.name, group.name) }
                        button(PanelText.string("Süre"), group.lastDayText(model: model) ?? PanelText.string("Süresiz")) { editsTerm = true }
                    } else {
                        value(PanelText.string("Süre"), group.lastDayText(model: model) ?? PanelText.string("Süresiz"))
                    }
                }
                section(PanelText.string("Siz")) {
                    let nickname = group.nickname(of: group.me) ?? ""
                    button(PanelText.string("Adınız"), nickname) { edit(.nickname, nickname) }
                    button(reported ? PanelText.string("Bildiriminiz alındı") : PanelText.string("Grubu bildir")) { reports = true }.disabled(reported)
                    Button(deletes ? PanelText.string("Grubu sil") : PanelText.string("Gruptan ayrıl"), role: .destructive) { confirmsExit = true }
                        .foregroundStyle(atmosphere.destructive)
                        .frame(minHeight: 52)
                        .accessibilityIdentifier("hatimGroup.exit")
                }
                if group.isFounder, group.members.count > 1 {
                    Text(PanelText.string("Grubu silmeden ayrılmak için önce bir üyenin sayfasından kuruculuğu devredin."))
                        .font(.footnote).foregroundStyle(atmosphere.inkSecondary)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .alert(edited == .name ? PanelText.string("Grubun adı") : PanelText.string("Adınız"),
               isPresented: Binding(get: { edited != nil }, set: { if !$0 { edited = nil } })) {
            TextField("", text: $text)
            Button(PanelText.string("Vazgeç"), role: .cancel) {}
            Button(PanelText.string("Kaydet"), action: saveText)
        }
        .alert(PanelText.string("Davet kodu yenilensin mi?"), isPresented: $confirmsCode) {
            Button(PanelText.string("Yenile")) { run(.renewCode) }
            Button(PanelText.string("Vazgeç"), role: .cancel) {}
        } message: {
            Text(PanelText.string("Eski kod ve gönderdiğiniz bağlantılar artık çalışmaz. Üyeler etkilenmez."))
        }
        .alert(deletes ? PanelText.string("Grup silinsin mi?") : PanelText.string("Gruptan ayrılınsın mı?"), isPresented: $confirmsExit) {
            Button(deletes ? PanelText.string("Grubu sil") : PanelText.string("Ayrıl"), role: .destructive) { exit(deleting: deletes) }
            Button(PanelText.string("Vazgeç"), role: .cancel) {}
        } message: {
            Text(deletes
                 ? PanelText.string("Grup herkes için hemen silinir ve geri alınamaz.")
                 : PanelText.string("Adınız sunucudan silinir, okumadığınız cüzler boşa çıkar."))
        }
        .confirmationDialog(PanelText.string("Neyi bildirmek istiyorsunuz?"), isPresented: $reports, titleVisibility: .visible) {
            Button(PanelText.string("Grubun adı uygunsuz")) { report(.name) }
            Button(PanelText.string("Bir üyenin adı uygunsuz")) { report(.nickname) }
            Button(PanelText.string("Başka bir sorun")) { report(.other) }
            Button(PanelText.string("Vazgeç"), role: .cancel) {}
        } message: {
            Text(PanelText.string("Yönetici grubun adını ve üye adlarını görür, cüzleri görmez."))
        }
        .sheet(isPresented: $editsTerm) {
            NavigationStack { HatimGroupTermEditView(model: model, group: group) }.replaySuspended()
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HatimGroupSectionTitle(title: title, atmosphere: atmosphere).padding(.top, 28).padding(.bottom, 6)
            content()
        }
    }

    private func value(_ title: String, _ value: String) -> some View {
        row { LabeledContent(title) { Text(value).foregroundStyle(atmosphere.inkSecondary).textSelection(.enabled) } }
    }

    private func button(_ title: String, _ value: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            row {
                HStack {
                    if let value {
                        LabeledContent(title) { Text(value).foregroundStyle(atmosphere.inkSecondary) }
                        Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(atmosphere.inkSecondary)
                    } else {
                        Text(title).foregroundStyle(atmosphere.accent)
                        Spacer()
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func row(@ViewBuilder content: () -> some View) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(atmosphere.separator).frame(height: 0.5)
            content().padding(.vertical, 8).frame(minHeight: 52)
        }
    }

    private func edit(_ field: Field, _ value: String) {
        text = value
        edited = field
    }

    private func saveText() {
        let isName = edited == .name
        guard let clean = HatimGroupText.clean(text, limit: isName ? HatimGroupText.nameLimit : HatimGroupText.nicknameLimit) else {
            error = .textRejected(field: isName ? "name" : "nickname")
            return
        }
        run(isName ? .edit(name: clean, term: nil) : .rename(clean))
    }

    private func run(_ action: HatimGroupAction) {
        isBusy = true
        Task {
            error = await model.hatimGroups.perform(action, in: groupID)
            isBusy = false
        }
    }

    private func report(_ reason: HatimGroupReportReason) {
        Task {
            error = await model.hatimGroups.report(reason, in: groupID)
            reported = error == nil
        }
    }

    private func exit(deleting: Bool) {
        isBusy = true
        Task {
            error = await model.hatimGroups.leave(groupID, deleting: deleting)
            isBusy = false
            if error == nil { dismiss() }
        }
    }
}

/// Süren turun bitişini değiştirir; işaretler korunur (HG-FR-032).
struct HatimGroupTermEditView: View {
    let model: AppModel
    let group: HatimGroup
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var choice = HatimGroupTermPicker.Choice.custom
    @State private var customEnd: DayKey?
    @State private var isBusy = false
    @State private var error: HatimGroupError?

    var body: some View {
        let atmosphere = Atmosphere.forPrayer(model.currentPrayer?.prayer, colorScheme: scheme)
        TimelineView(.everyMinute) { context in
            let today = DayKey(date: AppClock.adjust(context.date), timeZone: model.activeTimeZone)
            ScrollView {
                HatimGroupTermPicker(model: model, today: today, atmosphere: atmosphere, choice: $choice, customEnd: $customEnd)
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .safeAreaInset(edge: .bottom) {
                HatimGroupFooter(atmosphere: atmosphere) {
                    Button {
                        isBusy = true
                        Task {
                            let term = HatimGroupTermPicker.term(choice, customEnd: customEnd, today: today, model: model)
                            error = await model.hatimGroups.perform(.edit(name: nil, term: term), in: group.id)
                            isBusy = false
                            if error == nil { dismiss() }
                        }
                    } label: { Text(PanelText.string("Kaydet")).hatimAction(atmosphere) }
                    .buttonStyle(.plain)
                    .disabled(isBusy)
                }
            }
        }
        .onAppear { if case .until(let end) = group.term { customEnd = end } else if case .open = group.term { choice = .open } }
        .navigationTitle(PanelText.string("Süreyi değiştir"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(PanelText.string("İptal")) { dismiss() } } }
        .hatimGroupPage(atmosphere, scheme: scheme, error: $error)
    }
}
