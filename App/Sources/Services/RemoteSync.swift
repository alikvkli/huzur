import Foundation
import VakitKit
import Network
import os

/// Uygulama genelinde tek `RemoteSync` örneği ve çalışma zamanı bağlantıları (RC-T30, RC-FR-060…064).
///
/// - Taban adresler yalnızca `Info.plist`'tedir (`VakitRemoteBaseURL`, `API_BASE_URL`; xcconfig'ten gelir).
/// - Konum, şehir ya da kimlik hiçbir isteğe girmez (Anayasa I).
enum AppRemote {
    static let endpoints: RemoteEndpoints = {
        #if DEBUG
        if UITestSupport.stubsRemoteConfig {
            return RemoteEndpoints(configBaseURL: nil, metricsBaseURL: nil)
        }
        #endif
        return RemoteEndpoints(infoDictionary: Bundle.main.infoDictionary)
    }()

    static let appVersion = AppVersion.current

    @MainActor
    static func makeHatimGroups() -> HatimGroupModel {
        #if DEBUG
        if UITestSupport.stubsRemoteConfig {
            let store = HatimGroupStore()
            HatimGroupFixture.seed(store)
            return HatimGroupModel(service: HatimGroupFixture.service, store: store,
                                   credentialStore: HatimGroupFixture.credentials)
        }
        #endif
        // Sunucu, metrikle aynı API köküdür (sözleşme §11.1).
        return HatimGroupModel(service: endpoints.metricsBaseURL.map { HatimGroupClient(apiBaseURL: $0) },
                               store: HatimGroupStore(), credentialStore: HatimGroupKeychain())
    }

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

    /// Önbellekten etkin değerleri yükler.
    static func loadEffective() -> EffectiveRemoteConfig {
        #if DEBUG
        if UITestSupport.stubsRemoteConfig { return UITestSupport.remoteFixture ?? .empty }
        #endif
        return EffectiveRemoteConfig.load(cache: cache)
    }

    static func bootstrap(onProgress: RemoteConfigClient.ProgressHandler?) async -> RemoteConfigClient.RefreshOutcome {
        #if DEBUG
        if UITestSupport.isRemoteOffline { return .init(status: .failed(.offline)) }
        #endif
        return await sync.bootstrap(onProgress: onProgress)
    }

    static var isResourceConstrained: Bool {
        ProcessInfo.processInfo.isLowPowerModeEnabled || NetworkConstraintMonitor.shared.isConstrained
    }

    // MARK: - Kullanıcı ayarı (RC-FR-054)

    private static let metricsEnabledKey = "vakit.metrics.userEnabled.v1"

    /// "Anonim kullanım istatistiği" anahtarı. Varsayılan açıktır; kullanıcı Ayarlar'dan kapatabilir (Anayasa I.2).
    static var metricsEnabled: Bool {
        get { groupDefaults.object(forKey: metricsEnabledKey) as? Bool ?? true }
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
        monitor.start(queue: DispatchQueue(label: "com.cloudkit.vakit.app.network-constraint", qos: .utility))
    }

    var isConstrained: Bool { constrained.withLock { $0 } }
}

/// Ana ekrandaki kapatılabilir satırların kapatılma kayıtları (App Group; RC-FR-031, 035).
enum RemoteDismissals {
    private static let announcementsKey = "vakit.remote.dismissedAnnouncements.v1"
    private static let updateNoteKey = "vakit.remote.dismissedUpdateNote.v1"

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
              let city = remote.cities?.items.first(where: { $0.plateCode == plate })
        else { return nil }
        var corrected = location.applyingCityOverrides(remote.cityOverrides, base: city.coordinates) ?? location
        corrected.name = city.name
        return corrected == location ? nil : corrected
    }

    /// Bu sürümden önce listeden seçilmiş şehir kaydına plaka kodu ekler: ad ve koordinat listedekiyle birebir aynıysa.
    static func migratingPlateCode(_ location: SavedLocation?, cities: [TurkishCity]) -> SavedLocation? {
        guard var location, location.plateCode == nil,
              let city = cities.first(where: {
                  $0.name == location.name && $0.baseCoordinates == location.coordinates
              })
        else { return nil }
        location.plateCode = city.plateCode
        return location
    }
}
