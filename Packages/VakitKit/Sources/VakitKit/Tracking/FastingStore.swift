import Foundation

/// Oruç ve kaza orucu takibinin kalıcı durumu. Namaz takibinden bağımsızdır. (KO-FR-001, 002)
public struct FastingState: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var reminderEnabled: Bool
    public var ledger: FastingLedger
    public var log: FastingLog

    public init(
        enabled: Bool = true,
        reminderEnabled: Bool = false,
        ledger: FastingLedger = FastingLedger(),
        log: FastingLog = FastingLog()
    ) {
        self.enabled = enabled
        self.reminderEnabled = reminderEnabled
        self.ledger = ledger
        self.log = log
    }

    private enum CodingKeys: String, CodingKey { case enabled, reminderEnabled, ledger, log }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        reminderEnabled = try c.decodeIfPresent(Bool.self, forKey: .reminderEnabled) ?? false
        ledger = try c.decodeIfPresent(FastingLedger.self, forKey: .ledger) ?? FastingLedger()
        log = try c.decodeIfPresent(FastingLog.self, forKey: .log) ?? FastingLog()
    }

    /// Günü işaretler; borca bağlı gün `.fasted` olursa borç 1 azalır ve bağ kalkar. (KO-FR-022…024, AC-4, AC-5)
    public mutating func mark(_ mark: FastMark, on day: DayKey) {
        switch mark {
        case .fasted:
            log.marks[day] = .fasted
            if log.linkedDays.remove(day) != nil {
                ledger.remaining = max(0, ledger.remaining - 1)
            }
        case .missed:
            log.marks[day] = .missed
        }
    }

    /// İşareti kaldırır; gün borca bağlıysa borç 1 azalır ve bağ kalkar. (KO-FR-024, AC-5)
    public mutating func clearMark(on day: DayKey) {
        log.marks.removeValue(forKey: day)
        if log.linkedDays.remove(day) != nil {
            ledger.remaining = max(0, ledger.remaining - 1)
        }
    }

    /// `.missed` olan günü en fazla bir kez kaza borcuna ekler. (KO-FR-022, 023, AC-4)
    @discardableResult
    public mutating func addToDebt(_ day: DayKey) -> Bool {
        guard log.marks[day] == .missed,
              !log.linkedDays.contains(day),
              ledger.remaining < FastingLedger.maxCount
        else { return false }
        ledger.remaining += 1
        log.linkedDays.insert(day)
        return true
    }

    /// Son iki Ramazan dışındaki işaretleri siler; kaza borcuna dokunmaz. (KO-NFR-003, AC-10)
    public mutating func prune(today: DayKey, calendar: RamadanCalendar) {
        let latest = calendar.latestPeriod(onOrBefore: CivilDate(today))
        let previous = calendar.period(hijriYear: latest.hijriYear - 1)
        let cutoff = DayKey(previous.start).adding(days: -5)
        log.marks = log.marks.filter { $0.key >= cutoff }
        log.linkedDays = log.linkedDays.filter { $0 >= cutoff }
    }
}

/// App Group üzerinde `fasting.state.v1` anahtarında saklanan oruç takip deposu. (KO-FR-001, 002, KO-NFR-001)
public struct FastingStore: @unchecked Sendable {
    public static let key = "fasting.state.v1"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults? = UserDefaults(suiteName: SettingsStore.appGroup)) {
        self.defaults = defaults ?? .standard
    }

    /// Kayıt yoksa ya da tümden bozuksa açık varsayılan durumu döner. (KO-FR-001, KO-NFR-005)
    public func load() -> FastingState {
        guard let data = defaults.data(forKey: Self.key),
              let state = try? JSONDecoder().decode(FastingState.self, from: data)
        else {
            return FastingState()
        }
        return state
    }

    public func save(_ state: FastingState) {
        if let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: Self.key)
        }
    }

    /// Borcu, yıllık sayaçları ve işaretleri siler; açık/kapalı ve hatırlatma tercihini korur. (KO-FR-002, AC-10)
    @discardableResult
    public func deleteAll() -> FastingState {
        let current = load()
        let fresh = FastingState(enabled: current.enabled, reminderEnabled: current.reminderEnabled)
        save(fresh)
        return fresh
    }
}
