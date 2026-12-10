import CoreLocation
import Foundation
import VakitKit

/// Tek bir pusula okuması (derece).
struct HeadingReading: Sendable, Equatable {
    /// Gerçek ya da manyetik kuzeye göre saat yönünde başlık.
    var heading: Double
    /// `CLHeading.headingAccuracy`; negatif = geçersiz.
    var accuracy: Double
    /// Gerçek kuzey bilinmediği için manyetik kuzey kullanıldı. (K-FR-010)
    var isMagnetic: Bool
}

/// Kıble ekranının başlık kaynağı. Gerçek cihazda `HeadingService`, DEBUG önizlemede `FakeHeadingProvider`. (K-T11)
@MainActor
protocol HeadingProviding: AnyObject {
    /// Cihazda pusula var mı. Yoksa ekran sayı ve tarif gösterir. (K-FR-030)
    var isAvailable: Bool { get }
    var onReading: (@MainActor (HeadingReading) -> Void)? { get set }
    func start()
    func stop()
}

/// `CLLocationManager` başlık güncellemeleri sarmalayıcısı. (K-T10; K-FR-010, K-FR-013, K-FR-014, K-FR-030)
///
/// Konum isteği yapmaz (Q4); başlık yalnızca kıble ekranı görünürken çalışır. Veriler saklanmaz ve
/// cihazdan çıkmaz (K-FR-060).
@MainActor
final class HeadingService: NSObject, HeadingProviding, @preconcurrency CLLocationManagerDelegate {
    /// Sistem kalibrasyon ekranı oturumda en fazla bir kez istenir. (K-FR-013)
    private static var calibrationShownThisSession = false

    var onReading: (@MainActor (HeadingReading) -> Void)?

    private let manager = CLLocationManager()
    private var lastAccuracy: HeadingAccuracy = .good
    private var isRunning = false

    override init() {
        super.init()
        manager.delegate = self
        manager.headingFilter = 1
        manager.headingOrientation = .portrait
    }

    var isAvailable: Bool {
        CLLocationManager.headingAvailable()
    }

    func start() {
        guard isAvailable, !isRunning else { return }
        isRunning = true
        manager.startUpdatingHeading()
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        manager.stopUpdatingHeading()
    }

    // MARK: - CLLocationManagerDelegate

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let isMagnetic = newHeading.trueHeading < 0
        let value = isMagnetic ? newHeading.magneticHeading : newHeading.trueHeading
        lastAccuracy = HeadingAccuracy.classify(newHeading.headingAccuracy)
        onReading?(HeadingReading(heading: value, accuracy: newHeading.headingAccuracy, isMagnetic: isMagnetic))
    }

    func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool {
        guard lastAccuracy == .unreliable, !Self.calibrationShownThisSession else { return false }
        Self.calibrationShownThisSession = true
        return true
    }
}

#if DEBUG
/// Simülatörde ok ekranını önizlemek için sahte pusula. (K-T11, K-AC-9)
///
/// Launch argument'ları:
/// - `-fakeCompass` sahte pusulayı açar (başlık saniyede 12° döner).
/// - `-fakeCompassHeading <derece>` başlığı sabitler (ör. hizalı ekran görüntüsü için kıble açısı).
/// - `-fakeCompassAccuracy <derece>` doğruluğu ayarlar (varsayılan 10; 20 = zayıf, 40 = güvenilmez).
/// - `-fakeCompassMagnetic` "Manyetik kuzeye göre" notunu gösterir.
@MainActor
final class FakeHeadingProvider: HeadingProviding {
    static let enableArgument = "-fakeCompass"

    static var isEnabled: Bool {
        ProcessInfo.processInfo.arguments.contains(enableArgument)
    }

    var onReading: (@MainActor (HeadingReading) -> Void)?
    let isAvailable = true

    private let fixedHeading: Double?
    private let accuracy: Double
    private let isMagnetic: Bool
    private var task: Task<Void, Never>?

    init(arguments: [String] = ProcessInfo.processInfo.arguments) {
        func value(after flag: String) -> Double? {
            guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
            return Double(arguments[index + 1])
        }
        fixedHeading = value(after: "-fakeCompassHeading")
        accuracy = value(after: "-fakeCompassAccuracy") ?? 10
        isMagnetic = arguments.contains("-fakeCompassMagnetic")
    }

    func start() {
        guard task == nil else { return }
        let start = Date.now
        task = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let heading = self.fixedHeading ?? (Date.now.timeIntervalSince(start) * 12).truncatingRemainder(dividingBy: 360)
                self.onReading?(HeadingReading(heading: heading, accuracy: self.accuracy, isMagnetic: self.isMagnetic))
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }
}
#endif
