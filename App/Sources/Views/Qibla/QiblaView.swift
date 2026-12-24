import CoreLocation
import VakitKit
import SwiftUI

/// Kıble pusulası ekranı. (K-T20…K-T23; spec 003)
struct QiblaView: View {
    let model: AppModel

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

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

    private var dialMaxSize: CGFloat {
        // Erişilebilirlik boyutlarında pusula küçülür, metin alta akar. (K-FR-041)
        dynamicTypeSize.isAccessibilitySize ? 300 : 360
    }

    private var appearance: AtmospherePalette.Appearance {
        effectiveColorScheme == .dark ? .dark : .light
    }

    private var alignedColor: Color {
        Color(rgb: AtmospherePalette.alignedHex(appearance: appearance))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header

                content
                    .padding(.top, 40)
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 40)
        }
        .atmosphereBackground(atmosphere)
        .environment(\.colorScheme, effectiveColorScheme)
        .sensoryFeedback(.success, trigger: compass.alignmentCount)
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
        .replayScreen("/qibla")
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
                .replayMasked()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("qibla.nearKaaba")
    }

    /// K-FR-030: pusulasız cihaz ve simülatör. Kadran kuzeye göre sabittir.
    private func noCompassContent(bearing: Double, source: QiblaLocationSource) -> some View {
        let degrees = Int(bearing.rounded()) % 360
        let caption = source.caption
        return VStack(spacing: 0) {
            dial(dialRotation: 0, qiblaRotation: bearing, isAligned: false, mode: .northUp)
                .accessibilityHidden(true)

            headline(PanelText.string("Kıble: \(degrees)°", arguments: [.integer(degrees)]), color: atmosphere.ink)
                .replayMasked()
                .padding(.top, 20)

            VStack(spacing: 6) {
                Text(PanelText.string("Kuzeyden saat yönünde · \(caption)", arguments: [.text(caption)]))
                    .accessibilityIdentifier("qibla.angle")
                    .replayMasked()
                Text(PanelText.string("Bu cihazda pusula yok. Kuzeyi bularak açıyı kendiniz uygulayabilirsiniz."))
                    .padding(.top, 8)
            }
            .font(.footnote)
            .foregroundStyle(atmosphere.inkSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("qibla.noCompass")
    }

    private func compassContent(bearing: Double, source: QiblaLocationSource) -> some View {
        let degrees = Int(bearing.rounded()) % 360
        let turn = compass.turn
        let isAligned = turn == .aligned
        let instruction = turn.map(QiblaStrings.instruction) ?? PanelText.string("Pusula hazırlanıyor")
        let caption = source.caption

        return VStack(spacing: 0) {
            dial(
                dialRotation: compass.dialRotation,
                qiblaRotation: compass.arrowRotation,
                isAligned: isAligned,
                mode: turn == nil ? .waiting : .live
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(instruction))
            .accessibilityIdentifier("qibla.dial")

            headline(instruction, color: isAligned ? alignedColor : atmosphere.ink)
                .padding(.top, 20)
                // Kadran aynı talimatı okur.
                .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text(PanelText.string("Kıble: \(degrees)° · \(caption)", arguments: [.integer(degrees), .text(caption)]))
                    .accessibilityIdentifier("qibla.angle")
                    .replayMasked()
                if compass.isMagnetic {
                    Text(PanelText.string("Manyetik kuzeye göre"))
                }
            }
            .font(.footnote)
            .foregroundStyle(atmosphere.inkSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)

            if compass.heading != nil, let warning = QiblaStrings.accuracyWarning(compass.accuracy) {
                calibrationHint(warning)
                    .padding(.top, 20)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func dial(dialRotation: Double, qiblaRotation: Double, isAligned: Bool, mode: QiblaDial.Mode) -> some View {
        QiblaDial(
            atmosphere: atmosphere,
            alignedColor: alignedColor,
            onAlignedColor: Color(rgb: AtmospherePalette.onAlignedHex(appearance: appearance)),
            dialRotation: dialRotation,
            qiblaRotation: qiblaRotation,
            isAligned: isAligned,
            mode: mode
        )
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: dialMaxSize)
    }

    private func headline(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.largeTitle.weight(.semibold).monospacedDigit())
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.updatesFrequently)
    }

    private func calibrationHint(_ warning: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(warning)
                    .fontWeight(.semibold)
                Text(PanelText.string("Telefonu havada 8 çizerek hareket ettirin, mıknatıs ve metalden uzaklaşın."))
                    .foregroundStyle(atmosphere.inkSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .font(.footnote)
        .foregroundStyle(atmosphere.ink)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("qibla.calibrationHint")
    }
}

private extension Color {
    init(rgb hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
