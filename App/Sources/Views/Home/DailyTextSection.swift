import HuzurKit
import SwiftUI

struct DailyTextSection: View {
    let heading: LocalizedStringKey
    let item: DailyItem
    let model: AppModel
    let atmosphere: Atmosphere

    init(_ heading: LocalizedStringKey, item: DailyItem, model: AppModel, atmosphere: Atmosphere) {
        self.heading = heading
        self.item = item
        self.model = model
        self.atmosphere = atmosphere
    }

    private var isFavorite: Bool {
        DailyFavoritesStore.contains(item, in: model.dailyFavorites)
    }

    private var favoriteTitle: LocalizedStringKey {
        isFavorite ? "Favorilerden çıkar" : "Favorilere ekle"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(heading)
                .font(HuzurFont.sectionLabel)
                .foregroundStyle(atmosphere.inkSecondary)
                .accessibilityAddTraits(.isHeader)

            DailyQuotation(item: item, ink: atmosphere.ink, secondaryInk: atmosphere.inkSecondary)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) {
                    actions
                }
                .fixedSize(horizontal: true, vertical: false)

                VStack(alignment: .leading, spacing: 0) {
                    actions
                }
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(atmosphere.ink)
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var actions: some View {
        Button {
            model.setFavorite(item, isFavorite: !isFavorite)
        } label: {
            actionLabel(favoriteTitle)
        }
        .accessibilityLabel(isFavorite
            ? "Favorilerden çıkar, \(item.reference)"
            : "Favorilere ekle, \(item.reference)")

        ShareLink(item: item.shareText) {
            actionLabel("Metni paylaş")
        }
        .accessibilityLabel("Metni paylaş, \(item.reference)")

        ShareLink(item: DailyShareCard(item: item), preview: SharePreview(item.reference)) {
            actionLabel("Görseli paylaş")
        }
        .accessibilityLabel("Görseli paylaş, \(item.reference)")
    }

    private func actionLabel(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
    }
}

struct DailyQuotation: View {
    let item: DailyItem
    let ink: Color
    let secondaryInk: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(item.text)
                .font(HuzurFont.verse)
                .foregroundStyle(ink)
                .lineSpacing(4)

            Text(item.reference)
                .font(HuzurFont.reference)
                .foregroundStyle(secondaryInk)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}
