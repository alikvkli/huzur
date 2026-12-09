import CoreLocation
import HuzurKit
import SwiftUI

/// Kıble pusulası ekranı. (K-T20…K-T23; spec 003)
struct QiblaView: View {
    let model: AppModel

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var angleSize: CGFloat = 56

    @State private var compass = QiblaCompassModel(provider: QiblaCompassModel.makeDefaultProvider())
    @State private var showingCityPicker = false
    @State private var deviceCoordinates: Coordinates?

    private enum ScreenState: Equatable {
        case needsCity
        case nearKaaba(QiblaLocationSource)
        case noCompass(bearing: Double, source: QiblaLocationSource)
        case compass(bearing: Double, source: QiblaLocationSource)
    }

    private var locationSource: QiblaLocationSource? {
        QiblaLocationSource.resolve(device: deviceCoordinates, saved: model.settings.location)
    }

    private var state: ScreenState {
        guard let source = locationSource else { return .needsCity }
        switch Qibla.bearing(from: source.coordinates) {
        case .nearKaaba:
            return .nearKaaba(source)
        case let .bearing(value):
            return compass.isAvailable ? .compass(bearing: value, source: source) : .noCompass(bearing: value, source: source)
        }
    }

    private var currentPrayer: Prayer? {
        model.currentPrayer?.prayer
    }

    private var atmosphere: Atmosphere {
        Atmosphere.forPrayer(currentPrayer, colorScheme: systemColorScheme)
    }

    private var effectiveColorScheme: ColorScheme {
        if systemColorScheme == .dark { return .dark }
        switch currentPrayer ?? .yatsi {
        case .imsak, .aksam, .yatsi: return .dark
        case .gunes, .ogle, .ikindi: return .light
        }
    }

