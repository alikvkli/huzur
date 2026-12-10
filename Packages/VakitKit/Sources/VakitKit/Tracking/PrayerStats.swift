import Foundation

/// Son N gün için vakit başına kılınan gün sayısı; seri/rozet yok. (NT-FR-030, 032, AC-5)
public struct PrayerStats: Equatable, Sendable {
    public struct Count: Equatable, Sendable {
        public let performed: Int
        public let total: Int

        public init(performed: Int, total: Int) {
            self.performed = performed
            self.total = total
        }
    }

    public let perPrayer: [ObligatoryPrayer: Count]

    public var performed: Int { perPrayer.values.reduce(0) { $0 + $1.performed } }
    public var total: Int { perPrayer.values.reduce(0) { $0 + $1.total } }
    /// Toplam oran (0…1); payda 0 ise `nil`.
    public var ratio: Double? { total == 0 ? nil : Double(performed) / Double(total) }

    /// Bugün dahil son `lastDays` gün. Payda `trackingStartedOn`'dan önceki günleri saymaz.
    public init(log: PrayerLog, lastDays: Int, today: DayKey) {
        var first = today.adding(days: -(max(lastDays, 0) - 1))
        if let started = log.trackingStartedOn, started > first { first = started }
        let dayCount = max(first.days(to: today) + 1, 0)
        var result: [ObligatoryPrayer: Count] = [:]
        for prayer in ObligatoryPrayer.allCases {
            let performed = log.days.reduce(0) { acc, entry in
                acc + (entry.key >= first && entry.key <= today && entry.value.contains(prayer) ? 1 : 0)
            }
            result[prayer] = Count(performed: performed, total: dayCount)
        }
        perPrayer = result
    }
}
