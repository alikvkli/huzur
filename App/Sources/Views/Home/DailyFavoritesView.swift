import HuzurKit
import SwiftUI

struct DailyFavoritesView: View {
    let model: AppModel
    let atmosphere: Atmosphere

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    if model.dailyFavorites.isEmpty {
                        Text(PanelText.string("Henüz favorilere ayet veya hadis eklemediniz."))
                            .font(HuzurFont.rowName)
                            .foregroundStyle(atmosphere.inkSecondary)
                    } else {
                        ForEach(model.dailyFavorites, id: \.self) { item in
                            DailyTextSection(
                                item.kind == .ayet ? "Ayet" : "Hadis",
                                item: item,
                                model: model,
                                atmosphere: atmosphere
                            )

                            if item != model.dailyFavorites.last {
                                Divider()
                                    .overlay(atmosphere.separator)
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
            }
            .background(atmosphere.top.ignoresSafeArea())
            .navigationTitle(PanelText.string("Favoriler"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(PanelText.string("Kapat")) { dismiss() }
                        .tint(atmosphere.ink)
                }
            }
        }
    }
}
