import Foundation

public extension HatimGroup {
    func lastDay(calendar: RamadanCalendar) -> DayKey? {
        switch term {
        case .open:
            return nil
        case .until(let end):
            return end
        case .ramadan(let hijriYear):
            return DayKey(calendar.period(hijriYear: hijriYear).end)
        }
    }

    func isExpired(on today: DayKey, calendar: RamadanCalendar) -> Bool {
        guard let end = lastDay(calendar: calendar) else { return false }
        return today > end
    }

    func canStartRound(on today: DayKey, calendar: RamadanCalendar) -> Bool {
        if case .open = term { return true }
        return isComplete || isExpired(on: today, calendar: calendar)
    }
}
