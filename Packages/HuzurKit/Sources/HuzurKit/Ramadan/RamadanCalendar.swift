import Foundation

/// Saat diliminden bağımsız yerel takvim günü (yıl-ay-gün, Gregoryen).
public struct CivilDate: Sendable, Hashable, Comparable, Codable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// `date` anının `timeZone`'daki yerel günü.
    public init(_ date: Date, timeZone: TimeZone) {
        let c = Self.gregorian(timeZone).dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    /// "yyyy-MM-dd" biçimindeki metinden.
    public init?(iso: String) {
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    /// Yalnızca `YYYY-MM-DD` (sıfır dolgulu, gerçek takvim günü) kabul eder. Uzak paket tarihleri için. (RC-FR-073)
    public init?(strictISO string: String) {
        let b = Array(string.utf8)
        guard b.count == 10, b[4] == 0x2D, b[7] == 0x2D else { return nil }
        func number(_ range: Range<Int>) -> Int? {
            var value = 0
            for i in range {
                guard (0x30...0x39).contains(b[i]) else { return nil }
                value = value * 10 + Int(b[i] - 0x30)
            }
            return value
        }
        guard let y = number(0..<4), let m = number(5..<7), let d = number(8..<10), y >= 1, (1...12).contains(m) else {
            return nil
        }
        let utc = TimeZone(identifier: "UTC")!
        let first = Self.gregorian(utc).date(from: DateComponents(year: y, month: m, day: 1, hour: 12))!
        guard let length = Self.gregorian(utc).range(of: .day, in: .month, for: first)?.count,
              (1...length).contains(d)
        else { return nil }
        self.init(year: y, month: m, day: d)
    }

    public var description: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    public static func < (lhs: CivilDate, rhs: CivilDate) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    /// Günün `timeZone`'daki başlangıcı (00:00).
    public func startOfDay(in timeZone: TimeZone) -> Date {
        let cal = Self.gregorian(timeZone)
        return cal.startOfDay(for: noon(in: timeZone))
    }

    /// Günün `timeZone`'daki öğlesi; DST geçişlerinde güvenli bir gün temsilcisi.
    public func noon(in timeZone: TimeZone) -> Date {
        Self.gregorian(timeZone).date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    public func adding(days: Int) -> CivilDate {
        let utc = TimeZone(identifier: "UTC")!
        let shifted = Self.gregorian(utc).date(byAdding: .day, value: days, to: noon(in: utc))!
        return CivilDate(shifted, timeZone: utc)
    }

    /// `self`'ten `other`'a kaç gün olduğu (aynı gün → 0).
    public func days(to other: CivilDate) -> Int {
        let utc = TimeZone(identifier: "UTC")!
        return Self.gregorian(utc).dateComponents([.day], from: noon(in: utc), to: other.noon(in: utc)).day!
    }

    static func gregorian(_ timeZone: TimeZone) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal
    }
}

/// Bir hicri yılın Ramazan aralığı (1 Ramazan … 29/30 Ramazan, yerel Gregoryen günler). (RM-FR-001)
public struct RamadanPeriod: Sendable, Hashable {
    public enum Source: String, Sendable, Hashable, Codable {
        /// Paketteki onaylı `ramadan_tr.json` kaydı (Diyanet).
        case bundled
        /// `Calendar(identifier: .islamicUmmAlQura)` hesabı; tahminidir.
        case ummAlQura
        /// Uzak `ramadan` paketindeki onaylı kayıt (RC-FR-033).
        case remote
    }

    public let hijriYear: Int
    public let start: CivilDate
    public let end: CivilDate
    public let source: Source
    /// Kullanıcının uyguladığı başlangıç kaydırması (−1…+1). (RM-FR-003)
    public let offsetDays: Int

    public init(hijriYear: Int, start: CivilDate, end: CivilDate, source: Source, offsetDays: Int = 0) {
        precondition(start <= end)
        self.hijriYear = hijriYear
        self.start = start
        self.end = end
        self.source = source
        self.offsetDays = offsetDays
    }

    /// Ümmü'l-Kura'dan geliyorsa tarih tahminidir; arayüzde belirtilir. (RM-FR-003)
    public var isEstimated: Bool { source == .ummAlQura }

    /// 29 ya da 30.
    public var dayCount: Int { start.days(to: end) + 1 }

    public func contains(_ day: CivilDate) -> Bool { start <= day && day <= end }

    /// 1 tabanlı Ramazan günü; aralık dışında `nil`.
    public func dayNumber(of day: CivilDate) -> Int? {
        contains(day) ? start.days(to: day) + 1 : nil
    }

    /// `n`. Ramazan gününün yerel tarihi.
    public func date(ofDay n: Int) -> CivilDate { start.adding(days: n - 1) }

    /// Başlangıç ve bitişi birlikte `days` gün kaydırır. (AC-2)
    public func shifted(by days: Int) -> RamadanPeriod {
        guard days != 0 else { return self }
        return RamadanPeriod(
            hijriYear: hijriYear,
            start: start.adding(days: days),
            end: end.adding(days: days),
            source: source,
            offsetDays: offsetDays + days
        )
    }
}

/// Cihaz üzerinde Ramazan aralığı tespiti; ağ erişimi yoktur. (RM-FR-001…003, Kararlar 8)
public struct RamadanCalendar: Sendable {
    /// Kaydırma için izin verilen aralık. (RM-FR-003)
    public static let offsetRange = -1...1

    /// Yöntem Diyanet ise kullanılan, onaylı gömülü kayıtlar (hicri yıl → aralık).
    public let bundled: [Int: RamadanPeriod]
    /// Hicri yıl → kullanıcı kaydırması.
    public let offsets: [Int: Int]

    /// - Parameters:
    ///   - bundled: Onaylı gömülü kayıtlar. Yalnızca `method == .diyanet` iken kullanılır.
    ///   - offsets: Hicri yıl → −1…+1 gün kaydırma.
    ///   - method: Hesaplama yöntemi; Diyanet değilse doğrudan Ümmü'l-Kura kullanılır (ülkeden bağımsız).
    public init(
        bundled: [RamadanPeriod] = RamadanCalendar.bundledPeriods,
        offsets: [Int: Int] = [:],
        method: CalculationMethod = .diyanet
    ) {
        if method == .diyanet {
            self.bundled = Dictionary(bundled.map { ($0.hijriYear, $0) }, uniquingKeysWith: { first, _ in first })
        } else {
            self.bundled = [:]
        }
        self.offsets = offsets.mapValues { min(Self.offsetRange.upperBound, max(Self.offsetRange.lowerBound, $0)) }
    }

    /// Verilen hicri yılın Ramazan'ı: önce gömülü kayıt, yoksa Ümmü'l-Kura; ardından kullanıcı kaydırması.
    public func period(hijriYear: Int) -> RamadanPeriod {
        let base = bundled[hijriYear] ?? Self.ummAlQuraPeriod(hijriYear: hijriYear)
        return base.shifted(by: offsets[hijriYear] ?? 0)
    }

    /// `day` gününü içeren Ramazan; yoksa `nil`.
    public func period(containing day: CivilDate) -> RamadanPeriod? {
        let year = Self.hijriYear(of: day)
        for candidate in [year, year - 1, year + 1] {
            let p = period(hijriYear: candidate)
            if p.contains(day) { return p }
        }
        return nil
    }

    /// `date` anının yerel gününü içeren Ramazan. Mod 1. günün 00:00'ında açılır, son günün 23:59'unda kapanır. (RM-FR-004)
    public func period(containing date: Date, timeZone: TimeZone) -> RamadanPeriod? {
        period(containing: CivilDate(date, timeZone: timeZone))
    }

    /// `day` gününden sonra başlayan ilk Ramazan.
    public func nextPeriod(after day: CivilDate) -> RamadanPeriod {
        let year = Self.hijriYear(of: day)
        for candidate in year...(year + 2) {
            let p = period(hijriYear: candidate)
            if p.start > day { return p }
        }
        preconditionFailure("İki hicri yıl içinde mutlaka bir Ramazan başlar")
    }

    public func nextPeriod(after date: Date, timeZone: TimeZone) -> RamadanPeriod {
        nextPeriod(after: CivilDate(date, timeZone: timeZone))
    }

    /// Süren Ramazan ya da sıradaki Ramazan.
    public func currentOrNextPeriod(at day: CivilDate) -> RamadanPeriod {
        period(containing: day) ?? nextPeriod(after: day)
    }

    /// 1 tabanlı Ramazan günü; Ramazan dışında `nil`.
    public func dayNumber(for date: Date, timeZone: TimeZone) -> Int? {
        let day = CivilDate(date, timeZone: timeZone)
        return period(containing: day)?.dayNumber(of: day)
    }

    // MARK: Hicri takvim hesapları

    /// `day` gününün `identifier` takvimindeki hicri yılı.
    public static func hijriYear(of day: CivilDate, calendar identifier: Calendar.Identifier = .islamicUmmAlQura) -> Int {
        let utc = TimeZone(identifier: "UTC")!
        var cal = Calendar(identifier: identifier)
        cal.timeZone = utc
        return cal.component(.year, from: day.noon(in: utc))
    }

    /// Ramazan aralığının Ümmü'l-Kura hesabı (tahmini). (RM-FR-002 madde 2)
    public static func ummAlQuraPeriod(hijriYear: Int) -> RamadanPeriod {
        let (start, end) = hijriMonthRange(hijriYear: hijriYear, month: 9, calendar: .islamicUmmAlQura)
        return RamadanPeriod(hijriYear: hijriYear, start: start, end: end, source: .ummAlQura)
    }

    /// Bir hicri ayın yerel Gregoryen başlangıç ve bitiş günleri. `islamicTabular` yalnızca testlerde karşılaştırma içindir.
    public static func hijriMonthRange(
        hijriYear: Int,
        month: Int,
        calendar identifier: Calendar.Identifier
    ) -> (start: CivilDate, end: CivilDate) {
        let utc = TimeZone(identifier: "UTC")!
        var cal = Calendar(identifier: identifier)
        cal.timeZone = utc
        let first = cal.date(from: DateComponents(year: hijriYear, month: month, day: 1, hour: 12))!
        let length = cal.range(of: .day, in: .month, for: first)?.count ?? 30
        let last = cal.date(byAdding: .day, value: length - 1, to: first)!
        return (CivilDate(first, timeZone: utc), CivilDate(last, timeZone: utc))
    }
}

// MARK: - Gömülü takvim (ramadan_tr.json)

/// `ramadan_tr.json` içindeki bir kayıt. (RM-FR-002, RM-FR-050)
public struct BundledRamadanRecord: Codable, Sendable, Hashable {
    public let hijriYear: Int
    public let start: String
    public let end: String
    public let source: String
    /// İlmi kontrolden (#39) geçti mi? `false` ise yüklenmez; Ümmü'l-Kura tahmini kullanılır.
    public let reviewed: Bool

    public init(hijriYear: Int, start: String, end: String, source: String, reviewed: Bool) {
        self.hijriYear = hijriYear
        self.start = start
        self.end = end
        self.source = source
        self.reviewed = reviewed
    }

    public var period: RamadanPeriod? {
        guard let s = CivilDate(iso: start), let e = CivilDate(iso: end), s <= e,
              (28...30).contains(s.days(to: e) + 1),
              !source.trimmingCharacters(in: .whitespaces).isEmpty
        else { return nil }
        return RamadanPeriod(hijriYear: hijriYear, start: s, end: e, source: .bundled)
    }
}

extension RamadanCalendar {
    /// Paketteki onaylı (`reviewed: true`) gömülü kayıtlar. Bir kez yüklenir.
    public static let bundledPeriods: [RamadanPeriod] = (try? loadBundledRecords())
        .map { periods(from: $0, includeUnreviewed: false) } ?? []

    /// Paketteki ham kayıtlar (onaysızlar dahil; testlerde sapma raporu için).
    public static func loadBundledRecords() throws -> [BundledRamadanRecord] {
        struct Seed: Decodable { let years: [BundledRamadanRecord] }
        let data = EmbeddedDefaults.standard.data(for: .ramadan)
        return try JSONDecoder().decode(Seed.self, from: data).years.map { year in
            BundledRamadanRecord(hijriYear: year.hijriYear, start: year.start,
                                 end: CivilDate(strictISO: year.end)?.adding(days: -1).description ?? year.end,
                                 source: year.source, reviewed: year.reviewed)
        }
    }

    /// Kayıtları aralıklara çevirir; varsayılan olarak yalnızca onaylı ve geçerli kayıtlar. (RM-FR-050)
    public static func periods(from records: [BundledRamadanRecord], includeUnreviewed: Bool = false) -> [RamadanPeriod] {
        records
            .filter { includeUnreviewed || $0.reviewed }
            .compactMap(\.period)
    }
}
