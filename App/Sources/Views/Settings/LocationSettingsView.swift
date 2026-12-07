import HuzurKit
import SwiftUI

struct LocationSettingsView: View {
    let model: AppModel

    @State private var showingCityPicker = false

    var body: some View {
        Form {
            Section {
                LabeledContent("Şehir", value: model.settings.location?.name ?? String(localized: "Seçilmedi"))
            }

            Section {
                Button {
                    model.locationService.requestCurrentLocation(forceEmit: true)
                } label: {
                    HStack(spacing: 12) {
                        Text("Bulunduğum yeri kullan")
                            .foregroundStyle(.primary)
                        Spacer()
                        if model.locationService.isRequestingLocation {
                            ProgressView()
                        }
                    }
                }
                .foregroundStyle(.primary)
                .disabled(model.locationService.isRequestingLocation)

                Button {
                    showingCityPicker = true
                } label: {
                    Text("Şehir listesinden seçin")
                        .foregroundStyle(.primary)
                }
                .foregroundStyle(.primary)

                if let errorMessage = model.locationService.lastErrorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } footer: {
                Text("Konumunuz yalnızca bu cihazda kalır. 5 km'den fazla yer değiştirdiğinizde vakitler kendiliğinden güncellenir.")
            }
        }
        .navigationTitle("Konum")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingCityPicker) {
            CityPickerView(selectedLocationName: model.settings.location?.name) { city in
                model.selectCity(city)
            }
        }
    }
}
