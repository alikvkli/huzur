import Foundation

/// Gün → sayaç tablosu; yalnızca cihazda tutulur (RC-FR-051, RC-FR-053).
///
/// Saf değer türüdür: ağ, saat ya da disk bilmez. Gün hesabı ve kalıcılık `MetricsClient`'tadır.
public struct MetricsStore: Codable, Sendable, Equatable {
    /// Bir sayacın alabileceği en büyük değer (sözleşme §4: 0–1000).
    public static let maxValue = 1000
    /// Bugünden bu kadar gün öncesine kadar olan günler saklanır; daha eskisi atılır.
    public static let retentionDays = 7

    private var days: [MetricsDay: [MetricsCounter: Int]]
    /// Durum sayaçlarının bilinen son değeri; yeni bir gün açılırken devralınır.
    private var lastStates: [MetricsCounter: Int]
    /// Son gönderim denemesinin yapıldığı yerel gün (günde en fazla bir istek).
    public private(set) var lastAttemptDay: MetricsDay?

    public init() {
        days = [:]
        lastStates = [:]
        lastAttemptDay = nil
    }

    /// Kayıtlı günler, eskiden yeniye.
    public var recordedDays: [MetricsDay] { days.keys.sorted() }

    /// Tamamlanmış (bugünden önceki) günler, eskiden yeniye.
    public func pendingDays(before today: MetricsDay) -> [MetricsDay] {
        recordedDays.filter { $0 < today }
    }

    /// Günün sayaçları; izin listesindeki her anahtar bulunur, kaydı olmayan 0'dır.
    public func counters(for day: MetricsDay) -> [MetricsCounter: Int] {
        let stored = days[day] ?? [:]
        return Dictionary(uniqueKeysWithValues: MetricsCounter.allCases.map { ($0, stored[$0] ?? 0) })
    }

    /// Olay sayacını artırır; 0–1000 aralığına kırpılır. Durum sayaçlarında ve negatif artışta etkisizdir.
    public mutating func increment(_ counter: MetricsCounter, by amount: Int = 1, on day: MetricsDay) {
        guard !counter.isState, amount > 0 else { return }
        openDay(day)
        let current = days[day]?[counter] ?? 0
        days[day]?[counter] = min(Self.maxValue, current + min(amount, Self.maxValue))
    }

    /// Durum sayacını 0/1 olarak ayarlar. Olay sayaçlarında etkisizdir.
    public mutating func setState(_ counter: MetricsCounter, _ isOn: Bool, on day: MetricsDay) {
        guard counter.isState else { return }
        openDay(day)
        let value = isOn ? 1 : 0
        days[day]?[counter] = value
        lastStates[counter] = value
    }

    /// Bugünden `retentionDays` günden eski günleri atar (yerel takvim).
    public mutating func trim(today: MetricsDay) {
        let cutoff = today.adding(days: -Self.retentionDays)
        days = days.filter { $0.key >= cutoff }
    }

    /// Günü siler (gönderildi ya da sunucu reddetti).
    public mutating func remove(_ day: MetricsDay) {
        days[day] = nil
    }

    /// Bu yerel günde gönderim denendiğini işaretler.
    public mutating func markAttempt(on day: MetricsDay) {
        lastAttemptDay = day
    }

    /// Bekleyen tüm sayaçları ve bilinen durumları siler (ayar kapatıldı, RC-FR-054).
    public mutating func clear() {
        self = MetricsStore()
    }

    private mutating func openDay(_ day: MetricsDay) {
        guard days[day] == nil else { return }
        days[day] = lastStates
    }
}

/// `MetricsStore`'un kalıcı saklama yeri.
public protocol MetricsPersistence: Sendable {
    /// Kayıtlı depo; yoksa ya da çözülemiyorsa boş depo.
    func load() -> MetricsStore
    func save(_ store: MetricsStore)
}

/// App Group `UserDefaults` üzerinde JSON olarak saklama.
public struct UserDefaultsMetricsPersistence: MetricsPersistence {
    public static let defaultKey = "huzur.metrics.store.v1"

    /// `UserDefaults` belgelenmiş olarak iş parçacığı güvenlidir.
    nonisolated(unsafe) private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults, key: String = Self.defaultKey) {
        self.defaults = defaults
        self.key = key
    }

    public func load() -> MetricsStore {
        guard let data = defaults.data(forKey: key),
              let store = try? JSONDecoder().decode(MetricsStore.self, from: data)
        else { return MetricsStore() }
        return store
    }

    public func save(_ store: MetricsStore) {
        guard let data = try? JSONEncoder().encode(store) else { return }
        defaults.set(data, forKey: key)
    }
}
