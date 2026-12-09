import Foundation

// Kerahat vakitleri — yalnızca hesaplama katmanı (specs/007-kerahat, #35).
// Süreler dini hükümdür: #39 ilmi incelemesi olmadan kullanıcıya gösterilmez.

/// Kerahat aralığının türü. (KR-FR-001)
public enum KerahatKind: String, CaseIterable, Codable, Sendable {
    /// Güneş doğduktan sonra.
    case afterSunrise
    /// İstiva: Öğle vaktinden hemen önce.
    case beforeNoon
    /// Güneş batmadan önce (Akşam vaktinden önce).
    case beforeSunset
}

/// Yarı açık kerahat aralığı: `[start, end)`.
public struct KerahatInterval: Sendable, Hashable {
    public let kind: KerahatKind
    public let start: Date
    public let end: Date

    public init(kind: KerahatKind, start: Date, end: Date) {
        self.kind = kind
        self.start = start
        self.end = end
    }

    public func contains(_ date: Date) -> Bool { start <= date && date < end }
}

/// Kerahat süreleri (dakika). Süresi 0 olan tür üretilmez. (KR-FR-002)
public struct KerahatConfiguration: Codable, Sendable, Hashable {
    public var afterSunriseMinutes: Int
    public var beforeNoonMinutes: Int
    public var beforeSunsetMinutes: Int

    public init(
        afterSunriseMinutes: Int = 45, // #39 ilmi inceleme bekliyor
        beforeNoonMinutes: Int = 10, // #39 ilmi inceleme bekliyor
        beforeSunsetMinutes: Int = 45 // #39 ilmi inceleme bekliyor
    ) {
        self.afterSunriseMinutes = afterSunriseMinutes
        self.beforeNoonMinutes = beforeNoonMinutes
        self.beforeSunsetMinutes = beforeSunsetMinutes
    }

    public static let `default` = CalcBundle.bundled?.kerahat ?? KerahatConfiguration()
}

/// Bir andaki kerahat durumu. (KR-FR-003)
public enum KerahatStatus: Sendable, Hashable {
    /// Şu an bu aralığın içindeyiz.
    case inside(KerahatInterval)
    /// Kerahat yok; `next` sıradaki aralık (verilen günlerde yoksa `nil`).
    case outside(next: KerahatInterval?)

    public var isKerahat: Bool {
        if case .inside = self { return true }
        return false
    }

    /// İçerideyken bitişe kalan tam dakika (yukarı yuvarlanır, en az 1); dışarıdaysa `nil`.
    public func remainingMinutes(at date: Date) -> Int? {
        guard case .inside(let interval) = self else { return nil }
        let seconds = interval.end.timeIntervalSince(date)
        return max(1, Int((seconds / 60).rounded(.up)))
    }
}

/// Mevcut vakit modelinden kerahat aralıklarını türeten saf hesaplayıcı. (KR-NFR-001)
public struct KerahatCalculator: Sendable {
    public var configuration: KerahatConfiguration

    public init(configuration: KerahatConfiguration = .default) {
        self.configuration = configuration
    }

    /// Bir günün kerahat aralıkları, kronolojik ve çakışmasız. (KR-FR-001, 002, 004, 005)
    public func intervals(for day: DayPrayerTimes) -> [KerahatInterval] {
        let sunrise = day[.gunes], noon = day[.ogle], sunset = day[.aksam]
        // Sırası bozuk vakitlerde (kutup bölgesi vb.) hüküm üretmeyiz.
        guard sunrise < noon, noon < sunset else { return [] }

        let c = configuration
        var raw: [KerahatInterval] = []
        if c.afterSunriseMinutes > 0 {
            raw.append(.init(kind: .afterSunrise, start: sunrise, end: sunrise + minutes(c.afterSunriseMinutes)))
        }
        if c.beforeNoonMinutes > 0 {
            raw.append(.init(kind: .beforeNoon, start: noon - minutes(c.beforeNoonMinutes), end: noon))
        }
        if c.beforeSunsetMinutes > 0 {
            raw.append(.init(kind: .beforeSunset, start: sunset - minutes(c.beforeSunsetMinutes), end: sunset))
        }

        // Çakışmada sonraki aralığın başlangıcı öncekinin bitişine çekilir; boş kalan atılır.
        // Böylece kerahat kapsamı (birleşim) korunur, yalnızca tür etiketi öncekinde kalır.
        var result: [KerahatInterval] = []
        for interval in raw.sorted(by: { $0.start < $1.start }) {
            let start = max(interval.start, result.last?.end ?? interval.start)
            if start < interval.end {
                result.append(.init(kind: interval.kind, start: start, end: interval.end))
            }
        }
        return result
    }

    /// Verilen günlerin aralıklarına göre `date` anındaki durum. (KR-FR-003)
    public func status(at date: Date, days: [DayPrayerTimes]) -> KerahatStatus {
        let all = days.flatMap(intervals(for:)).sorted { $0.start < $1.start }
        if let current = all.first(where: { $0.contains(date) }) { return .inside(current) }
        return .outside(next: all.first(where: { $0.start > date }))
    }

    /// `schedule` ile dün, bugün ve yarının aralıklarına bakar; gece yarısını aşar.
    public func status(at date: Date, schedule: PrayerSchedule) -> KerahatStatus {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = schedule.calculator.timeZone
        let yesterday = calendar.date(byAdding: DateComponents(day: -1, hour: 12), to: calendar.startOfDay(for: date))!
        return status(at: date, days: schedule.days(from: yesterday, count: 3))
    }

    private func minutes(_ value: Int) -> TimeInterval { TimeInterval(value * 60) }
}
