import Foundation
import os

/// Yenileme turunun tümünü başarısız kılan hatalar. Kullanıcıya gösterilmez (RC-NFR-005).
public enum RemoteConfigError: Error, Sendable, Equatable {
    /// Ağ yok ya da sunucuya ulaşılamıyor.
    case offline
    /// Manifest ya da tur zaman aşımı (RC-FR-004).
    case timeout
    /// Tur iptal edildi (ör. arka plan görevinin süresi doldu, RC-FR-061).
    case cancelled
    /// Diğer `URLError` kodları.
    case network(code: Int)
    /// Manifest isteği `200`/`304` dışında yanıt aldı.
    case httpStatus(Int)
    /// Yanıt HTTP değil ya da beklenmeyen biçimde (ör. ETag gönderilmeden `304`).
    case invalidResponse
    /// Manifest imza/şema doğrulamasından geçmedi (RC-FR-005…007).
    case manifest(SignatureVerificationError)
    /// Önbelleğe yazılamadı.
    case storage
}

/// Tek bir `kind`'ın reddedilme nedeni. Diğer `kind`'ları etkilemez (RC-FR-012).
public enum BundleRejection: Sendable, Equatable {
    /// `sha256` 64 karakter küçük harf hex değil (RC-FR-008, RC-FR-073).
    case invalidSHA256Format
    /// Sürüm önbellektekinden düşük (RC-FR-010, geri yürütme koruması).
    case rollback(cachedVersion: Int, offeredVersion: Int)
    /// Aynı sürüm numarası farklı `sha256` ile geldi (RC-FR-010).
    case versionReuse(version: Int)
    /// `minAppVersion` uygulama sürümünden büyük (RC-FR-009).
    case requiresNewerApp(minAppVersion: String)
    /// İndirilen baytların SHA-256'sı manifest'le uyuşmuyor (RC-FR-008).
    case hashMismatch
    /// Paket şeması çözülemedi (RC-FR-011).
    case invalidContent
}

/// Etkin değerler değiştiğinde yayılan olay (RC-FR-025).
public struct RemoteValuesChange: Sendable, Equatable {
    public let kinds: Set<BundleKind>
    public let values: RemoteValues
}

/// Varsayılan paket doğrulayıcıları. Tipli paket modelleri (Faz C, #56) kendi doğrulayıcılarını bağlar.
public enum RemoteBundleValidation {
    /// Gövde geçerli bir JSON nesnesiyse kabul eder (RC-FR-011'in asgari koşulu).
    public static let isJSONObject: RemoteConfigClient.BundleValidator = { _, data in
        guard let root = try? CanonicalJSON.parseRoot(from: data), case .object = root else { return false }
        return true
    }
}

