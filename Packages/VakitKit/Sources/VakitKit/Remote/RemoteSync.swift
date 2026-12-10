import Foundation
import os

/// Ön plan yenileme eşiği ve ardışık başarısızlıkta geri çekilme (RC-FR-060, RC-FR-064).
///
/// - Başarılı denetimden sonra her ön plana gelişte tur yapılır (eşik yok). Manifest koşullu
///   istekle (ETag → 304) alındığından değişiklik yokken tur birkaç yüz bayttır; panelde açılıp
///   kapatılan özellikler uygulama bir sonraki açılışında yansır. Arka plan görevi ayrıca çalışır.
/// - Ardışık başarısızlıklarda son denemeden itibaren 15 dk → 30 dk → 1 sa … (üst sınır 6 sa).
/// - Saat geriye alınmışsa (referans gelecekteyse) tur beklenmeden yapılır.
public struct RemoteSyncSchedule: Codable, Sendable, Equatable {
    public static let foregroundInterval: TimeInterval = 0
    public static let failureBaseInterval: TimeInterval = 15 * 60
    public static let maxBackoff: TimeInterval = 6 * 3600

    public var lastAttemptAt: Date?
    public var lastSuccessAt: Date?
    public var consecutiveFailures: Int

    public init(lastAttemptAt: Date? = nil, lastSuccessAt: Date? = nil, consecutiveFailures: Int = 0) {
        self.lastAttemptAt = lastAttemptAt
        self.lastSuccessAt = lastSuccessAt
        self.consecutiveFailures = consecutiveFailures
    }

    /// Ardışık başarısızlık sayısına göre bekleme: 0 → yok, 1 → 15 dk, 2 → 30 dk, … üst sınır 6 sa.
    public var waitInterval: TimeInterval {
        guard consecutiveFailures > 0 else { return Self.foregroundInterval }
        let exponent = min(consecutiveFailures - 1, 16)
        return min(Self.failureBaseInterval * pow(2, Double(exponent)), Self.maxBackoff)
    }

    /// Sonraki ön plan turunun en erken zamanı; hiç tur yapılmadıysa `nil` (hemen).
    public var nextEligibleDate: Date? {
        let reference = consecutiveFailures > 0 ? lastAttemptAt : lastSuccessAt
        return reference.map { $0.addingTimeInterval(waitInterval) }
    }

    public func isDue(at now: Date) -> Bool {
        let reference = consecutiveFailures > 0 ? lastAttemptAt : lastSuccessAt
        guard let reference, let next = nextEligibleDate else { return true }
        if reference > now { return true }
        return now >= next
    }

    public mutating func recordSuccess(at date: Date) {
        lastAttemptAt = date
        lastSuccessAt = date
        consecutiveFailures = 0
    }

    public mutating func recordFailure(at date: Date) {
        lastAttemptAt = date
        consecutiveFailures += 1
    }
}

/// `RemoteSyncSchedule`'ın kalıcı saklama yeri.
public protocol RemoteSyncStateStore: Sendable {
    func load() -> RemoteSyncSchedule
    func save(_ schedule: RemoteSyncSchedule)
}

/// `UserDefaults` üzerinde JSON olarak saklama.
public struct UserDefaultsRemoteSyncStateStore: RemoteSyncStateStore {
    public static let defaultKey = "vakit.remoteSync.schedule.v1"

    /// `UserDefaults` belgelenmiş olarak iş parçacığı güvenlidir.
    nonisolated(unsafe) private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults, key: String = Self.defaultKey) {
        self.defaults = defaults
        self.key = key
    }

    public func load() -> RemoteSyncSchedule {
        guard let data = defaults.data(forKey: key),
              let schedule = try? JSONDecoder().decode(RemoteSyncSchedule.self, from: data)
        else { return RemoteSyncSchedule() }
        return schedule
    }

    public func save(_ schedule: RemoteSyncSchedule) {
        guard let data = try? JSONEncoder().encode(schedule) else { return }
        defaults.set(data, forKey: key)
    }
}

