import Foundation

/// Namaz ve kaza takibinin kalıcı durumu. Ayarlardan bağımsız silinebilir. (NT-FR-001, 002)
public struct TrackingState: Codable, Equatable, Sendable {
    /// Kayıtlı durum yoksa `TrackingStore.load` açık başlatır; kapatmak veriyi silmez (NT-FR-001).
    public var enabled: Bool
    public var log: PrayerLog
    public var qada: QadaLedger

    public init(enabled: Bool = false, log: PrayerLog = PrayerLog(), qada: QadaLedger = QadaLedger()) {
        self.enabled = enabled
        self.log = log
        self.qada = qada
    }

    private enum CodingKeys: String, CodingKey { case enabled, log, qada }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
        log = try c.decodeIfPresent(PrayerLog.self, forKey: .log) ?? PrayerLog()
        qada = try c.decodeIfPresent(QadaLedger.self, forKey: .qada) ?? QadaLedger()
    }

    /// Açarken takip başlangıç günü yoksa bugüne ayarlanır.
    public mutating func setEnabled(_ on: Bool, today: DayKey) {
        enabled = on
        if on, log.trackingStartedOn == nil { log.trackingStartedOn = today }
    }
}

/// App Group üzerinde `tracking.state.v1` anahtarında saklanan takip deposu.
public struct TrackingStore: @unchecked Sendable {
    public static let key = "tracking.state.v1"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults? = UserDefaults(suiteName: SettingsStore.appGroup)) {
        self.defaults = defaults ?? .standard
    }

    /// İlk kurulumda takip açık başlar ve başlangıç günü bugündür (NT-FR-001).
    /// Yüklerken 400 günden eski işaretler atılır (NT-NFR-003, AC-6).
    public func load(today: DayKey = DayKey(date: Date())) -> TrackingState {
        guard let data = defaults.data(forKey: Self.key),
              var state = try? JSONDecoder().decode(TrackingState.self, from: data)
        else {
            var initial = TrackingState()
            initial.setEnabled(true, today: today)
            return initial
        }
        let dayCount = state.log.days.count
        state.log.prune(today: today)
        if state.log.days.count != dayCount { save(state) }
        return state
    }

    public func save(_ state: TrackingState) {
        if let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: Self.key)
        }
    }

    /// İşaretleri ve kaza sayılarını siler; açık/kapalı tercihi korunur (NT-FR-002).
    /// Takip açıksa istatistik paydası bugünden yeniden başlar.
    @discardableResult
    public func deleteAll(today: DayKey = DayKey(date: Date())) -> TrackingState {
        let enabled = load(today: today).enabled
        let fresh = TrackingState(enabled: enabled, log: PrayerLog(trackingStartedOn: enabled ? today : nil))
        save(fresh)
        return fresh
    }
}
