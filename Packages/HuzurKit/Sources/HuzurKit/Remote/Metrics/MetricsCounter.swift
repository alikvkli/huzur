import Foundation

/// Anonim metrik sayaçlarının sabit izin listesi (sözleşme §4, RC-FR-050).
///
/// Listede olmayan bir anahtar derleme zamanında tanımlanamaz; yeni sayaç önce
/// `docs/platform/contract.md` içinde, sonra burada eklenir.
public enum MetricsCounter: String, CaseIterable, Sendable, Codable, CodingKeyRepresentable {
    /// Uygulamanın açılma sayısı (olay).
    case appOpen = "app_open"
    /// Bildirim izni açık mı (durum, 0/1).
    case notifPermissionOn = "notif_permission_on"
    /// Ramazan modu açık mı (durum, 0/1).
    case ramadanModeOn = "ramadan_mode_on"
    /// En az bir widget kurulu mu (durum, 0/1).
    case widgetInstalled = "widget_installed"
    /// Kıble ekranının açılma sayısı (olay).
    case qiblaOpen = "qibla_open"

    /// Durum sayaçları 0/1 değerlidir ve günün son durumunu yansıtır (RC-FR-051).
    public var isState: Bool {
        switch self {
        case .notifPermissionOn, .ramadanModeOn, .widgetInstalled: true
        case .appOpen, .qiblaOpen: false
        }
    }
}

/// Yerel takvim günü, `YYYY-MM-DD` biçiminde (sözleşme §7.1, RC-FR-073).
///
/// Sıralama dizgi karşılaştırmasıyla yapılır; sabit genişlikli biçim kronolojik sırayı korur.
public struct MetricsDay: RawRepresentable, Sendable, Hashable, Comparable, Codable, CodingKeyRepresentable, CustomStringConvertible {
    public let rawValue: String

    /// Biçimi kesin olarak doğrular: dört haneli yıl, iki haneli ay ve gün, gerçek bir takvim günü.
    public init?(rawValue: String) {
        let parts = rawValue.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3,
              parts[0].utf8.count == 4, parts[1].utf8.count == 2, parts[2].utf8.count == 2,
              parts.allSatisfy({ $0.utf8.allSatisfy { (0x30...0x39).contains($0) } }),
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              let date = Self.utc.date(from: DateComponents(year: year, month: month, day: day))
        else { return nil }
        let components = Self.utc.dateComponents([.year, .month, .day], from: date)
        guard components.year == year, components.month == month, components.day == day else { return nil }
        self.rawValue = rawValue
    }

    /// `date` anının `timeZone` içindeki takvim günü.
    public init(date: Date, timeZone: TimeZone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        self.rawValue = Self.format(year: components.year ?? 0, month: components.month ?? 1, day: components.day ?? 1)
    }

    /// `days` gün sonrası (negatifse öncesi).
    public func adding(days: Int) -> MetricsDay {
        let components = rawValue.split(separator: "-").compactMap { Int($0) }
        let start = Self.utc.date(from: DateComponents(year: components[0], month: components[1], day: components[2]))!
        let shifted = Self.utc.date(byAdding: .day, value: days, to: start)!
        return MetricsDay(date: shifted, timeZone: Self.utc.timeZone)
    }

    public var description: String { rawValue }

    public static func < (lhs: MetricsDay, rhs: MetricsDay) -> Bool { lhs.rawValue < rhs.rawValue }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let day = MetricsDay(rawValue: raw) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Geçersiz gün: '\(raw)'")
        }
        self = day
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private static func format(year: Int, month: Int, day: Int) -> String {
        let y = String(year), m = String(month), d = String(day)
        return String(repeating: "0", count: max(0, 4 - y.count)) + y + "-"
            + (m.count < 2 ? "0" : "") + m + "-"
            + (d.count < 2 ? "0" : "") + d
    }
}
