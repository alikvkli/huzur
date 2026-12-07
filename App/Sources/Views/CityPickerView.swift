import HuzurKit
import SwiftUI

struct CityPickerView: View {
    let selectedLocationName: String?
    let onSelect: (TurkishCity) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    private var filteredCities: [TurkishCity] {
        TurkishCities.search(searchText)
    }

    var body: some View {
        NavigationStack {
            List {
                if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Section("Büyükşehirler") {
                        ForEach(TurkishCities.featured) { city in
                            cityRow(city)
                        }
                    }

                    Section("Tüm iller") {
                        ForEach(TurkishCities.sortedAlphabetically) { city in
                            cityRow(city)
                        }
                    }
                } else if filteredCities.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                } else {
                    Section("Sonuçlar") {
                        ForEach(filteredCities) { city in
                            cityRow(city)
                        }
                    }
                }
            }
            .listStyle(.plain)
            .tint(.primary)
            .navigationTitle("Şehir seçin")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Şehir ya da plaka"
            )
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") {
                        dismiss()
                    }
                }
            }
        }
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
        }
        // Liste satırları vurgu rengini (yeşil) almasın; metin her zaman birincil renkte kalır.
        .buttonStyle(.plain)
        .accessibilityLabel("\(city.name), plaka \(city.plateCode)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
