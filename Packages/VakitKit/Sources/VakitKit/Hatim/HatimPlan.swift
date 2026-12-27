public enum HatimStatus: Codable, Equatable, Sendable {
    case complete
    case notStarted(startsOn: DayKey)
    case active(HatimDay)
    case expired(remaining: Int)
    case open(next: Int)
}

public struct HatimDay: Codable, Equatable, Sendable {
    public let dayNumber: Int
    public let totalDays: Int
    public let endsOn: DayKey
    public let todayJuz: [Int]
    public let todayRemaining: Int
    public let carriedOver: Int
}

public enum HatimPlan: Sendable {
    public static func expected(day g: Int, of total: Int, juz: Int = Hatim.juzCount) -> Int {
        guard total > 0 else { return 0 }
        return juz * min(total, max(0, g)) / total
    }

    /// HT-FR-004: Mukabele tarihleri her hesapta güncel takvimden alınır.
    static func period(for hatim: Hatim, calendar: RamadanCalendar) -> (start: DayKey, end: DayKey)? {
        switch hatim.term {
        case .open: return nil
        case .until(let end): return (hatim.replan?.from ?? hatim.startedOn, end)
        case .ramadan(let year):
            let period = calendar.period(hijriYear: year)
            return (DayKey(period.start), DayKey(period.end))
        }
    }

    public static func status(for hatim: Hatim, today: DayKey, calendar: RamadanCalendar) -> HatimStatus {
        let read = hatim.completed
        guard !hatim.isComplete else { return .complete }
        guard let (start, end) = period(for: hatim, calendar: calendar) else {
            guard let next = Hatim.juzRange.first(where: { !read.contains($0) }) else { return .complete }
            return .open(next: next)
        }
        if today < start { return .notStarted(startsOn: start) }
        if today > end { return .expired(remaining: Hatim.juzCount - read.count) }

        let total = start.days(to: end) + 1
        let day = start.days(to: today) + 1
        let base = hatim.replan?.readCount ?? 0
        let prior = base + expected(day: day - 1, of: total, juz: Hatim.juzCount - base)
        let target = base + expected(day: day, of: total, juz: Hatim.juzCount - base)
        // HT-FR-020…022: Kişisel hedefte okuma sırası serbesttir.
        let juz = hatim.isRamadan ? Array((prior + 1)..<(target + 1)) : []
        let remaining = hatim.isRamadan ? juz.filter { !read.contains($0) }.count : max(0, target - read.count)
        let carried = hatim.isRamadan ? prior - read.filter { $0 <= prior }.count : max(0, prior - read.count)
        return .active(HatimDay(dayNumber: day, totalDays: total, endsOn: end, todayJuz: juz,
                                todayRemaining: remaining, carriedOver: carried))
    }

    public static func primaryJuz(for hatim: Hatim, today: DayKey, calendar: RamadanCalendar) -> Int? {
        if !hatim.isRamadan { return Hatim.juzRange.first { !hatim.completed.contains($0) } }
        guard case let .active(day) = status(for: hatim, today: today, calendar: calendar) else { return nil }
        return day.todayJuz.first { !hatim.completed.contains($0) }
    }
}
