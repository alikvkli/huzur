import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit
import VakitKit

/// Adın baş harfi. Renk kişiyi ayırt etmez; ad her zaman yanında yazar.
struct MemberMonogram: View {
    let nickname: String
    let isMe: Bool
    let atmosphere: Atmosphere
    @ScaledMetric(relativeTo: .body) private var scaled: CGFloat = 42

    var body: some View {
        let size = min(max(scaled, 42), 64)
        Text(verbatim: nickname.first.map { String($0).uppercased(with: Locale(identifier: "tr_TR")) } ?? "")
            .font(.system(size: size * 0.4, weight: .semibold))
            .foregroundStyle(isMe ? atmosphere.onAccent : atmosphere.ink)
            .frame(width: size, height: size)
            .background(isMe ? atmosphere.accent : atmosphere.ink.opacity(0.09), in: Circle())
            .accessibilityHidden(true)
    }
}

/// "✓ 1  ✓ 2  14  30": okunan cüz onay işaretli, okunacak cüz kalın.
struct MemberJuzText: View {
    let juz: [HatimGroup.Juz]
    let atmosphere: Atmosphere

    var body: some View {
        if juz.isEmpty {
            Text(PanelText.string("Henüz cüz almadı"))
                .font(.subheadline)
                .foregroundStyle(atmosphere.inkSecondary)
        } else {
            juz.reduce(Text(verbatim: "")) { result, item in
                let gap = item.n == juz.first?.n ? "" : "\u{2003}"
                let number = Text(verbatim: "\u{2060}\(item.n)")
                return item.read
                    ? Text("\(result)\(Text(verbatim: gap))\(Text(Image(systemName: "checkmark")).font(.caption2.bold()).foregroundStyle(atmosphere.accent))\(Text(verbatim: "\u{00A0}"))\(number.foregroundStyle(atmosphere.inkSecondary))")
                    : Text("\(result)\(Text(verbatim: gap))\(number.fontWeight(.semibold).foregroundStyle(atmosphere.ink))")
            }
            .font(.subheadline.monospacedDigit())
        }
    }
}

struct HatimGroupSectionTitle: View {
    let title: String
    let atmosphere: Atmosphere

    var body: some View {
        Text(title)
            .font(.title3.weight(.semibold))
            .foregroundStyle(atmosphere.ink)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Sayfanın altında duran ana düğme; içerik altından kayar.
struct HatimGroupFooter<Content: View>: View {
    let atmosphere: Atmosphere
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 4) { content }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity)
            .background(atmosphere.bottom.opacity(0.94))
    }
}

/// Rıza kutusu boş gelir; aydınlatma metni yanındadır (HG-NFR-002).
struct HatimGroupConsent: View {
    @Binding var isAccepted: Bool
    let atmosphere: Atmosphere
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { isAccepted.toggle() } label: {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: isAccepted ? "checkmark.square.fill" : "square")
                        .font(.title2)
                        .foregroundStyle(isAccepted ? atmosphere.accent : atmosphere.inkSecondary)
                    Text(PanelText.string("Adımın ve cüzlerimin sunucuda tutulmasına ve grup üyelerine gösterilmesine açık rıza veriyorum."))
                        .font(.subheadline)
                        .foregroundStyle(atmosphere.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isToggle)
            .accessibilityValue(isAccepted ? PanelText.string("İşaretli") : PanelText.string("İşaretli değil"))
            .accessibilityIdentifier("hatimGroup.consent")
            Button(PanelText.string("Aydınlatma metni")) {
                if let url = URL(string: "https://app.huzur.cloudkit.com.tr/gizlilik/#hatim-grubu") { openURL(url) }
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(atmosphere.accent)
            .frame(minHeight: 44)
            .padding(.leading, 36)
        }
    }
}

struct HatimGroupNicknameField: View {
    @Binding var nickname: String
    let atmosphere: Atmosphere

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(PanelText.string("Grupta görünecek adınız"))
                .font(.subheadline)
                .foregroundStyle(atmosphere.inkSecondary)
                .accessibilityHidden(true)
            TextField("", text: $nickname, prompt: Text(PanelText.string("Adınız")).foregroundStyle(atmosphere.inkSecondary))
                .font(.title3)
                .foregroundStyle(atmosphere.ink)
                .textContentType(.givenName)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .frame(minHeight: 48)
                .onChange(of: nickname) { _, value in
                    if value.count > HatimGroupText.nicknameLimit { nickname = String(value.prefix(HatimGroupText.nicknameLimit)) }
                }
                .accessibilityLabel(PanelText.string("Grupta görünecek adınız"))
                .accessibilityIdentifier("hatimGroup.nickname")
            Divider().overlay(atmosphere.separator)
            Text(PanelText.string("Gerçek adınız olması gerekmez."))
                .font(.footnote)
                .foregroundStyle(atmosphere.inkSecondary)
                .padding(.top, 4)
        }
        .replayMasked()
    }
}

/// Ad, süre, karekod ve kod. Paylaşılan görsel değil, ekrandaki davettir.
struct HatimGroupInviteCard: View {
    let group: HatimGroup
    let term: String
    let atmosphere: Atmosphere

    var body: some View {
        VStack(spacing: 4) {
            Text(PanelText.string("Hatim grubu daveti")).font(.subheadline).foregroundStyle(atmosphere.inkSecondary)
            Text(group.name).font(.title.weight(.semibold)).multilineTextAlignment(.center)
            Text(term).font(.subheadline).foregroundStyle(atmosphere.inkSecondary)
            if let image = QRCode.image(for: HatimGroupInvite.url(code: group.code).absoluteString) {
                Image(uiImage: image)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 150, height: 150)
                    .padding(12)
                    .background(.white, in: RoundedRectangle(cornerRadius: 20))
                    .padding(.top, 16)
                    .accessibilityLabel(PanelText.string("Davet karekodu"))
            }
            Text(HatimGroupInvite.display(group.code))
                .font(.system(.title, design: .monospaced, weight: .semibold))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .textSelection(.enabled)
                .accessibilityLabel(group.code.map(String.init).joined(separator: " "))
                .accessibilityIdentifier("hatimGroup.code")
                .padding(.top, 12)
        }
        .foregroundStyle(atmosphere.ink)
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(atmosphere.ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 32))
        .replayMasked()
    }
}

enum QRCode {
    static func image(for text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage,
              let cg = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

extension HatimGroup {
    /// "Ramazan'ın 12. günü", "Son gün 25 Şubat" ya da "Süresiz".
    @MainActor
    func termText(today: DayKey, model: AppModel) -> String {
        let calendar = model.ramadanMode.calendar
        if isExpired(on: today, calendar: calendar) { return PanelText.string("Süre doldu") }
        if case .ramadan(let year) = term {
            let day = DayKey(calendar.period(hijriYear: year).start).days(to: today) + 1
            if day >= 1 { return PanelText.string("Ramazan'ın \(day). günü", arguments: [.integer(day)]) }
        }
        return lastDayText(model: model) ?? PanelText.string("Süresiz")
    }

    @MainActor
    func lastDayText(model: AppModel) -> String? {
        lastDay(calendar: model.ramadanMode.calendar).map {
            let date = $0.hatimDate(model.activeTimeZone, template: "dMMMM")
            return PanelText.string("Son gün \(date)", arguments: [.text(date)])
        }
    }
}
