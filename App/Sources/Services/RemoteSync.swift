import Foundation
import HuzurKit
import Network
import os

/// Uygulama genelinde tek `RemoteSync` örneği ve çalışma zamanı bağlantıları (RC-T30, RC-FR-060…064).
///
/// - Taban adresler yalnızca `Info.plist`'tedir (`HuzurRemoteBaseURL`, `API_BASE_URL`; xcconfig'ten gelir).
///   Boşsa hiçbir ağ isteği yapılmaz ve uygulama gömülü varsayılanlarla çalışır.
/// - Konum, şehir ya da kimlik hiçbir isteğe girmez (Anayasa I).
enum AppRemote {
    static let endpoints: RemoteEndpoints = {
        #if DEBUG
        if UITestSupport.usesEmbeddedRemoteConfig {
            return RemoteEndpoints(configBaseURL: nil, metricsBaseURL: nil)
        }
        #endif
        return RemoteEndpoints(infoDictionary: Bundle.main.infoDictionary)
    }()

    static let appVersion: AppVersion = {
        let raw = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        return AppVersion(raw) ?? AppVersion(major: 1)
    }()

    static let cache = RemoteCache.appGroup()

    /// Etkin ezan sesi adının tek kaynağı (§8.5): planlayıcılar adı buradan alır.
    static let adhanStore = AdhanSoundStore.library(defaults: groupDefaults)

    static let sync = RemoteSync(
        endpoints: endpoints,
        cache: cache,
        appVersion: appVersion,
        stateStore: UserDefaultsRemoteSyncStateStore(defaults: groupDefaults),
        metricsPersistence: UserDefaultsMetricsPersistence(defaults: groupDefaults),
        adhanStore: adhanStore,
        adhanConvert: AdhanSoundStore.convertWithAVFoundation
    )

    /// App, widget ve arka plan görevinin paylaştığı `UserDefaults`.
    nonisolated(unsafe) static let groupDefaults: UserDefaults =
        UserDefaults(suiteName: SettingsStore.appGroup) ?? .standard

    /// Önbellekten (yoksa gömülüden) etkin değerler; ağsız.
    static func loadEffective() -> EffectiveRemoteConfig {
        #if DEBUG
        if UITestSupport.usesEmbeddedRemoteConfig { return .embedded }
        #endif
        return EffectiveRemoteConfig.load(cache: cache)
    }

    /// Düşük Güç ya da Düşük Veri modunda yalnızca manifest denetlenir, metrik gönderilmez (RC-FR-062).
    static func currentPolicy() -> RemoteConfigClient.RefreshPolicy {
        RemoteConfigClient.RefreshPolicy(
            isLowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled,
            isConstrainedNetwork: NetworkConstraintMonitor.shared.isConstrained
        )
    }

    // MARK: - Kullanıcı ayarı (RC-FR-054)

    private static let metricsEnabledKey = "huzur.metrics.userEnabled.v1"

    /// "Anonim kullanım istatistiği" anahtarı. Açık soru 1 karara bağlanana kadar varsayılan kapalıdır.
    static var metricsEnabled: Bool {
        get { groupDefaults.bool(forKey: metricsEnabledKey) }
        set { groupDefaults.set(newValue, forKey: metricsEnabledKey) }
    }
}

/// Düşük Veri Modu'nu (`NWPath.isConstrained`) izler (RC-FR-062).
final class NetworkConstraintMonitor: Sendable {
    static let shared = NetworkConstraintMonitor()

    private let monitor = NWPathMonitor()
    private let constrained = OSAllocatedUnfairLock(initialState: false)

    private init() {
        monitor.pathUpdateHandler = { [constrained] path in
            constrained.withLock { $0 = path.isConstrained }
        }
        monitor.start(queue: DispatchQueue(label: "com.huzur.app.network-constraint", qos: .utility))
    }

    var isConstrained: Bool { constrained.withLock { $0 } }
}

/// Ana ekrandaki kapatılabilir satırların kapatılma kayıtları (App Group; RC-FR-031, 035).
enum RemoteDismissals {
    private static let announcementsKey = "huzur.remote.dismissedAnnouncements.v1"
    private static let updateNoteKey = "huzur.remote.dismissedUpdateNote.v1"

    static var announcementIDs: Set<String> {
        get { Set(AppRemote.groupDefaults.stringArray(forKey: announcementsKey) ?? []) }
        set { AppRemote.groupDefaults.set(Array(newValue).sorted(), forKey: announcementsKey) }
    }

    /// Kapatılan güncelleme notunun ait olduğu en düşük desteklenen sürüm; yeni bir eşik gelirse not yeniden görünür.
    static var updateNoteVersion: String? {
        get { AppRemote.groupDefaults.string(forKey: updateNoteKey) }
        set { AppRemote.groupDefaults.set(newValue, forKey: updateNoteKey) }
    }
}

/// Listeden seçilmiş şehre uzak koordinat düzeltmesi (RC-FR-036). Cihaz konumu (plaka yok) değişmez.
enum CityCorrection {
    static func corrected(_ location: SavedLocation?, remote: EffectiveRemoteConfig) -> SavedLocation? {
        guard let location, let plate = location.plateCode,
              let bundled = TurkishCities.city(plateCode: plate) else { return nil }
        let city = remote.cities?.items.first { $0.plateCode == plate } ?? bundled
        var corrected = location.applyingCityOverrides(remote.cityOverrides, base: city.coordinates) ?? location
        corrected.name = city.name
        return corrected == location ? nil : corrected
    }

    /// Bu sürümden önce listeden seçilmiş şehir kaydına plaka kodu ekler: ad ve koordinat listedekiyle birebir aynıysa.
    static func migratingPlateCode(_ location: SavedLocation?) -> SavedLocation? {
        guard var location, location.plateCode == nil,
              let city = TurkishCities.all.first(where: {
                  $0.name == location.name && $0.baseCoordinates == location.coordinates
              })
        else { return nil }
        location.plateCode = city.plateCode
        return location
    }
}