/// İmzalı manifest ve paketleri `PUBLIC_BASE_URL` altından indiren, doğrulayan ve önbelleğe yazan istemci
/// (sözleşme §3, RC-FR-001…012, 023, 062, 063).
///
/// - Yalnızca `URLSession` ve yalnızca `{baseURL}/v1/manifest.json` ile `{baseURL}/v1/bundles/{kind}/{version}.json`
///   istenir; API çağrısı yoktur. İstekler anonimdir (RC-FR-002).
/// - Tur önce ağ aşamasını (manifest + paketler, bellekte) tamamlar, sonra önbelleğe yazar. Zaman aşımı ya da
///   iptal ağ aşamasında olursa hiçbir şey yazılmaz ve etkin değerler değişmez (RC-FR-004).
/// - Aynı anda tek tur çalışır; eşzamanlı `refresh()` çağrıları süren turu bekler (RC-FR-063).
/// - Vakit hesabı ve bildirim planlaması bu türü çağırmaz (RC-FR-024).
public actor RemoteConfigClient {
    public typealias BundleValidator = @Sendable (BundleKind, Data) -> Bool

    /// İstek ve tur zaman aşımları (RC-FR-004).
    public struct Timeouts: Sendable, Equatable {
        public var manifest: TimeInterval
        public var bundle: TimeInterval
        public var round: TimeInterval

        public init(manifest: TimeInterval, bundle: TimeInterval, round: TimeInterval) {
            self.manifest = manifest
            self.bundle = bundle
            self.round = round
        }

        /// Manifest 10 sn, paket başına 15 sn, tüm tur 30 sn.
        public static let standard = Timeouts(manifest: 10, bundle: 15, round: 30)
    }

    /// Bir yenileme turunun sonucu.
    public struct RefreshOutcome: Sendable, Equatable {
        public enum Status: Sendable, Equatable {
            /// Sunucu `304` döndü; önbellek güncel.
            case notModified
            /// Yeni manifest doğrulandı ve işlendi.
            case checked
            /// Tur başarısız; önbellek ve etkin değerler değişmedi.
            case failed(RemoteConfigError)
        }

        public var status: Status
        /// Kabul edilip önbelleğe yazılan `kind`'lar.
        public var updated: Set<BundleKind>
        /// Reddedilen `kind`'lar ve nedenleri.
        public var rejected: [BundleKind: BundleRejection]
        /// Bu turda indirilemeyen ya da politika gereği ertelenen `kind`'lar; sonraki turda yeniden denenir.
        public var deferred: Set<BundleKind>
        /// Bu turda ezan sesi değişti (çağıran bildirim/alarm planını yeniden kurar).
        public var adhanChanged = false
        var deferredForConnectivity = false

        public var isOffline: Bool { status == .failed(.offline) || deferredForConnectivity }

        public init(
            status: Status,
            updated: Set<BundleKind> = [],
            rejected: [BundleKind: BundleRejection] = [:],
            deferred: Set<BundleKind> = []
        ) {
            self.status = status
            self.updated = updated
            self.rejected = rejected
            self.deferred = deferred
        }

        public static func failed(_ error: RemoteConfigError) -> RefreshOutcome {
            RefreshOutcome(status: .failed(error))
        }

        public var succeeded: Bool {
            if case .failed = status { return false }
            return true
        }
    }

    public struct BundleProgress: Equatable, Sendable {
        public let completed: Int
        public let total: Int

        public init(completed: Int, total: Int) {
            self.completed = completed
            self.total = total
        }
    }

    public typealias ProgressHandler = @Sendable (BundleProgress) -> Void

    private struct ActiveRound {
        let id: UUID
        let task: Task<RefreshOutcome, Never>
        var progress: BundleProgress?
        var observers: [ProgressHandler]
    }

    private static let logger = Logger(subsystem: "com.cloudkit.vakit.app", category: "RemoteConfig")

    private let baseURL: URL
    private let cache: RemoteCache
    private let verifier: SignatureVerifier
    private let appVersion: AppVersion
    private let session: URLSession
    private let timeouts: Timeouts
    private let validator: BundleValidator
    private let now: @Sendable () -> Date

    private var currentRound: ActiveRound?
    private var subscribers: [UUID: AsyncStream<RemoteValuesChange>.Continuation] = [:]

    /// - Parameters:
    ///   - baseURL: `PUBLIC_BASE_URL` (xcconfig → `Info.plist`; RC-FR-001). Yalnızca `https`.
    ///   - session: Verilmezse `makeSessionConfiguration(timeouts:)` ile anonim oturum kurulur.
    ///   - validator: Paket şeması doğrulayıcısı (RC-FR-011); tipli modeller Faz C'de bağlanır.
    public init(
        baseURL: URL,
        cache: RemoteCache,
        verifier: SignatureVerifier,
        appVersion: AppVersion,
        session: URLSession? = nil,
        timeouts: Timeouts = .standard,
        validator: @escaping BundleValidator = RemoteBundleValidation.isJSONObject,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        precondition(baseURL.scheme == "https", "Uzak yapılandırma yalnızca https üzerinden indirilir.")
        self.baseURL = baseURL
        self.cache = cache
        self.verifier = verifier
        self.appVersion = appVersion
        self.session = session ?? URLSession(configuration: Self.makeSessionConfiguration(timeouts: timeouts))
        self.timeouts = timeouts
        self.validator = validator
        self.now = now
    }

    /// Panel dosyası (ör. ezan sesi; §8.5) indirir: anonim oturum, yalnızca 200 kabul edilir.
    public func downloadFile(_ url: URL) async throws -> Data {
        // Yalnızca taban adresin scheme/host/port'u; yönlendirme izlenmez.
        guard url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeouts.bundle)
        // Etkin ezan sesi de config paketi gibi Düşük Veri Modu'nda güncellenir (RC-FR-062).
        request.allowsConstrainedNetworkAccess = true
        let (data, response) = try await session.data(for: request, delegate: NoRedirectDelegate())
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    /// Anonim oturum yapılandırması (RC-FR-002): ephemeral, çerez/kimlik deposu yok, HTTP önbelleği yok
    /// (ETag'i istemci kendisi yönetir), ek başlık yok.
    public static func makeSessionConfiguration(timeouts: Timeouts = .standard) -> URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpAdditionalHeaders = nil
        configuration.waitsForConnectivity = false
        configuration.timeoutIntervalForRequest = max(timeouts.manifest, timeouts.bundle)
        configuration.timeoutIntervalForResource = timeouts.round
        return configuration
    }

    // MARK: - Genel API

    /// Bir yenileme turu çalıştırır; süren bir tur varsa onu bekler (RC-FR-063).
    ///
    /// Çağıranın görevinin iptali turu iptal etmez (tur diğer bekleyenlerle paylaşılır); turu durdurmak için `cancel()`.
    public func refresh() async -> RefreshOutcome {
        await refresh(onProgress: nil)
    }

    /// İndirilecek paket sayısını ve önbelleğe başarıyla yazılan paketleri bildirir.
    /// Süren tura katılan gözlemciye önce varsa son ilerleme değeri verilir.
    public func refresh(onProgress: ProgressHandler?) async -> RefreshOutcome {
        await refresh(deferredKinds: [], onProgress: onProgress)
    }

    func refresh(deferredKinds: Set<BundleKind>, onProgress: ProgressHandler?) async -> RefreshOutcome {
        if let currentRound {
            if let onProgress {
                self.currentRound?.observers.append(onProgress)
                if let progress = currentRound.progress { onProgress(progress) }
            }
            return await currentRound.task.value
        }
        let id = UUID()
        let task = Task { () -> RefreshOutcome in
            let outcome = await self.performRound(deferredKinds: deferredKinds)
            self.finishRound(id)
            return outcome
        }
        currentRound = ActiveRound(id: id, task: task, observers: onProgress.map { [$0] } ?? [])
        return await task.value
    }

    /// Süren turu iptal eder; ağ aşamasındaysa hiçbir şey yazılmaz (RC-FR-061).
    public func cancel() {
        currentRound?.task.cancel()
    }

    /// Önbellekten etkin değerler; ağsız (RC-FR-023).
    public func currentValues() -> RemoteValues {
        RemoteValues.load(cache: cache, appVersion: appVersion, verifier: verifier)
    }

    /// Son başarılı manifest denetimi (`200` ya da `304`); ön plan eşiği/geri çekilme için (RC-FR-060, 064).
    public func lastCheckedAt() -> Date? {
        cache.loadIndex().lastCheckedAt
    }

    /// Etkin değerler her değiştiğinde olay yayan akış (RC-FR-025).
    public func changes() -> AsyncStream<RemoteValuesChange> {
        let (stream, continuation) = AsyncStream.makeStream(
            of: RemoteValuesChange.self,
            bufferingPolicy: .bufferingNewest(1)
        )
        let id = UUID()
        subscribers[id] = continuation
        continuation.onTermination = { [weak self] _ in
            Task { await self?.removeSubscriber(id) }
        }
        return stream
    }

    // MARK: - Tur

    private func finishRound(_ id: UUID) {
        if currentRound?.id == id {
            currentRound = nil
        }
    }

    private func reportProgress(_ progress: BundleProgress) {
        currentRound?.progress = progress
        for observer in currentRound?.observers ?? [] {
            observer(progress)
        }
    }

    private func removeSubscriber(_ id: UUID) {
        subscribers[id] = nil
    }

    private func performRound(deferredKinds: Set<BundleKind>) async -> RefreshOutcome {
        var index = cache.loadIndex()
        let previousManifestData = cache.manifestData()
        let previousManifest = previousManifestData.flatMap { try? verifier.verify(manifestData: $0) }
        let proofs = cache.verifiedProofs(index: index, verifier: verifier)
        index.bundles = index.bundles.filter { kind, entry in
            previousManifest?.bundles[kind] == entry || proofs[kind]?.bundles[kind] == entry
        }

        let usableKinds = Set(index.bundles.compactMap { kind, entry -> BundleKind? in
            guard entry.isCompatible(with: appVersion),
                  let data = cache.bundleData(for: kind, index: index, removeCorruptFile: true),
                  validator(kind, data)
            else { return nil }
            return kind
        })
        let matchesLatestManifest = previousManifest?.bundles.allSatisfy { kind, entry in
            !entry.isCompatible(with: appVersion) || (usableKinds.contains(kind) && index.bundles[kind] == entry)
        } ?? false
        let etag = (index.appVersion == appVersion.description && matchesLatestManifest
                    && usableKinds.count == index.bundles.count) ? cache.etag() : nil
        let round = NetworkRound(
            baseURL: baseURL,
            session: session,
            verifier: verifier,
            appVersion: appVersion,
            timeouts: timeouts,
            validator: validator,
            index: index,
            usableKinds: usableKinds,
            deferredKinds: deferredKinds,
            etag: etag
        )

        let result: NetworkRound.Result
        do {
            result = try await withTimeout(timeouts.round) {
                try await round.run { completed, total in
                    await self.reportProgress(BundleProgress(completed: completed, total: total))
                }
            }
            try Task.checkCancellation()
        } catch {
            let mapped = Self.map(error)
            Self.logger.notice("Uzak yapılandırma turu başarısız: \(String(describing: mapped), privacy: .private)")
            return .failed(mapped)
        }
        return commit(result, index: index, previousManifest: previousManifest, previousManifestData: previousManifestData)
    }

    /// Ağ aşaması bittikten sonra önbelleğe yazar: önce paketler, sonra dizin, en son manifest (RC-FR-021).
    private func commit(
        _ result: NetworkRound.Result,
        index: RemoteCache.Index,
        previousManifest: Manifest?,
        previousManifestData: Data?
    ) -> RefreshOutcome {
        var newIndex = index
        newIndex.lastCheckedAt = now()

        guard case .checked(let checked) = result else {
            do { try cache.commit(newIndex) } catch { return .failed(.storage) }
            return RefreshOutcome(status: .notModified)
        }

        var updated: Set<BundleKind> = []
        var deferred = checked.deferred
        for accepted in checked.accepted {
            do {
                try cache.storeBundle(accepted.data, kind: accepted.kind, entry: accepted.entry)
                newIndex.bundles[accepted.kind] = accepted.entry
                updated.insert(accepted.kind)
            } catch {
                deferred.insert(accepted.kind)
            }
        }
        newIndex.appVersion = appVersion.description
        newIndex.proofs = newIndex.proofs.filter { newIndex.bundles[$0.key] != nil }
        for (kind, entry) in newIndex.bundles {
            if checked.manifest.bundles[kind] == entry {
                newIndex.proofs[kind] = checked.manifestData
            } else if previousManifest?.bundles[kind] == entry {
                newIndex.proofs[kind] = previousManifestData
            }
        }

        do {
            try cache.commit(newIndex)
            // Ertelenen paketler için sonraki tur manifesti yeniden alır.
            try cache.storeManifest(checked.manifestData, etag: deferred.isEmpty ? checked.etag : nil)
        } catch {
            return .failed(.storage)
        }

        for (kind, rejection) in checked.rejected {
            Self.logger.notice(
                "Paket reddedildi: \(kind.rawValue, privacy: .private) — \(String(describing: rejection), privacy: .private)"
            )
        }

        if !updated.isEmpty {
            let change = RemoteValuesChange(kinds: updated, values: currentValues())
            for continuation in subscribers.values {
                continuation.yield(change)
            }
        }

        var outcome = RefreshOutcome(status: .checked, updated: updated, rejected: checked.rejected, deferred: deferred)
        outcome.deferredForConnectivity = checked.deferredForConnectivity
        return outcome
    }

    static func map(_ error: Error) -> RemoteConfigError {
        if let error = error as? RemoteConfigError { return error }
        if error is CancellationError { return .cancelled }
        if let error = error as? URLError {
            switch error.code {
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff, .callIsActive:
                return .offline
            case .timedOut:
                return .timeout
            case .cancelled:
                return .cancelled
            default:
                return .network(code: error.code.rawValue)
            }
        }
        return .network(code: URLError.Code.unknown.rawValue)
    }
}

