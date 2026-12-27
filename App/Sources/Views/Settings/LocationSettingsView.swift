import VakitKit
import SwiftUI

struct LocationSettingsView: View {
    let model: AppModel

    @State private var showingCityPicker = false

    var body: some View {
        Form {
            Section {
                LabeledContent("Şehir") {
                    Text(model.settings.location?.name ?? PanelText.string("Seçilmedi"))
                        .replayMasked()
                }
            }

            Section {
                Button {
                    model.locationService.requestCurrentLocation(forceEmit: true)
                } label: {
                    HStack(spacing: 12) {
                        Text(PanelText.string("Bulunduğum yeri kullan"))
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
                    Text(PanelText.string("Şehir listesinden seçin"))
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
                Text(PanelText.string("Konumunuz yalnızca bu cihazda kalır. 5 km'den fazla yer değiştirdiğinizde vakitler kendiliğinden güncellenir."))
            }
        }
        .navigationTitle(PanelText.string("Konum"))
        .navigationBarTitleDisplayMode(.inline)
        .closesOnExternalOpen { showingCityPicker = false }
        .sheet(isPresented: $showingCityPicker) {
            CityPickerView(cities: model.cityItems, selectedLocationName: model.settings.location?.name) { city in
                model.selectCity(city)
            }
        }
        .replayScreen("/settings/location")
    }
}
