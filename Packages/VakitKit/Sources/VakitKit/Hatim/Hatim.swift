import Foundation

public enum HatimTerm: Codable, Equatable, Sendable {
    case ramadan(hijriYear: Int)
    case until(DayKey)
    case open

    var isValid: Bool {
        switch self {
        case .ramadan(let year): (1...9999).contains(year)
        case .until(let end): CivilDate(strictISO: end.description) != nil
        case .open: true
        }
    }
}

public struct Hatim: Identifiable, Codable, Equatable, Sendable {
    public static let juzCount = 30
    static let juzRange = 1...juzCount

    public let id: UUID
    public var name: String? {
        didSet { name = Self.cleanName(name) }
    }
    public let startedOn: DayKey
    public private(set) var term: HatimTerm
    /// Bitiş tarihi sonradan değiştiyse hedefin yeniden dağıtıldığı an (HT-FR-027).
    public private(set) var replan: Replan?
    public private(set) var completed: Set<Int>

    public struct Replan: Codable, Equatable, Sendable {
        public let from: DayKey
        public let readCount: Int
    }

    public init(id: UUID = UUID(), name: String? = nil, startedOn: DayKey, term: HatimTerm, completed: Set<Int> = []) {
        self.id = id
        self.name = Self.cleanName(name)
        self.startedOn = startedOn
        self.term = term
        self.completed = completed.filter(Self.juzRange.contains)
    }

    static func cleanName(_ name: String?) -> String? {
        guard let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return String(trimmed.prefix(40))
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let start = try c.decode(DayKey.self, forKey: .startedOn)
        let term = try c.decode(HatimTerm.self, forKey: .term)
        guard CivilDate(strictISO: start.description) != nil, term.isValid else {
            throw DecodingError.dataCorruptedError(forKey: .term, in: c, debugDescription: "Geçersiz hatim dönemi")
        }
        self.init(id: try c.decode(UUID.self, forKey: .id),
                  name: try? c.decode(String.self, forKey: .name),
                  startedOn: start, term: term,
                  completed: Set((try? c.decode([LossyElement<Int>].self, forKey: .completed))?.compactMap(\.value) ?? []))
        if case .until = term, let saved = try? c.decode(Replan.self, forKey: .replan),
           saved.from >= start, (0..<Self.juzCount).contains(saved.readCount) {
            replan = saved
        }
    }

    /// Kişisel hatmin süresini değiştirir. Yeni bitiş tarihinde kalan cüzler bugünden dağıtılır;
    /// önceki süreden borç taşınmaz (HT-FR-027).
    public mutating func setEnd(_ end: DayKey?, today: DayKey) {
        guard !isRamadan else { return }
        let updated = end.map(HatimTerm.until) ?? .open
        guard updated != term else { return }
        term = updated
        replan = end != nil && today > startedOn && !isComplete ? Replan(from: today, readCount: completed.count) : nil
    }

    public static func weeklyEnd(from start: DayKey) -> DayKey { start.adding(days: 6) }
    public static func monthlyEnd(from start: DayKey) -> DayKey { start.adding(days: 29) }

    public var isComplete: Bool { completed.count == Self.juzCount }
    public var isRamadan: Bool {
        if case .ramadan = term { return true }
        return false
    }

    public mutating func toggle(_ juz: Int) {
        if completed.remove(juz) == nil { markRead(juz) }
    }

    public mutating func markRead(_ juz: Int) {
        if Self.juzRange.contains(juz) { completed.insert(juz) }
    }

    /// HT-FR-011: Geri alma için yalnızca yeni işaretleri döndürür.
    @discardableResult
    public mutating func markThrough(_ juz: Int) -> Set<Int> {
        guard Self.juzRange.contains(juz) else { return [] }
        let added = Set(1...juz).subtracting(completed)
        completed.formUnion(added)
        return added
    }

    public mutating func unmark(_ set: Set<Int>) { completed.subtract(set) }
}