// MARK: - Ağ aşaması

/// Bir turun ağ aşaması: önbelleğe dokunmaz, sonuçları bellekte döner.
private struct NetworkRound: Sendable {
    struct Accepted: Sendable {
        let kind: BundleKind
        let entry: BundleEntry
        let data: Data
    }

    struct Checked: Sendable {
        let manifest: Manifest
        let manifestData: Data
        let etag: String?
        let total: Int
        let accepted: [Accepted]
        let rejected: [BundleKind: BundleRejection]
        let deferred: Set<BundleKind>
        let deferredForConnectivity: Bool
    }

    enum Result: Sendable {
        case notModified
        case checked(Checked)
    }

    private enum Download: Sendable {
        case accepted(Data)
        case rejected(BundleRejection)
        case transientFailure(isOffline: Bool)
    }

    let baseURL: URL
    let session: URLSession
    let verifier: SignatureVerifier
    let appVersion: AppVersion
    let timeouts: RemoteConfigClient.Timeouts
    let validator: RemoteConfigClient.BundleValidator
    let index: RemoteCache.Index
    let usableKinds: Set<BundleKind>
    let deferredKinds: Set<BundleKind>
    let etag: String?

    /// `onProgress(completed, total)`: manifest denetlenince (0, toplam), sonra her paket indirilip doğrulandıkça.
    func run(onProgress: @Sendable (Int, Int) async -> Void) async throws -> Result {
        var request = URLRequest(
            url: baseURL.appending(path: "v1/manifest.json"),
            cachePolicy: .reloadIgnoringLocalCacheData,
            timeoutInterval: timeouts.manifest
        )
        request.allowsConstrainedNetworkAccess = true
        if let etag {
            request.setValue(etag, forHTTPHeaderField: "If-None-Match")
        }
        let (data, response) = try await fetch(request, timeout: timeouts.manifest)

        switch response.statusCode {
        case 304:
            guard etag != nil else { throw RemoteConfigError.invalidResponse }
            await onProgress(0, 0)
            return .notModified
        case 200:
            break
        default:
            throw RemoteConfigError.httpStatus(response.statusCode)
        }

        let manifest: Manifest
        do {
            manifest = try verifier.verify(manifestData: data)
        } catch let error as SignatureVerificationError {
            throw RemoteConfigError.manifest(error)
        }

        var rejected: [BundleKind: BundleRejection] = [:]
        var deferred: Set<BundleKind> = []
        var deferredForConnectivity = false
        var pending: [(BundleKind, BundleEntry)] = []

        for kind in BundleKind.allCases {
            guard let entry = manifest.bundles[kind] else { continue }
            guard entry.hasValidSHA256 else {
                rejected[kind] = .invalidSHA256Format
                continue
            }
            if let cached = index.bundles[kind] {
                if entry.version < cached.version {
                    rejected[kind] = .rollback(cachedVersion: cached.version, offeredVersion: entry.version)
                    continue
                }
                if entry.version == cached.version {
                    if entry.sha256 != cached.sha256 {
                        rejected[kind] = .versionReuse(version: entry.version)
                        continue
                    }
                    if usableKinds.contains(kind) { continue }
                }
            }
            guard entry.isCompatible(with: appVersion) else {
                rejected[kind] = .requiresNewerApp(minAppVersion: entry.minAppVersion)
                continue
            }
            if deferredKinds.contains(kind) {
                deferred.insert(kind)
                continue
            }
            pending.append((kind, entry))
        }

        try Task.checkCancellation()
        await onProgress(0, pending.count)

        let downloads = await withTaskGroup(of: (BundleKind, BundleEntry, Download).self) { group in
            for (kind, entry) in pending {
                group.addTask { (kind, entry, await download(kind, entry)) }
            }
            var results: [(BundleKind, BundleEntry, Download)] = []
            var completed = 0
            for await result in group {
                results.append(result)
                if case .accepted = result.2 {
                    completed += 1
                    await onProgress(completed, pending.count)
                }
            }
            return results
        }
        try Task.checkCancellation()

        var accepted: [Accepted] = []
        for (kind, entry, download) in downloads {
            switch download {
            case .accepted(let data):
                accepted.append(Accepted(kind: kind, entry: entry, data: data))
            case .rejected(let rejection):
                rejected[kind] = rejection
            case .transientFailure(let isOffline):
                deferred.insert(kind)
                deferredForConnectivity = deferredForConnectivity || isOffline
            }
        }

        return .checked(Checked(
            manifest: manifest,
            manifestData: data,
            etag: response.value(forHTTPHeaderField: "ETag"),
            total: pending.count,
            accepted: accepted,
            rejected: rejected,
            deferred: deferred,
            deferredForConnectivity: deferredForConnectivity
        ))
    }

