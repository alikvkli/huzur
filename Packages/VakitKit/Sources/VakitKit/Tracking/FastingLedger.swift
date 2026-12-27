import Foundation

/// Elle girilen kaza orucu borcu. Uygulama borç miktarını hesaplamaz. (KO-FR-010…013)
public struct FastingLedger: Codable, Equatable, Sendable {
    public static let maxCount = 9_999

    public var remaining: Int
    /// Miladi yıl anahtarı (yerel `yyyy`) → o yıl tutulan kaza orucu sayısı.
    public var performedByYear: [String: Int]

    public init(remaining: Int = 0, performedByYear: [String: Int] = [:]) {
        self.remaining = min(max(remaining, 0), Self.maxCount)
        self.performedByYear = performedByYear
    }

    private enum CodingKeys: String, CodingKey { case remaining, performedByYear }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawRemaining = try c.decodeIfPresent(Int.self, forKey: .remaining) ?? 0
        remaining = min(max(rawRemaining, 0), Self.maxCount)
        let rawYears = try c.decodeIfPresent([String: Int].self, forKey: .performedByYear) ?? [:]
        performedByYear = rawYears.mapValues { max($0, 0) }
    }

    public static func yearKey(for date: Date, timeZone: TimeZone = .current) -> String {
        String(format: "%04d", DayKey(date: date, timeZone: timeZone).year)
    }

    public func performed(inYearOf date: Date, timeZone: TimeZone = .current) -> Int {
        performedByYear[Self.yearKey(for: date, timeZone: timeZone)] ?? 0
    }

    /// Borcu elle ayarlar; 0…9999 aralığına sıkıştırır, yıl sayacına dokunmaz (KO-FR-010, 012).
    public mutating func set(to count: Int) {
        remaining = min(max(count, 0), Self.maxCount)
    }

    /// "1 kaza orucu tuttum": borç 0 ise etkisizdir (KO-FR-011, AC-2). Değişiklik olduysa `true`.
    @discardableResult
    public mutating func performOne(now: Date = Date(), timeZone: TimeZone = .current) -> Bool {
        guard remaining > 0 else { return false }
        remaining -= 1
        let key = Self.yearKey(for: now, timeZone: timeZone)
        performedByYear[key, default: 0] += 1
        return true
    }

    /// Yanlış dokunuşu geri alır: borç +1, bu yılın sayacı (varsa) −1 (KO-FR-011, AC-2).
    public mutating func undo(now: Date = Date(), timeZone: TimeZone = .current) {
        remaining = min(remaining + 1, Self.maxCount)
        let key = Self.yearKey(for: now, timeZone: timeZone)
        if let yearly = performedByYear[key], yearly > 0 {
            performedByYear[key] = yearly - 1
        }
    }
}
