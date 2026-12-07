import Foundation
import HuzurKit

extension DailyContentSelector {
    /// Paket içindeki onaylı Türkçe ayet/hadis havuzunu yükleyen kolaylık başlatıcısı.
    public init(seed: Int, timeZone: TimeZone = .current) {
        let repository = (try? ContentRepository.bundled()) ?? ContentRepository(items: [])
        self.init(repository: repository, seed: seed, timeZone: timeZone)
    }
}

extension Prayer {
    public var symbolName: String {
        switch self {
        case .imsak: "moon.haze.fill"
        case .gunes: "sunrise.fill"
        case .ogle: "sun.max.fill"
        case .ikindi: "sun.haze.fill"
        case .aksam: "sunset.fill"
        case .yatsi: "moon.stars.fill"
        }
    }
}

extension UserSettings {
    /// Negatif rakımda `PrayerTimeCalculator` içindeki karekök NaN üretmesini önleyen güvenli takvim sarmalayıcısı.
    public func safeSchedule() -> PrayerSchedule? {
        guard var copy = Optional(self), var loc = copy.location else { return nil }
        if loc.coordinates.elevation < 0 || loc.coordinates.elevation.isNaN {
            loc.coordinates.elevation = 0
            copy.location = loc
        }
        return copy.schedule()
    }
}

public enum PrayerTimeFormat {
    public static func clockString(for date: Date, timeZone: TimeZone) -> String {
        // Türkiye'de vakit tabloları "06:20" biçimindedir; baştaki sıfır korunur.
        var style = Date.FormatStyle(timeZone: timeZone)
            .hour(.twoDigits(amPM: .omitted))
            .minute(.twoDigits)
        style.locale = Locale(identifier: "tr_TR")
        return date.formatted(style)
    }

    public static func dateTimeString(for date: Date, timeZone: TimeZone = .current) -> String {
        var style = Date.FormatStyle(date: .abbreviated, time: .shortened)
        style.timeZone = timeZone
        style.locale = Locale(identifier: "tr_TR")
        return date.formatted(style)
    }

    public static func snippet(_ text: String, maxLength: Int = 90) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > maxLength else { return trimmed }
        let prefix = trimmed.prefix(maxLength)
        if let lastSpace = prefix.lastIndex(of: " ") {
            return String(prefix[..<lastSpace]) + "…"
        }
        return String(prefix) + "…"
    }
}
