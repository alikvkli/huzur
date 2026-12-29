import SwiftUI
import VakitKit

/// Günün içeriğinin tamamı: ayet yerinde ya da hadisin açıklaması, en sonda kaynağı. (GD-FR-002)
struct DailyDetailView: View {
    let item: DailyItem
    let detail: DailyDetail
    let model: AppModel
    let atmosphere: Atmosphere

    @Environment(\.dismiss) private var dismiss
    @ScaledMetric(relativeTo: .title) private var heroSize: CGFloat = 34
    @ScaledMetric(relativeTo: .title) private var longSize: CGFloat = 26
    @ScaledMetric(relativeTo: .title) private var verseSize: CGFloat = 22

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    let verses = quotedVerses
                    if verses.isEmpty { quotation } else { hero(verses) }

                    let others = detail.passage.filter { !verses.contains($0) }
                    if !others.isEmpty {
                        card(verses.isEmpty ? nil : PanelText.string("Öncesi ve sonrası")) {
                            ForEach(others, id: \.self) { verse in
                                if verse != others.first { Divider() }
                                ArabicTextView(text: ArabicText.verse(verse.arabic, ayah: verse.ayah), size: verseSize)
                                numbered(verse.ayah, verse.text)
                            }
                        }
                    }
                    if let explanation = detail.explanation {
                        card(PanelText.string("Açıklama")) { FoldedText(text: explanation, atmosphere: atmosphere) }
                    }
                    if !detail.lessons.isEmpty {
                        card(PanelText.string("Öğrettikleri")) {
                            ForEach(Array(detail.lessons.enumerated()), id: \.offset) { numbered($0.offset + 1, $0.element) }
                        }
                    }
                    if let fullText = detail.fullText, fullText != item.text {
                        card(item.kind == .hadis ? PanelText.string("Rivayetin tamamı") : nil) {
                            FoldedText(text: fullText, atmosphere: atmosphere)
                        }
                    }

                    Text(PanelText.string("Kaynak: \(detail.credit.label)", arguments: [.text(detail.credit.label)]))
                        .font(.footnote)
                        .foregroundStyle(atmosphere.inkSecondary)
                        .accessibilityIdentifier("daily.detail.credit")
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(22)
            }
            .foregroundStyle(atmosphere.ink)
            .background(atmosphere.top.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) { actions }
            .navigationTitle(item.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.medium))
                            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                            .foregroundStyle(atmosphere.ink)
                            .frame(width: 44, height: 44)
                            .contentShape(Circle())
                    }
                    .toolbarGlassIconButton()
                    .accessibilityLabel(PanelText.string("Kapat"))
                    .accessibilityIdentifier("daily.detail.close")
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    /// Kartın alıntıladığı ayetler: "İnşirâh 94:5" ya da "Bakara 2:255-257".
    private var quotedVerses: [DailyDetail.Verse] {
        guard let match = item.reference.firstMatch(of: #/(\d+):(\d+)(?:\s*[-–]\s*(\d+))?/#),
              let sura = Int(match.1), let from = Int(match.2) else { return [] }
        let to = match.3.flatMap { Int($0) } ?? from
        return detail.passage.filter { $0.sura == sura && $0.ayah >= from && $0.ayah <= to }
    }

    /// Meal kaynaktan gelir; kartın kısaltılmış metni ayrıca yazılmaz.
    private func hero(_ verses: [DailyDetail.Verse]) -> some View {
        let isShort = verses.reduce(0) { $0 + $1.arabic.unicodeScalars.count } < 120
        return VStack(spacing: 12) {
            ForEach(verses, id: \.self) { verse in
                ArabicTextView(
                    text: verses.count == 1 ? ArabicText.forDisplay(verse.arabic) : ArabicText.verse(verse.arabic, ayah: verse.ayah),
                    size: isShort ? heroSize : longSize, isCentered: true
                )
                Text(verbatim: verse.text)
                    .font(isShort ? .title2 : .body)
                    .lineSpacing(4)
                    .multilineTextAlignment(.center)
            }
            Text(item.reference).font(VakitFont.reference).foregroundStyle(atmosphere.inkSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var quotation: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(item.text).font(.title2).lineSpacing(4)
            HStack(spacing: 10) {
                Text(item.reference).font(VakitFont.reference).foregroundStyle(atmosphere.inkSecondary)
                if let grade = detail.grade {
                    Text(verbatim: grade)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(atmosphere.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(atmosphere.accent.opacity(0.14), in: Capsule())
                }
            }
        }
    }

    private func card(_ title: String?, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(atmosphere.accent)
                    .accessibilityAddTraits(.isHeader)
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(atmosphere.ink.opacity(0.045), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func numbered(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(verbatim: String(number)).fontWeight(.semibold).foregroundStyle(atmosphere.accent)
            Text(verbatim: text).lineSpacing(4)
        }
        .font(.body)
    }

    private var actions: some View {
        HStack(spacing: 10) {
            if model.remote.flags.favorites {
                let isFavorite = DailyFavoritesStore.contains(item, in: model.dailyFavorites)
                Button { model.setFavorite(item, isFavorite: !isFavorite) } label: {
                    action(PanelText.string("Kaydet"), isFavorite ? "bookmark.fill" : "bookmark")
                }
                .buttonStyle(.plain)
                .glassCapsule()
                .accessibilityLabel(PanelText.string(
                    isFavorite ? "Favorilerden çıkar, \(item.reference)" : "Favorilere ekle, \(item.reference)",
                    arguments: [.text(item.reference)]
                ))
                .accessibilityAddTraits(isFavorite ? .isSelected : [])
                .accessibilityIdentifier("daily.detail.favorite")
            }
            ShareLink(item: item.shareText) { action(PanelText.string("Paylaş"), "square.and.arrow.up") }
                .buttonStyle(.plain)
                .glassCapsule()
                .accessibilityLabel(PanelText.string("Metni paylaş, \(item.reference)", arguments: [.text(item.reference)]))
                .accessibilityIdentifier("daily.detail.share")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(atmosphere.top.ignoresSafeArea())
    }

    private func action(_ title: String, _ systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.body.weight(.medium))
            .foregroundStyle(atmosphere.ink)
            .frame(maxWidth: .infinity, minHeight: 50)
            .contentShape(Capsule())
    }
}

/// Uzun metin kısaltılmış açılır; öğrettikleri el altında kalır.
private struct FoldedText: View {
    let text: String
    let atmosphere: Atmosphere
    @State private var isOpen = false

    var body: some View {
        let isFolded = !isOpen && text.count > 280
        Text(verbatim: text).font(.body).lineSpacing(4).lineLimit(isFolded ? 6 : nil)
        if isFolded {
            Button { isOpen = true } label: {
                Text(PanelText.string("Devamını göster"))
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(atmosphere.accent)
        }
    }
}
