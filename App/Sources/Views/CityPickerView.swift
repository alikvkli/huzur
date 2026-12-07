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

                    Section("Tüm İller (81)") {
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
            .navigationTitle("Şehir Seç")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Şehir veya plaka ara"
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
            HStack {
                Text(String(format: "%02d", city.plateCode))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 28, alignment: .leading)

                Text(city.name)
                    .foregroundStyle(.primary)

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.accentColor)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(city.name), plaka \(city.plateCode)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
