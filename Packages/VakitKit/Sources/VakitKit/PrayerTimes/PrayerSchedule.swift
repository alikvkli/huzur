import Foundation

/// Bir konum ve ayarlar için çok günlük vakit takvimi. (US-1, US-5)
public struct PrayerSchedule: Sendable {
    public let calculator: PrayerTimeCalculator

    public init(calculator: PrayerTimeCalculator) {
        self.calculator = calculator
    }

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = calculator.timeZone
        return c
    }

    public func day(_ date: Date) -> DayPrayerTimes { calculator.times(on: date) }

    /// `from` gününden başlayarak `count` günün vakitleri.
    public func days(from date: Date, count: Int) -> [DayPrayerTimes] {
        let start = calendar.startOfDay(for: date)
        return (0..<count).map { offset in
            // Öğlen kullanmak DST geçişlerinde gün kaymasını önler.
            let noon = calendar.date(byAdding: DateComponents(day: offset, hour: 12), to: start)!
            return calculator.times(on: noon)
        }
    }

    /// `date`'ten sonraki ilk vakit (bugün veya yarın; kutup bölgelerinde gece yarısını aşan dünün yatsısı dahil).
    public func next(after date: Date) -> (prayer: Prayer, date: Date) {
        let yesterday = calendar.date(byAdding: DateComponents(day: -1, hour: 12), to: calendar.startOfDay(for: date))!
        for day in days(from: yesterday, count: 3) {
            if let hit = day.ordered.first(where: { $0.date > date }) { return hit }
        }
        preconditionFailure("Yarın mutlaka bir vakit vardır")
    }

    /// İçinde bulunulan vakit (ör. öğle ile ikindi arası → öğle). İmsaktan önce → dünün yatsısı.
    public func current(at date: Date) -> (prayer: Prayer, date: Date) {
        let yesterday = calendar.date(byAdding: DateComponents(day: -1, hour: 12), to: calendar.startOfDay(for: date))!
        let candidates = days(from: yesterday, count: 2).flatMap(\.ordered)
        return candidates.last(where: { $0.date <= date })!
    }
}
