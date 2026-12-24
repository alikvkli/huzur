import VakitKit
import SwiftUI

struct CityPickerView: View {
    let cities: [TurkishCity]
    let selectedLocationName: String?
    let onSelect: (TurkishCity) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    private var filteredCities: [TurkishCity] {
        TurkishCities.search(searchText, cities: cities)
    }

    var body: some View {
        NavigationStack {
            List {
                if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Section(PanelText.string("Büyükşehirler")) {
                        ForEach(cities.filter(\.featured)) { city in
                            cityRow(city)
                        }
                    }

                    Section(PanelText.string("Tüm iller")) {
                        ForEach(TurkishCities.sortedAlphabetically(cities)) { city in
                            cityRow(city)
                        }
                    }
                } else if filteredCities.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                        .replayMasked()
                } else {
                    Section(PanelText.string("Sonuçlar")) {
                        ForEach(filteredCities) { city in
                            cityRow(city)
                        }
                    }
                }
            }
            .listStyle(.plain)
            .tint(.primary)
            .navigationTitle(PanelText.string("Şehir seçin"))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: PanelText.string("Şehir ya da plaka")
            )
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(PanelText.string("Kapat")) {
                        dismiss()
                    }
                }
            }
        }
        .replayScreen("/city-picker")
    }

    private func cityRow(_ city: TurkishCity) -> some View {
        let isSelected = selectedLocationName == city.name
        return Button {
            onSelect(city)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Text(city.name)
                    .font(.body.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(.primary)

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)
                        .accessibilityHidden(true)
                }

                Text(String(format: "%02d", city.plateCode))
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.tertiary)
                    .frame(minWidth: 22, alignment: .trailing)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
            .replayMasked()
        }
        // Liste satırları vurgu rengini (yeşil) almasın; metin her zaman birincil renkte kalır.
        .buttonStyle(.plain)
        .accessibilityLabel(PanelText.string("\(city.name), plaka \(city.plateCode)", arguments: [.text("\(city.name)"), .integer(city.plateCode)]))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
