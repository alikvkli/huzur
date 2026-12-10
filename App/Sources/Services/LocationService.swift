import CoreLocation
import Foundation
import HuzurKit
import Observation

/// Konum servisi sarmalayıcısı. (T-021, FR-010, FR-011, FR-012)
///
/// FR-012 & NFR-001 gereği konum cihazdan asla dışarı çıkmaz; şehir adı ağ üzerinden
/// `CLGeocoder` ile sorgulanmak yerine cihaz üzerindeki 81 il tablosundan çevrimdışı bulunur.
@MainActor
@Observable
public final class LocationService: NSObject, @preconcurrency CLLocationManagerDelegate {
    /// FR-011: 5 km üzeri konum değişiminde yeniden planlama eşiği.
    public static let significantMoveThresholdMeters: CLLocationDistance = 5_000

    public private(set) var authorizationStatus: CLAuthorizationStatus
    public private(set) var isRequestingLocation = false
    public private(set) var lastErrorMessage: String?

    @ObservationIgnored
    public var onLocationEmitted: (@MainActor (SavedLocation) -> Void)?

    @ObservationIgnored
    var cities: [TurkishCity] = []

    @ObservationIgnored
    var isLocationEnabled = false

    @ObservationIgnored
    private let manager = CLLocationManager()
    @ObservationIgnored
    private var lastBaselineCoordinates: Coordinates?
    @ObservationIgnored
    private var forceNextEmission = false
    @ObservationIgnored
    private var pendingAuthorizationLocationRequest = false

    public override init() {
        self.authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.distanceFilter = Self.significantMoveThresholdMeters
    }

    public var isAuthorized: Bool {
        authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways
    }

    public func setBaseline(_ coordinates: Coordinates?) {
        lastBaselineCoordinates = coordinates
    }

    /// Mevcut izin varsa significant-change izlemesini başlatır.
    public func resumeMonitoringIfAuthorized() {
        guard isLocationEnabled, isAuthorized, CLLocationManager.significantLocationChangeMonitoringAvailable() else { return }
        manager.startMonitoringSignificantLocationChanges()
    }

    /// Kullanıcının "Konumumu Kullan" aksiyonu için tek seferlik konum ister.
    public func requestCurrentLocation(forceEmit: Bool = true) {
        guard isLocationEnabled else { return }
        lastErrorMessage = nil
        forceNextEmission = forceEmit

        switch manager.authorizationStatus {
        case .notDetermined:
            isRequestingLocation = true
            pendingAuthorizationLocationRequest = true
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            isRequestingLocation = true
            resumeMonitoringIfAuthorized()
            manager.requestLocation()
        case .denied, .restricted:
            isRequestingLocation = false
            forceNextEmission = false
            lastErrorMessage = PanelText.string("Konum izni kapalı. Dilerseniz konum izni olmadan şehir seçerek devam edebilirsiniz.")
        @unknown default:
            isRequestingLocation = false
            forceNextEmission = false
        }
    }

    // MARK: - CLLocationManagerDelegate

    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus

        switch authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            resumeMonitoringIfAuthorized()
            if pendingAuthorizationLocationRequest {
                pendingAuthorizationLocationRequest = false
                isRequestingLocation = true
                manager.requestLocation()
            }
        case .denied, .restricted:
            if pendingAuthorizationLocationRequest || isRequestingLocation {
                pendingAuthorizationLocationRequest = false
                isRequestingLocation = false
                forceNextEmission = false
                lastErrorMessage = PanelText.string("Konum izni verilmedi. Şehir listesinden seçim yapabilirsiniz.")
            }
        default:
            break
        }
    }

    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard isLocationEnabled, let latest = locations.last else { return }
        isRequestingLocation = false
        lastErrorMessage = nil

        let shouldForce = forceNextEmission
        forceNextEmission = false

        guard Self.shouldEmit(newLocation: latest, baseline: lastBaselineCoordinates, force: shouldForce) else {
            return
        }

        let placeName = TurkishCities.offlineLocationName(for: latest, cities: cities)
        let safeElevation = max(0, latest.verticalAccuracy >= 0 ? latest.altitude : 0)
        let coordinates = Coordinates(
            latitude: latest.coordinate.latitude,
            longitude: latest.coordinate.longitude,
            elevation: safeElevation
        )
        let saved = SavedLocation(
            name: placeName,
            coordinates: coordinates,
            timeZoneIdentifier: TimeZone.current.identifier
        )
        lastBaselineCoordinates = coordinates
        onLocationEmitted?(saved)
    }

    public func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        if let clError = error as? CLError, clError.code == .locationUnknown {
            return
        }
        isRequestingLocation = false
        forceNextEmission = false
        lastErrorMessage = PanelText.string("Konum alınamadı. Şehir seçerek devam edebilirsiniz.")
    }

    public static func shouldEmit(
        newLocation: CLLocation,
        baseline: Coordinates?,
        force: Bool
    ) -> Bool {
        if force { return true }
        guard let baseline else { return true }
        let previous = CLLocation(latitude: baseline.latitude, longitude: baseline.longitude)
        return newLocation.distance(from: previous) > significantMoveThresholdMeters
    }
}
