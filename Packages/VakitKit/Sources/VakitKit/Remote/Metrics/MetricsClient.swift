import Foundation
import os

/// `flushIfDue` turunun sonucu.
public enum MetricsFlushOutcome: Sendable, Equatable {
    /// Kullanıcı ayarı ya da `flags.metrics` kapalı; bekleyen sayaçlar silindi.
    case disabled
    /// Düşük Veri / Düşük Güç modu; hiçbir şey gönderilmedi, sayaçlar saklandı.
    case constrained
    /// Bu yerel günde zaten bir gönderim denendi.
    case alreadyAttemptedToday
    /// Gönderilecek tamamlanmış gün yok.
    case nothingPending
    /// Gün gönderildi (2xx) ve silindi.
    case sent(MetricsDay)
    /// Sunucu `429` dışında `4xx` ile reddetti; gün silindi.
    case rejected(MetricsDay, status: Int)
    /// Geçici HTTP veya ağ hatası; gün sonraki güne saklandı.
    case retained(MetricsDay)
}

/// Anonim metrik gövdesi (sözleşme §4). Başka alan eklenmez (RC-FR-052).
struct MetricsPayload: Encodable, Sendable {
    let day: String
    let appVersion: String
    let osMajor: Int
    let platform: String
    let counters: [String: Int]
}

/// Anonim, günlük toplu sayaç istemcisi (RC-FR-050…056, Anayasa I).
///
/// Gönderilen tek şey: yerel gün, uygulama sürümü, ana iOS sürümü, platform (`"ios"`) ve izin listesindeki sayaçlar.
/// Tanımlayıcı, konum, şehir, cihaz modeli, dil, çerez ya da zaman damgası gönderilmez.
public actor MetricsClient {
    private let endpoint: URL
    private let appVersion: AppVersion
    private let osMajor: Int
    private let timeZone: TimeZone
    private let session: URLSession
    private let persistence: any MetricsPersistence
    private var store: MetricsStore

    private static let logger = Logger(subsystem: "com.cloudkit.vakit.kit", category: "metrics")
    /// İstek zaman aşımı (saniye).
    static let timeout: TimeInterval = 15

    /// - Parameters:
    ///   - apiBaseURL: `API_BASE_URL` (Info.plist anahtarı; adres koda yazılmaz). Uç: `{API_BASE_URL}/public/v1/metrics`.
    ///   - timeZone: Gün hesabı için saat dilimi (sözleşme §7.1: Türkiye yerel takvimi).
    public init(
        apiBaseURL: URL,
        appVersion: AppVersion,
        osMajor: Int = ProcessInfo.processInfo.operatingSystemVersion.majorVersion,
        timeZone: TimeZone = TimeZone(identifier: "Europe/Istanbul")!,
        session: URLSession = MetricsClient.makeSession(),
        persistence: any MetricsPersistence
    ) {
        self.endpoint = apiBaseURL.appending(path: "public/v1/metrics")
        self.appVersion = appVersion
        self.osMajor = osMajor
        self.timeZone = timeZone
        self.session = session
        self.persistence = persistence
        self.store = persistence.load()
    }

    /// Anonim oturum: kalıcı çerez, kimlik bilgisi ve önbellek yok (RC-FR-002).
    public static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.allowsConstrainedNetworkAccess = false
        configuration.timeoutIntervalForRequest = timeout
        return URLSession(configuration: configuration)
    }

    /// Kalıcı deponun anlık kopyası (test ve Ayarlar listesi için).
    public var snapshot: MetricsStore { store }

    /// Olay sayacını artırır. Ayar ya da bayrak kapalıysa sayım yapılmaz ve bekleyenler silinir.
    public func record(_ counter: MetricsCounter, now: Date = .now, enabled: Bool, flagEnabled: Bool) {
        guard allowed(enabled: enabled, flagEnabled: flagEnabled) else { return }
        store.increment(counter, on: MetricsDay(date: now, timeZone: timeZone))
        persistence.save(store)
    }

    /// Durum sayacını ayarlar. Ayar ya da bayrak kapalıysa sayım yapılmaz ve bekleyenler silinir.
    public func setState(_ counter: MetricsCounter, _ isOn: Bool, now: Date = .now, enabled: Bool, flagEnabled: Bool) {
        guard allowed(enabled: enabled, flagEnabled: flagEnabled) else { return }
        store.setState(counter, isOn, on: MetricsDay(date: now, timeZone: timeZone))
        persistence.save(store)
    }

    /// Bekleyen tüm sayaçları siler (kullanıcı ayarı kapattı, RC-FR-054).
    public func clear() {
        store.clear()
        persistence.save(store)
    }

    /// Uygunsa en eski tamamlanmış günü gönderir. Yerel gün başına en fazla bir istek (RC-FR-052, 053).
    ///
    /// - Parameters:
    ///   - enabled: Ayarlar'daki "Anonim kullanım istatistiği" anahtarı.
    ///   - flagEnabled: Etkin `config.flags.metrics`.
    ///   - isConstrained: Düşük Veri ya da Düşük Güç modu (RC-FR-062).
    @discardableResult
    public func flushIfDue(now: Date = .now, enabled: Bool, flagEnabled: Bool, isConstrained: Bool) async -> MetricsFlushOutcome {
        guard allowed(enabled: enabled, flagEnabled: flagEnabled) else { return .disabled }

        let today = MetricsDay(date: now, timeZone: timeZone)
        let before = store
        store.trim(today: today)
        defer { if store != before { persistence.save(store) } }

        guard !isConstrained else { return .constrained }
        if let last = store.lastAttemptDay, last >= today { return .alreadyAttemptedToday }
        guard let day = store.pendingDays(before: today).first else { return .nothingPending }

        // Deneme, ağ beklenmeden işaretlenir: aktör yeniden girişinde ikinci tur istek atmaz.
        store.markAttempt(on: today)
        persistence.save(store)

        let outcome = await send(day: day, counters: store.counters(for: day))
        switch outcome {
        case .sent, .rejected:
            store.remove(day)
        default:
            break
        }
        return outcome
    }

    // MARK: - Özel

    private func allowed(enabled: Bool, flagEnabled: Bool) -> Bool {
        guard enabled, flagEnabled else {
            if store != MetricsStore() { clear() }
            return false
        }
        return true
    }

    private func send(day: MetricsDay, counters: [MetricsCounter: Int]) async -> MetricsFlushOutcome {
        let payload = MetricsPayload(
            day: day.rawValue,
            appVersion: appVersion.description,
            osMajor: osMajor,
            platform: "ios",
            counters: Dictionary(uniqueKeysWithValues: counters.map { ($0.key.rawValue, $0.value) })
        )
        var request = URLRequest(url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: Self.timeout)
        request.httpMethod = "POST"
        request.httpShouldHandleCookies = false
        request.allowsConstrainedNetworkAccess = false
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            request.httpBody = try encoder.encode(payload)
            let (_, response) = try await session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            switch status {
            case 200..<300: return .sent(day)
            case 400..<500 where status != 429:
                Self.logger.notice("Metrik gönderimi reddedildi: HTTP \(status, privacy: .public)")
                return .rejected(day, status: status)
            default:
                Self.logger.notice("Metrik gönderimi ertelendi: HTTP \(status, privacy: .public)")
                return .retained(day)
            }
        } catch {
            Self.logger.notice("Metrik gönderimi ertelendi: ağ hatası")
            return .retained(day)
        }
    }
}
