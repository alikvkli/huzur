import Foundation

/// `ramadan` paketi (sözleşme §3.2). Yalnızca onaylı ve geçerli kayıtlar tutulur. (RC-FR-033, 073)
public struct RamadanBundle: RemoteBundle, Hashable {
    public static let kind = BundleKind.ramadan

    public enum SpecialDayKey: String, Sendable, Hashable, Decodable {
        case kadir, arife, bayram
    }

    /// Bir hicri yılın Ramazan kaydı.
    ///
    /// `start` 1 Ramazan, `end` Ramazan'dan sonraki ilk gündür (Bayram); `end − start` = Ramazan'ın gün sayısı (29–30).
    /// Bu yorum RC-FR-033'teki "end − start 29–30 gün" kuralından ve `bayram` özel gününün aralık içinde
    /// olması gerekliliğinden (API-FR-024) çıkar.
    public struct Year: Sendable, Hashable, Decodable {
        public static let dayCountRange = 29...30

        public let hijriYear: Int
        public let start: CivilDate
        public let end: CivilDate
        /// Aralıktaki özel günler; bilinmeyen anahtarlar yok sayılır.
        public let specialDays: [CivilDate: SpecialDayKey]
        public let reviewed: Bool

        private enum CodingKeys: String, CodingKey { case hijriYear, start, end, specialDays, reviewed }

        private struct RawSpecialDay: Decodable {
            let date: String
            let key: String
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            hijriYear = try c.decode(Int.self, forKey: .hijriYear)
            start = try c.decodeCalendarDay(forKey: .start)
            end = try c.decodeCalendarDay(forKey: .end)
            guard hijriYear > 0, start < end, Self.dayCountRange.contains(start.days(to: end)) else {
                throw RemoteBundleValidationError("Ramazan aralığı geçersiz")
            }
            var days: [CivilDate: SpecialDayKey] = [:]
            for raw in try c.decodeIfPresent([RawSpecialDay].self, forKey: .specialDays) ?? [] {
                guard let date = CivilDate(strictISO: raw.date), start <= date, date <= end else {
                    throw RemoteBundleValidationError("Özel gün tarihi geçersiz")
                }
                if let key = SpecialDayKey(rawValue: raw.key), days[date] == nil { days[date] = key }
            }
            specialDays = days
            reviewed = try c.decode(Bool.self, forKey: .reviewed)
        }

        /// Uygulamanın kullandığı aralık (son gün dahil).
        public var period: RamadanPeriod {
            RamadanPeriod(hijriYear: hijriYear, start: start, end: end.adding(days: -1), source: .remote)
        }
    }

    public let years: [Year]

    private enum CodingKeys: String, CodingKey { case years }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        years = try c.decode([LossyElement<Year>].self, forKey: .years)
            .compactMap(\.value)
            .filter(\.reviewed)
    }
}
