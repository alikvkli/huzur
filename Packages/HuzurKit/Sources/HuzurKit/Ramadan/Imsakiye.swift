import Foundation

/// İmsakiye tablosunun bir satırı. (RM-FR-010)
public struct ImsakiyeRow: Sendable, Hashable, Identifiable {
    /// 1 tabanlı Ramazan günü.
    public let day: Int
    /// Yerel takvim günü.
    public let civilDate: CivilDate
    /// Vakitler; ana ekrandakiyle aynı `PrayerSchedule`'dan gelir. (RM-NFR-003)
    public let times: DayPrayerTimes
    /// Bilgi satırı olarak gösterilebilecek özel gün (metni #39 onayına bağlıdır). (RM-FR-040)
    public let specialDay: RamadanSpecialDay?

    public var id: Int { day }
    /// Günün başlangıcı.
    public var date: Date { times.day }
}

/// Bilgi satırı olarak gösterilen özel günler; bildirim gönderilmez. (RM-FR-040, Kararlar 1)
public enum RamadanSpecialDay: String, Sendable, Hashable, CaseIterable {
    /// 27. gece: 26. günün akşamı başlar. Sabitlenmesi #39 incelemesine tabidir.
    case kadirGecesi
    /// Bayram arifesi: Ramazan'ın son günü.
    case arife

    public static func forDay(_ day: Int, dayCount: Int) -> RamadanSpecialDay? {
        if day == dayCount { return .arife }
        if day == 26 { return .kadirGecesi }
        return nil
    }
}

public enum Imsakiye {
    /// Ayın tüm günleri (29 ya da 30 satır). `PrayerSchedule.days(from:count:)` yeniden kullanılır. (AC-6)
    public static func rows(for period: RamadanPeriod, schedule: PrayerSchedule) -> [ImsakiyeRow] {
        let tz = schedule.calculator.timeZone
        let days = schedule.days(from: period.start.noon(in: tz), count: period.dayCount)
        return days.enumerated().map { index, times in
            ImsakiyeRow(
                day: index + 1,
                civilDate: period.date(ofDay: index + 1),
                times: times,
                specialDay: RamadanSpecialDay.forDay(index + 1, dayCount: period.dayCount)
            )
        }
    }
}
