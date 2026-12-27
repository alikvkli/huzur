import Foundation

public struct FinishedHatim: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let name: String?
    public let term: HatimTerm
    public let startedOn: DayKey
    public let finishedOn: DayKey

    public init(id: UUID, name: String? = nil, term: HatimTerm, startedOn: DayKey, finishedOn: DayKey) {
        self.id = id
        self.name = Hatim.cleanName(name)
        self.term = term
        self.startedOn = startedOn
        self.finishedOn = finishedOn
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let hatim = try Hatim(from: decoder)
        let end = try c.decode(DayKey.self, forKey: .finishedOn)
        guard CivilDate(strictISO: end.description) != nil else {
            throw DecodingError.dataCorruptedError(forKey: .finishedOn, in: c, debugDescription: "Geçersiz bitiş günü")
        }
        self.init(id: hatim.id, name: hatim.name, term: hatim.term, startedOn: hatim.startedOn, finishedOn: end)
    }
}

public struct HatimState: Codable, Equatable, Sendable {
    private static let historyLimit = 100
    public var enabled: Bool
    public var reminderEnabled: Bool
    public var reminderHour: Int {
        didSet { reminderHour = min(23, max(0, reminderHour)) }
    }
    public var reminderMinute: Int {
        didSet { reminderMinute = min(59, max(0, reminderMinute)) }
    }
    public private(set) var active: [Hatim] = []
    public private(set) var finished: [FinishedHatim]

    public init(enabled: Bool = true, reminderEnabled: Bool = false, reminderHour: Int = 21,
                reminderMinute: Int = 0, active: [Hatim] = [], finished: [FinishedHatim] = []) {
        self.enabled = enabled
        self.reminderEnabled = reminderEnabled
        self.reminderHour = min(23, max(0, reminderHour))
        self.reminderMinute = min(59, max(0, reminderMinute))
        self.finished = Array(finished.prefix(Self.historyLimit))
        for hatim in active { start(hatim) }
    }

    /// HT-NFR-005: Bozuk kayıt diğer hatimleri etkilemez.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            enabled: (try? c.decode(Bool.self, forKey: .enabled)) ?? true,
            reminderEnabled: (try? c.decode(Bool.self, forKey: .reminderEnabled)) ?? false,
            reminderHour: (try? c.decode(Int.self, forKey: .reminderHour)) ?? 21,
            reminderMinute: (try? c.decode(Int.self, forKey: .reminderMinute)) ?? 0,
            active: (try? c.decode([LossyElement<Hatim>].self, forKey: .active))?.compactMap(\.value) ?? [],
            finished: (try? c.decode([LossyElement<FinishedHatim>].self, forKey: .finished))?.compactMap(\.value) ?? []
        )
    }

    @discardableResult
    public mutating func start(_ hatim: Hatim) -> Bool {
        guard !active.contains(where: { $0.isRamadan == hatim.isRamadan || $0.id == hatim.id }) else { return false }
        active.append(hatim)
        return true
    }

    public func ramadanStartAvailableOn(today: DayKey, calendar: RamadanCalendar) -> DayKey {
        DayKey(calendar.currentOrNextPeriod(at: CivilDate(today)).start).adding(days: -30)
    }

    public func canStartRamadan(today: DayKey, calendar: RamadanCalendar) -> Bool {
        !active.contains(where: \.isRamadan) && today >= ramadanStartAvailableOn(today: today, calendar: calendar)
    }

    public static func isValidEnd(_ end: DayKey, today: DayKey) -> Bool {
        (today...today.adding(days: 365)).contains(end)
    }

    public mutating func update(id: UUID, _ mutate: (inout Hatim) -> Void) {
        guard let index = active.firstIndex(where: { $0.id == id }) else { return }
        var edited = active[index]
        mutate(&edited)
        guard edited.id == id, edited.isRamadan == active[index].isRamadan else { return }
        active[index] = edited
    }

    @discardableResult
    public mutating func finish(id: UUID, on day: DayKey) -> Bool {
        guard let index = active.firstIndex(where: { $0.id == id }), active[index].isComplete else { return false }
        let h = active.remove(at: index)
        finished.insert(FinishedHatim(id: id, name: h.name, term: h.term, startedOn: h.startedOn, finishedOn: day), at: 0)
        if finished.count > Self.historyLimit { finished.removeLast() }
        return true
    }

    /// Yanlış "Hatmi bitir" dokunuşunu geri alır; aynı türde yeni hatim başlamışsa etkisizdir (HT-FR-013).
    @discardableResult
    public mutating func undoFinish(id: UUID) -> Bool {
        guard let index = finished.firstIndex(where: { $0.id == id }) else { return false }
        let h = finished[index]
        let restored = Hatim(id: h.id, name: h.name, startedOn: h.startedOn, term: h.term, completed: Set(Hatim.juzRange))
        guard !active.contains(where: { $0.isRamadan == restored.isRamadan }) else { return false }
        finished.remove(at: index)
        active.append(restored)
        return true
    }

    public mutating func deleteActive(id: UUID) { active.removeAll { $0.id == id } }
    public mutating func deleteFinished(id: UUID) { finished.removeAll { $0.id == id } }
}

public struct HatimStore: @unchecked Sendable {
    public static let key = "hatim.state.v1"
    private let defaults: UserDefaults?

    public init(defaults: UserDefaults? = UserDefaults(suiteName: SettingsStore.appGroup)) {
        self.defaults = defaults
    }

    public func load() -> HatimState {
        guard let data = defaults?.data(forKey: Self.key),
              let state = try? JSONDecoder().decode(HatimState.self, from: data) else { return HatimState() }
        return state
    }

    public func save(_ state: HatimState) {
        if let data = try? JSONEncoder().encode(state) { defaults?.set(data, forKey: Self.key) }
    }

    @discardableResult
    public func deleteAll() -> HatimState {
        let current = load()
        let fresh = HatimState(enabled: current.enabled, reminderEnabled: current.reminderEnabled,
                               reminderHour: current.reminderHour, reminderMinute: current.reminderMinute)
        save(fresh)
        return fresh
    }
}