    private func download(_ kind: BundleKind, _ entry: BundleEntry) async -> Download {
        var request = URLRequest(
            url: baseURL.appending(path: "v1/bundles/\(kind.rawValue)/\(entry.version).json"),
            cachePolicy: .reloadIgnoringLocalCacheData,
            timeoutInterval: timeouts.bundle
        )
        request.allowsConstrainedNetworkAccess = true
        do {
            let (data, response) = try await fetch(request, timeout: timeouts.bundle)
            guard response.statusCode == 200 else { return .transientFailure(isOffline: false) }
            guard SHA256Hex.matches(data, expectedHex: entry.sha256) else { return .rejected(.hashMismatch) }
            guard validator(kind, data) else { return .rejected(.invalidContent) }
            return .accepted(data)
        } catch {
            return .transientFailure(isOffline: RemoteConfigClient.map(error) == .offline)
        }
    }

    private func fetch(_ request: URLRequest, timeout: TimeInterval) async throws -> (Data, HTTPURLResponse) {
        let session = self.session
        let (data, response) = try await withTimeout(timeout) { try await session.data(for: request) }
        guard let http = response as? HTTPURLResponse else { throw RemoteConfigError.invalidResponse }
        return (data, http)
    }
}

/// Panel dosyalarının (tebrik görseli ve videosu, sözleşme §9) anonim indiricisi. Yalnızca taban adresin
/// altındaki yolları ister; yönlendirme izlemez. Doğrulama ve önbellek `GreetingFileStore`'dadır.
public struct RemoteFileDownloader: Sendable {
    /// İndirilen geçici dosya; çağıran taşır ya da siler.
    struct Download: Sendable {
        let file: URL
        /// Sunucu istenen aralığı `206` ile döndü; `false` ise dosyanın tamamıdır.
        let isPartial: Bool
    }

