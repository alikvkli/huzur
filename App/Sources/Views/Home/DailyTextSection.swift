import VakitKit
import SwiftUI

struct DailyTextSection: View {
    let heading: String
    let item: DailyItem
    let model: AppModel
    let atmosphere: Atmosphere
    let openFavorites: (() -> Void)?
    @State private var showingDetail = false

    init(
        _ heading: String,
        item: DailyItem,
        model: AppModel,
        atmosphere: Atmosphere,
        openFavorites: (() -> Void)? = nil
    ) {
        self.heading = heading
        self.item = item
        self.model = model
        self.atmosphere = atmosphere
        self.openFavorites = openFavorites
    }

    private var isFavorite: Bool {
        DailyFavoritesStore.contains(item, in: model.dailyFavorites)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    title
                    Spacer()
                    favoritesLink
                }
                VStack(alignment: .leading, spacing: 0) {
                    title
                    favoritesLink
                }
            }

            DailyQuotation(item: item, ink: atmosphere.ink, secondaryInk: atmosphere.inkSecondary, showsReference: false)

            if item.detail != nil {
                Button { showingDetail = true } label: {
                    Text(item.kind == .ayet ? PanelText.string("Ayeti oku") : PanelText.string("Açıklamayı oku"))
                        .font(.subheadline.weight(.medium))
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .foregroundStyle(atmosphere.accent)
                .buttonStyle(.plain)
                .accessibilityIdentifier("daily.\(item.kind.rawValue).detail")
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    reference.fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 0)
                    actions
                }
                VStack(alignment: .leading, spacing: 8) {
                    reference
                    actions
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .sheet(isPresented: $showingDetail) {
            if let detail = item.detail {
                DailyDetailView(item: item, detail: detail, model: model, atmosphere: atmosphere)
            }
        }
    }

    private var title: some View {
        Text(heading)
            .font(VakitFont.sectionLabel)
            .foregroundStyle(atmosphere.inkSecondary)
            .accessibilityAddTraits(.isHeader)
    }

    private var reference: some View {
        Text(item.reference)
            .font(VakitFont.reference)
            .foregroundStyle(atmosphere.inkSecondary)
    }

    @ViewBuilder
    private var favoritesLink: some View {
        if model.remote.flags.favorites, let openFavorites {
            Button(action: openFavorites) {
                Text(PanelText.string("Favoriler"))
                    .font(.subheadline.weight(.medium))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .foregroundStyle(atmosphere.accent)
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.favorites")
        }
    }

    private var actions: some View {
        HStack(spacing: 8) {
            ShareLink(item: item.shareText) {
                actionIcon("square.and.arrow.up")
            }
            .glassIconButton()
            .accessibilityLabel(PanelText.string("Metni paylaş, \(item.reference)", arguments: [.text(item.reference)]))
            .accessibilityIdentifier("daily.\(item.kind.rawValue).shareText")

            ShareLink(item: DailyShareCard(item: item), preview: SharePreview(item.reference)) {
                actionIcon("photo")
            }
            .glassIconButton()
            .accessibilityLabel(PanelText.string("Görsel olarak paylaş, \(item.reference)", arguments: [.text(item.reference)]))
            .accessibilityIdentifier("daily.\(item.kind.rawValue).shareImage")

            if model.remote.flags.favorites {
                Button {
                    model.setFavorite(item, isFavorite: !isFavorite)
                } label: {
                    actionIcon(isFavorite ? "bookmark.fill" : "bookmark")
                }
                .glassIconButton()
                .accessibilityLabel(PanelText.string(
                    isFavorite ? "Favorilerden çıkar, \(item.reference)" : "Favorilere ekle, \(item.reference)",
                    arguments: [.text(item.reference)]
                ))
                .accessibilityAddTraits(isFavorite ? .isSelected : [])
                .accessibilityIdentifier("daily.\(item.kind.rawValue).favorite")
            }
        }
    }

    private func actionIcon(_ systemImage: String) -> some View {
        Image(systemName: systemImage)
            .font(.body.weight(.medium))
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .foregroundStyle(atmosphere.ink)
            .frame(width: 44, height: 44)
            .contentShape(Circle())
    }
}

struct DailyQuotation: View {
    let item: DailyItem
    let ink: Color
    let secondaryInk: Color
    var showsReference = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(item.text)
                .font(VakitFont.verse)
                .foregroundStyle(ink)
                .lineSpacing(4)

            if showsReference {
                Text(item.reference)
                    .font(VakitFont.reference)
                    .foregroundStyle(secondaryInk)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}
