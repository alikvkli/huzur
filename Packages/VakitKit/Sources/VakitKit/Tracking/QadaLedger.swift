import Foundation

/// Elle girilen kaza borcu. Uygulama kaza miktarını hesaplamaz. (NT-FR-020…023, NT-FR-031)
public struct QadaLedger: Codable, Equatable, Sendable {
    public static let maxCount = 99_999

    public var remaining: [ObligatoryPrayer: Int]
    /// Ay anahtarı (yerel `yyyy-MM`) → o ay kılınan kaza sayısı.
    public var performedByMonth: [String: Int]

    public init(remaining: [ObligatoryPrayer: Int] = [:], performedByMonth: [String: Int] = [:]) {
        self.remaining = remaining
        self.performedByMonth = performedByMonth
    }

    private enum CodingKeys: String, CodingKey { case remaining, performedByMonth }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        remaining = try c.decodeIfPresent([ObligatoryPrayer: Int].self, forKey: .remaining) ?? [:]
        performedByMonth = try c.decodeIfPresent([String: Int].self, forKey: .performedByMonth) ?? [:]
    }

    public static func monthKey(for date: Date, timeZone: TimeZone = .current) -> String {
        let day = DayKey(date: date, timeZone: timeZone)
        return String(format: "%04d-%02d", day.year, day.month)
    }

    public func count(_ prayer: ObligatoryPrayer) -> Int { remaining[prayer] ?? 0 }

    public var total: Int { ObligatoryPrayer.allCases.reduce(0) { $0 + count($1) } }

    public func performed(inMonthOf date: Date, timeZone: TimeZone = .current) -> Int {
        performedByMonth[Self.monthKey(for: date, timeZone: timeZone)] ?? 0
    }

    /// Sayıyı elle ayarlar; 0…99999 aralığına sıkıştırılır (NT-FR-020, 022).
    public mutating func set(_ prayer: ObligatoryPrayer, to count: Int) {
        remaining[prayer] = min(max(count, 0), Self.maxCount)
    }

    /// "1 kaza kıldım": borç 0 ise etkisizdir (NT-FR-021, AC-4). Değişiklik olduysa `true`.
    @discardableResult
    public mutating func performOne(_ prayer: ObligatoryPrayer, now: Date = Date(), timeZone: TimeZone = .current) -> Bool {
        let current = count(prayer)
        guard current > 0 else { return false }
        remaining[prayer] = current - 1
        let key = Self.monthKey(for: now, timeZone: timeZone)
        performedByMonth[key, default: 0] += 1
        return true
    }

    /// Yanlış dokunuşu geri alır: borç +1, bu ayın sayacı (varsa) −1 (NT-FR-021, AC-4).
    public mutating func undo(_ prayer: ObligatoryPrayer, now: Date = Date(), timeZone: TimeZone = .current) {
        remaining[prayer] = min(count(prayer) + 1, Self.maxCount)
        let key = Self.monthKey(for: now, timeZone: timeZone)
        if let monthly = performedByMonth[key], monthly > 0 {
            performedByMonth[key] = monthly - 1
        }
    }
}