    public let baseURL: URL
    private let session: URLSession

    public init(baseURL: URL, session: URLSession? = nil) {
        precondition(baseURL.scheme == "https", "Dosyalar yalnızca https üzerinden indirilir.")
        self.baseURL = baseURL
        if let session {
            self.session = session
        } else {
            let configuration = RemoteConfigClient.makeSessionConfiguration()
            // Video paket turundan uzun sürebilir: 15 sn veri gelmezse ya da toplam 5 dakikada kesilir.
            configuration.timeoutIntervalForRequest = 15
            configuration.timeoutIntervalForResource = 300
            self.session = URLSession(configuration: configuration)
        }
    }

    func url(for path: String) -> URL {
        baseURL.appending(path: path)
    }

    /// - Parameter range: `bytes=` aralığı (ör. `0-1023` ya da `1024-`); `nil` ise dosyanın tamamı.
    func download(_ path: String, range: String? = nil, allowsConstrainedAccess: Bool = true) async throws -> Download {
        var request = URLRequest(url: url(for: path), cachePolicy: .reloadIgnoringLocalCacheData)
        request.allowsConstrainedNetworkAccess = allowsConstrainedAccess
        if let range {
            request.setValue("bytes=\(range)", forHTTPHeaderField: "Range")
        }
        let (file, response) = try await session.download(for: request, delegate: NoRedirectDelegate())
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200:
            return Download(file: file, isPartial: false)
        case 206 where range != nil:
            return Download(file: file, isPartial: true)
        case let status:
            try? FileManager.default.removeItem(at: file)
            throw status.map(RemoteConfigError.httpStatus) ?? RemoteConfigError.invalidResponse
        }
    }
}

/// Yönlendirmeyi reddeder; 3xx yanıtı olduğu gibi döner ve çağıran tarafından hata sayılır.
private final class NoRedirectDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

/// İşlemi `seconds` içinde bitmezse `RemoteConfigError.timeout` ile iptal eder.
private func withTimeout<T: Sendable>(
    _ seconds: TimeInterval,
    _ operation: @escaping @Sendable () async throws -> T
) async throws -> T {
    try await withThrowingTaskGroup(of: T.self) { group in
        group.addTask { try await operation() }
        group.addTask {
            try await Task.sleep(for: .seconds(seconds))
            throw RemoteConfigError.timeout
        }
        defer { group.cancelAll() }
        guard let result = try await group.next() else { throw CancellationError() }
        return result
    }
}
