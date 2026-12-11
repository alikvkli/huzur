import CoreLocation
import VakitKit
import Observation
import SwiftUI

/// Pusula durumunu yumuşatma, hizalama ve VoiceOver duyurularıyla birleştirir. (K-T21, K-T22)
@MainActor
@Observable
final class QiblaCompassModel {
    /// Yumuşatılmış cihaz başlığı. İlk okumaya kadar `nil`.
    private(set) var heading: Double?
    private(set) var accuracy: HeadingAccuracy = .good
    private(set) var isMagnetic = false
    private(set) var isAligned = false
    /// Yalnızca hizalı duruma girişte artar; haptik tetikleyicisi. (K-FR-021)
    private(set) var alignmentCount = 0
    /// Kâbe işaretinin ekrandaki açısı (kıble − başlık); 180° geçişinde animasyon ters yöne savrulmasın diye sarılmamış (unwrapped) tutulur.
    private(set) var arrowRotation: Double = 0
    /// Kadran (K işareti) dönüşü = −başlık, sarılmamış.
    private(set) var dialRotation: Double = 0

    var qibla: Double = 0 {
        didSet {
            arrowRotation += Qibla.relativeAngle(qibla: qibla, heading: oldValue)
        }
    }

    @ObservationIgnored let provider: any HeadingProviding
    @ObservationIgnored private var smoother = HeadingSmoother()
    @ObservationIgnored private var tracker = AlignmentTracker()
    @ObservationIgnored private var throttle = AnnouncementThrottle()

    init(provider: any HeadingProviding) {
        self.provider = provider
    }

    static func makeDefaultProvider() -> any HeadingProviding {
        #if DEBUG
        if FakeHeadingProvider.isEnabled {
            return FakeHeadingProvider()
        }
        #endif
        return HeadingService()
    }

    var isAvailable: Bool {
        provider.isAvailable
    }

    /// Kıble − başlık, (−180, 180]; + = sağ.
    var relative: Double? {
        heading.map { Qibla.relativeAngle(qibla: qibla, heading: $0) }
    }

    /// Ekrandaki talimat. İlk okumaya kadar `nil`.
    var turn: QiblaTurn? {
        relative.map { QiblaTurn(relative: $0, isAligned: isAligned, accuracy: accuracy) }
    }

    func start() {
        provider.onReading = { [weak self] reading in
            self?.handle(reading)
        }
        provider.start()
    }

    /// Ekran kapanınca veya arka plana geçince çağrılır. (K-FR-014)
    func stop() {
        provider.stop()
        provider.onReading = nil
        smoother.reset()
        tracker.reset()
        throttle.reset()
        isAligned = false
    }

    private func handle(_ reading: HeadingReading) {
        let smoothed = smoother.add(reading.heading)
        let previousHeading = heading
        heading = smoothed
        accuracy = HeadingAccuracy.classify(reading.accuracy)
        isMagnetic = reading.isMagnetic

        let relative = Qibla.relativeAngle(qibla: qibla, heading: smoothed)
        if let previousHeading {
            let delta = Qibla.relativeAngle(qibla: smoothed, heading: previousHeading)
            dialRotation -= delta
            arrowRotation -= delta
        } else {
            dialRotation = -smoothed
            arrowRotation = relative
        }

        let event = tracker.update(relative: relative, accuracy: accuracy)
        isAligned = tracker.isAligned
        if event == .entered {
            alignmentCount += 1
        }

        guard UIAccessibility.isVoiceOverRunning else { return }
        // Hizalanma beklemeden duyurulur; diğerleri dilim değişince ve seyreltilerek.
        let due = throttle.shouldAnnounce(bucket: QiblaAnnouncement.bucket(relative: relative), at: .now)
        if event == .entered || (due && !isAligned) {
            let turn = QiblaTurn(relative: relative, isAligned: isAligned, accuracy: accuracy)
            AccessibilityNotification.Announcement(QiblaStrings.instruction(turn)).post()
        }
    }
}

/// Kıble ekranı metinleri (String Catalog). Dini ifadeler #39 onayı olmadan eklenmez. (K-FR-052)
enum QiblaStrings {
    static func instruction(_ turn: QiblaTurn) -> String {
        switch turn {
        case .aligned:
            PanelText.string("Kıble yönündesiniz")
        case let .right(degrees):
            PanelText.string("Sağa \(degrees)° dönün", arguments: [.integer(degrees)])
        case let .left(degrees):
            PanelText.string("Sola \(degrees)° dönün", arguments: [.integer(degrees)])
        case .calibrate:
            PanelText.string("Pusulayı ayarlayın")
        }
    }

    /// Yalnızca zayıf ve güvenilmez doğrulukta gösterilir.
    static func accuracyWarning(_ accuracy: HeadingAccuracy) -> String? {
        switch accuracy {
        case .good: nil
        case .weak: PanelText.string("Pusula doğruluğu zayıf")
        case .unreliable: PanelText.string("Pusula doğruluğu güvenilmez")
        }
    }
}

/// Kıble için konum kaynağı. (K-FR-004)
enum QiblaLocationSource: Equatable {
    /// Son bilinen cihaz konumu (izin varsa ve daha önce alınmışsa).
    case device(Coordinates)
    /// Kayıtlı şehir.
    case city(name: String, coordinates: Coordinates)

    var coordinates: Coordinates {
        switch self {
        case let .device(coordinates): coordinates
        case let .city(_, coordinates): coordinates
        }
    }

    var caption: String {
        switch self {
        case .device:
            PanelText.string("Bulunduğunuz konuma göre")
        case let .city(name, _):
            PanelText.string("Seçili şehir: \(name)", arguments: [.text("\(name)")])
        }
    }

    /// Son bilinen cihaz konumu; yeni konum isteği yapmaz (Q4), yalnızca `CLLocationManager.location` önbelleğini okur.
    @MainActor
    static func lastKnownDeviceCoordinates(authorizationStatus: CLAuthorizationStatus) -> Coordinates? {
        let authorized = authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways
        guard authorized, let last = CLLocationManager().location, last.horizontalAccuracy >= 0 else { return nil }
        return Coordinates(latitude: last.coordinate.latitude, longitude: last.coordinate.longitude)
    }

    /// Öncelik: son bilinen cihaz konumu, sonra kayıtlı şehir. (K-FR-004)
    static func resolve(device: Coordinates?, saved: SavedLocation?) -> QiblaLocationSource? {
        if let device {
            return .device(device)
        }
        if let saved {
            return .city(name: saved.name, coordinates: saved.coordinates)
        }
        return nil
    }
}

#if DEBUG
enum QiblaDebug {
    /// `-openQibla`: uygulama açılınca kıble ekranını gösterir (ekran görüntüsü için).
    static var openOnLaunch: Bool {
        ProcessInfo.processInfo.arguments.contains("-openQibla")
    }
}
#else
enum QiblaDebug {
    static let openOnLaunch = false
}
#endif