    private var dialSize: CGFloat {
        // Erişilebilirlik boyutlarında pusula küçülür, metin alta akar. (K-FR-041)
        dynamicTypeSize.isAccessibilitySize ? 200 : 280
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header

                content
                    .padding(.top, 32)
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 40)
        }
        .atmosphereBackground(atmosphere)
        .environment(\.colorScheme, effectiveColorScheme)
        .sensoryFeedback(.impact(weight: .light), trigger: compass.alignmentCount)
        .onAppear {
            refreshDeviceCoordinates()
            updateRunning()
        }
        .task {
            // RC-T35: kıble ekranının açılma sayısı (anonim, günlük toplam).
            await model.recordMetric(.qiblaOpen)
        }
        .onChange(of: model.locationService.authorizationStatus) { _, _ in refreshDeviceCoordinates() }
        .onDisappear { compass.stop() }
        .onChange(of: scenePhase) { _, _ in updateRunning() }
        .onChange(of: state) { _, _ in updateRunning() }
        .sheet(isPresented: $showingCityPicker) {
            CityPickerView(cities: model.cityItems, selectedLocationName: model.settings.location?.name) { city in
                model.selectCity(city)
            }
            .environment(\.colorScheme, systemColorScheme)
        }
    }

    private func refreshDeviceCoordinates() {
        deviceCoordinates = QiblaLocationSource.lastKnownDeviceCoordinates(
            authorizationStatus: model.locationService.authorizationStatus
        )
    }

    /// Başlık güncellemesi yalnızca ekran görünür, uygulama ön planda ve pusula durumundayken çalışır. (K-FR-014)
    private func updateRunning() {
        if scenePhase == .active, case let .compass(bearing, _) = state {
            compass.qibla = bearing
            compass.start()
        } else {
            compass.stop()
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            Text(PanelText.string("Kıble"))
                .font(.headline)
                .foregroundStyle(atmosphere.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            Button(PanelText.string("Kapat")) {
                dismiss()
            }
            .font(.body)
            .foregroundStyle(atmosphere.ink)
            .frame(minHeight: 44)
            .accessibilityIdentifier("qibla.close")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch state {
        case .needsCity:
            needsCityContent
        case let .nearKaaba(source):
            nearKaabaContent(source: source)
        case let .noCompass(bearing, source):
            noCompassContent(bearing: bearing, source: source)
        case let .compass(bearing, source):
            compassContent(bearing: bearing, source: source)
        }
    }

    // MARK: - Durumlar

    /// K-FR-031, K-FR-032
    private var needsCityContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(PanelText.string("Kıbleyi bulmak için şehrinizi seçin"))
                .font(.title3)
                .foregroundStyle(atmosphere.ink)
                .fixedSize(horizontal: false, vertical: true)

            Button(PanelText.string("Şehir seçin")) {
                showingCityPicker = true
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(atmosphere.ink)
            .frame(minHeight: 44)

            // Konum isteği yalnızca izin henüz sorulmamışsa ve kullanıcı isterse yapılır.
            if model.locationService.authorizationStatus == .notDetermined {
                Button(PanelText.string("Konumumu kullan")) {
                    model.locationService.requestCurrentLocation()
                }
                .font(.body)
                .foregroundStyle(atmosphere.ink)
                .frame(minHeight: 44)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("qibla.needsCity")
    }

    /// K-FR-003
    private func nearKaabaContent(source: QiblaLocationSource) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(PanelText.string("Kâbe'nin yakınındasınız"))
                .font(.title3)
                .foregroundStyle(atmosphere.ink)
            Text(source.caption)
                .font(.footnote)
                .foregroundStyle(atmosphere.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("qibla.nearKaaba")
    }

    /// K-FR-030: pusulasız cihaz ve simülatör.
    private func noCompassContent(bearing: Double, source: QiblaLocationSource) -> some View {
        let degrees = Int(bearing.rounded()) % 360
        return VStack(alignment: .center, spacing: 12) {
            angleText(degrees)
            Text(PanelText.string("Kıble, kuzeyden saat yönünde \(degrees)°", arguments: [.integer(degrees)]))
                .font(.body)
                .foregroundStyle(atmosphere.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(PanelText.string("Bu cihazda pusula yok. Kuzeyi bularak açıyı kendiniz uygulayabilirsiniz."))
                .font(.footnote)
                .foregroundStyle(atmosphere.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(source.caption)
                .font(.footnote)
                .foregroundStyle(atmosphere.inkSecondary)
                .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("qibla.noCompass")
    }

    private func compassContent(bearing: Double, source: QiblaLocationSource) -> some View {
        let degrees = Int(bearing.rounded()) % 360
        let showAligned = compass.isAligned && compass.accuracy != .unreliable
        let directionText = compass.relative.map(QiblaStrings.direction(relative:)) ?? PanelText.string("Pusula hazırlanıyor")

        return VStack(alignment: .center, spacing: 0) {
            QiblaDial(
                atmosphere: atmosphere,
                dialRotation: compass.dialRotation,
                arrowRotation: compass.arrowRotation,
                isAligned: showAligned,
                size: dialSize
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(PanelText.string("Kıble pusulası")))
            .accessibilityValue(Text(directionText))
            .accessibilityIdentifier("qibla.dial")

            angleText(degrees)
                .padding(.top, 28)

            VStack(spacing: 6) {
                Text(source.caption)
                if compass.isMagnetic {
                    Text(PanelText.string("Manyetik kuzeye göre"))
                }
                if compass.heading != nil {
                    Text(QiblaStrings.accuracy(compass.accuracy))
                }
            }
            .font(.footnote)
            .foregroundStyle(atmosphere.inkSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 12)
            .accessibilityElement(children: .combine)

            if compass.heading != nil, compass.accuracy.needsCalibrationHint {
                Text(PanelText.string("Telefonu havada 8 çizerek hareket ettirin, mıknatıs ve metalden uzaklaşın."))
                    .font(.footnote)
                    .foregroundStyle(atmosphere.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 16)
                    .accessibilityIdentifier("qibla.calibrationHint")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func angleText(_ degrees: Int) -> some View {
        Text(verbatim: "\(degrees)°")
            .font(.system(size: angleSize, weight: .light).monospacedDigit())
            .foregroundStyle(atmosphere.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .accessibilityLabel(Text(PanelText.string("Kıble açısı \(degrees) derece", arguments: [.integer(degrees)])))
            .accessibilityIdentifier("qibla.angle")
    }
}