/// Uzak yapılandırma turunu ve metrik gönderimini çalışma zamanına bağlayan koordinatör (RC-FR-060…064).
///
/// - Taban adres boşsa ilgili istemci hiç kurulmaz: hiçbir istek yapılmaz.
/// - Ön plan tetiği her açılışta çalışır, yalnızca başarısızlık geri çekilmesine uyar; arka plan görevi (≈12 sa) eşiksiz çalışır.
/// - Metrik gönderimi yenileme turundan sonra denenir; `config.flags.metrics` ve kullanıcı ayarı ikisi de açık olmalıdır.
/// - Çağıran görev iptal edilirse süren uzak tur iptal edilir (RC-FR-061).
public actor RemoteSync {
    public enum Trigger: Sendable, Equatable {
        case foreground
        case background
    }

    public enum RefreshResult: Sendable, Equatable {
        /// `VakitRemoteBaseURL` boş; istek yapılmadı.
        case disabled
        /// Ön plan eşiği/geri çekilme dolmadı.
        case notDue(next: Date)
        /// Başka bir tur sürüyor.
        case alreadyRunning
        /// Tur başlamadan çağıran iptal edildi.
        case cancelled
        case ran(RemoteConfigClient.RefreshOutcome)
    }

    private static let logger = Logger(subsystem: "com.cloudkit.vakit.app", category: "RemoteSync")

    private let client: RemoteConfigClient?
    private let metrics: MetricsClient?
    private let cache: RemoteCache?
    private let appVersion: AppVersion
    private let verifier: SignatureVerifier
    private let adhan: (store: AdhanSoundStore, convert: AdhanSoundStore.Convert)?
    private let baseURL: URL?
    private let stateStore: any RemoteSyncStateStore
    private let now: @Sendable () -> Date

    private var schedule: RemoteSyncSchedule
    private var flags: FeatureFlags
    private var isRefreshing = false

    /// - Parameters:
    ///   - cache: App Group önbelleği; `nil` ise uzak yapılandırma kapalıdır.
    ///   - configSession / metricsSession: Test için; verilmezse istemcilerin anonim oturumları kullanılır.
    public init(
        endpoints: RemoteEndpoints,
        cache: RemoteCache?,
        appVersion: AppVersion,
        verifier: SignatureVerifier = TrustedKeys.production,
        stateStore: any RemoteSyncStateStore,
        metricsPersistence: any MetricsPersistence,
        adhanStore: AdhanSoundStore? = nil,
        adhanConvert: AdhanSoundStore.Convert? = nil,
        configSession: URLSession? = nil,
        metricsSession: URLSession? = nil,
        timeouts: RemoteConfigClient.Timeouts = .standard,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        if let base = endpoints.configBaseURL, let cache {
            client = RemoteConfigClient(
                baseURL: base,
                cache: cache,
                verifier: verifier,
                appVersion: appVersion,
                session: configSession,
                timeouts: timeouts,
                validator: RemoteBundleValidation.typed,
                now: now
            )
        } else {
            client = nil
        }
        if let base = endpoints.metricsBaseURL {
            metrics = MetricsClient(
                apiBaseURL: base,
                appVersion: appVersion,
                session: metricsSession ?? MetricsClient.makeSession(),
                persistence: metricsPersistence
            )
        } else {
            metrics = nil
        }
        self.cache = cache
        self.appVersion = appVersion
        self.verifier = verifier
        if let adhanStore, let adhanConvert { adhan = (adhanStore, adhanConvert) } else { adhan = nil }
        baseURL = endpoints.configBaseURL
        self.stateStore = stateStore
        self.now = now
        schedule = stateStore.load()
        flags = EffectiveRemoteConfig.load(cache: cache, appVersion: appVersion, verifier: verifier).flags
    }

    /// Uzak yapılandırma kapısı açık mı (taban adres ve önbellek var).
    public nonisolated var isConfigEnabled: Bool { client != nil }
    /// Metrik kapısı açık mı (`API_BASE_URL` dolu).
    public nonisolated var isMetricsEnabled: Bool { metrics != nil }

    public var currentSchedule: RemoteSyncSchedule { schedule }

    /// Etkin değerler değiştikçe olay yayan akış; uzak yapılandırma kapalıysa `nil` (RC-FR-025).
    public func changes() async -> AsyncStream<RemoteValuesChange>? {
        await client?.changes()
    }

    public func bootstrap() async -> RemoteConfigClient.RefreshOutcome {
        await bootstrap(onProgress: nil)
    }

    public func bootstrap(onProgress: RemoteConfigClient.ProgressHandler?) async -> RemoteConfigClient.RefreshOutcome {
        guard let client else { return .init(status: .failed(.storage)) }
        let outcome = await client.refresh(deferredKinds: [.days], onProgress: onProgress)
        flags = EffectiveRemoteConfig(values: await client.currentValues()).flags
        return outcome
    }

    /// Bir tur: önce uzak yapılandırma (uygunsa), sonra metrik gönderimi (RC-FR-060).
    @discardableResult
    public func run(
        trigger: Trigger,
        metricsEnabled: Bool,
        isResourceConstrained: Bool = false
    ) async -> RefreshResult {
        let result = await refreshIfDue(trigger: trigger, isResourceConstrained: isResourceConstrained)
        if !Task.isCancelled {
            await flushMetrics(enabled: metricsEnabled, isConstrained: isResourceConstrained)
        }
        return result
    }

    /// Yalnızca uzak yapılandırma turu.
    public func refreshIfDue(trigger: Trigger, isResourceConstrained: Bool = false) async -> RefreshResult {
        guard let client else { return .disabled }
        let startedAt = now()
        if trigger == .foreground, !schedule.isDue(at: startedAt) {
            return .notDue(next: schedule.nextEligibleDate ?? startedAt)
        }
        guard !isRefreshing else { return .alreadyRunning }
        guard !Task.isCancelled else { return .cancelled }

        isRefreshing = true
        defer { isRefreshing = false }

        var outcome = await withTaskCancellationHandler {
            await client.refresh()
        } onCancel: {
            Task { await client.cancel() }
        }

        switch outcome.status {
        case .failed(.cancelled):
            // İptal başarısızlık sayılmaz; geri çekilmeyi etkilemez.
            break
        case .failed:
            schedule.recordFailure(at: startedAt)
        case .checked, .notModified:
            schedule.recordSuccess(at: startedAt)
        }
        stateStore.save(schedule)

        if !outcome.updated.isEmpty {
            flags = EffectiveRemoteConfig.load(cache: cache, appVersion: appVersion, verifier: verifier).flags
        }
        if case .failed = outcome.status {} else {
            outcome.adhanChanged = await syncAdhanSound(allowDownload: !isResourceConstrained)
        }
        return .ran(outcome)
    }

    /// Panelden gelen ezan sesini indirir/çevirir (§8.5). Sonuç `AdhanSoundStore.currentName`'e yansır.
    @discardableResult
    func syncAdhanSound(allowDownload: Bool = true) async -> Bool {
        guard let adhan, let baseURL, let client, !Task.isCancelled else { return false }
        let audio = EffectiveRemoteConfig.load(cache: cache, appVersion: appVersion, verifier: verifier).config?.audio?.adhan
        return await adhan.store.update(
            audio: audio,
            baseURL: baseURL,
            allowDownload: allowDownload,
            fetch: { url in try await client.downloadFile(url) },
            convert: adhan.convert
        )
    }

    // MARK: - Metrik (RC-FR-050…056)

    /// Olay sayacı. `API_BASE_URL` boşsa ya da ayar/bayrak kapalıysa sayılmaz.
    public func record(_ counter: MetricsCounter, enabled: Bool) async {
        await metrics?.record(counter, now: now(), enabled: enabled, flagEnabled: flags.metrics)
    }

    /// Durum sayacı (0/1).
    public func setState(_ counter: MetricsCounter, _ isOn: Bool, enabled: Bool) async {
        await metrics?.setState(counter, isOn, now: now(), enabled: enabled, flagEnabled: flags.metrics)
    }

    /// Kullanıcı ayarı kapattı: bekleyen tüm sayaçlar silinir (RC-FR-054).
    public func clearMetrics() async {
        await metrics?.clear()
    }

    @discardableResult
    public func flushMetrics(enabled: Bool, isConstrained: Bool) async -> MetricsFlushOutcome? {
        guard let metrics else { return nil }
        let outcome = await metrics.flushIfDue(
            now: now(),
            enabled: enabled,
            flagEnabled: flags.metrics,
            isConstrained: isConstrained
        )
        Self.logger.debug("Metrik turu: \(String(describing: outcome), privacy: .private)")
        return outcome
    }
}
