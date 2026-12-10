import Foundation

/// Yerel takvim günü (`yyyy-MM-dd`). Oluşturulduktan sonra saat diliminden bağımsızdır. (NT-FR-013, AC-3)
public struct DayKey: Hashable, Comparable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// `date`'in `timeZone`'daki takvim günü.
    public init(date: Date, timeZone: TimeZone = .current) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    /// `yyyy-MM-dd` metninden; geçersizse `nil`.
    public init?(string: String) {
        let parts = string.split(separator: "-")
        guard parts.count == 3, let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]),
              (1...12).contains(m), (1...31).contains(d) else { return nil }
        self.init(year: y, month: m, day: d)
    }

    public var description: String { String(format: "%04d-%02d-%02d", year, month, day) }

    private static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    private var utcNoon: Date {
        Self.utc.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    /// `days` gün sonrası (negatifse öncesi).
    public func adding(days: Int) -> DayKey {
        DayKey(date: Self.utc.date(byAdding: .day, value: days, to: utcNoon)!, timeZone: Self.utc.timeZone)
    }

    /// `self`'ten `other`'a gün farkı.
    public func days(to other: DayKey) -> Int {
        Self.utc.dateComponents([.day], from: utcNoon, to: other.utcNoon).day!
    }

    public static func < (lhs: DayKey, rhs: DayKey) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}

extension DayKey: Codable, CodingKeyRepresentable {
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let key = DayKey(string: raw) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Geçersiz gün: \(raw)")
        }
        self = key
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }

    public var codingKey: CodingKey { DayCodingKey(stringValue: description) }

    public init?<T: CodingKey>(codingKey: T) {
        self.init(string: codingKey.stringValue)
    }

    private struct DayCodingKey: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }
}

/// Kılınan farz namaz işaretleri. İşaretlenmemiş vakitler kazaya eklenmez. (NT-FR-010…014)
public struct PrayerLog: Codable, Equatable, Sendable {
    /// Saklanan en fazla gün sayısı (NT-NFR-003).
    public static let retentionDays = 400
    /// Geriye dönük işaretlenebilir gün sayısı, bugün dahil (NT-FR-012).
    public static let editableDays = 30

    public var days: [DayKey: Set<ObligatoryPrayer>]
    /// Takibin açıldığı gün; istatistik paydası bundan öncesini saymaz (NT-FR-030).
    public var trackingStartedOn: DayKey?

    public init(days: [DayKey: Set<ObligatoryPrayer>] = [:], trackingStartedOn: DayKey? = nil) {
        self.days = days
        self.trackingStartedOn = trackingStartedOn
    }

    private enum CodingKeys: String, CodingKey { case days, trackingStartedOn }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        days = try c.decodeIfPresent([DayKey: Set<ObligatoryPrayer>].self, forKey: .days) ?? [:]
        trackingStartedOn = try c.decodeIfPresent(DayKey.self, forKey: .trackingStartedOn)
    }

    public func isPerformed(_ prayer: ObligatoryPrayer, on day: DayKey) -> Bool {
        days[day]?.contains(prayer) ?? false
    }

    /// İşareti açar/kapatır; yeni durumu döner.
    @discardableResult
    public mutating func toggle(_ prayer: ObligatoryPrayer, on day: DayKey) -> Bool {
        var set = days[day] ?? []
        let performed: Bool
        if set.contains(prayer) {
            set.remove(prayer)
            performed = false
        } else {
            set.insert(prayer)
            performed = true
        }
        days[day] = set.isEmpty ? nil : set
        return performed
    }

    /// Bugün dahil son `keepingLast` gün dışındaki işaretleri siler (NT-NFR-003, AC-6).
    public mutating func prune(keepingLast: Int = PrayerLog.retentionDays, today: DayKey) {
        let oldest = today.adding(days: -(keepingLast - 1))
        days = days.filter { $0.key >= oldest }
    }

    /// Gelecek gün olmaz; bugünse vakit girmiş olmalı; geçmişte en fazla son 30 gün (bugün dahil). (NT-FR-011, 012, AC-2)
    public static func canMark(_ prayer: ObligatoryPrayer, on day: DayKey, now: Date, schedule: PrayerSchedule) -> Bool {
        let today = DayKey(date: now, timeZone: schedule.calculator.timeZone)
        if day > today { return false }
        if day < today.adding(days: -(editableDays - 1)) { return false }
        if day < today { return true }
        return schedule.day(now)[prayer.timeKey] <= now
    }

    public func canMark(_ prayer: ObligatoryPrayer, on day: DayKey, now: Date, schedule: PrayerSchedule) -> Bool {
        Self.canMark(prayer, on: day, now: now, schedule: schedule)
    }
}
