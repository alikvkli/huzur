import Foundation

/// Ramazan geri sayımının hedef türü. Widget ve Live Activity'ye Codable olarak taşınır.
public enum RamadanTargetKind: String, Codable, Sendable, Hashable, CaseIterable {
    /// Sahur sonu = o günün İmsak vakti.
    case sahur
    /// İftar = o günün Akşam vakti.
    case iftar

    /// Hedefin denk geldiği vakit; yeni vakit hesaplanmaz. (Terimler)
    public var prayer: Prayer { self == .sahur ? .imsak : .aksam }
}

/// Ramazan geri sayım hedefi. (RM-FR-020)
public enum RamadanTarget: Sendable, Hashable {
    case sahurEnds(Date)
    case iftar(Date)

    public var kind: RamadanTargetKind {
        switch self {
        case .sahurEnds: .sahur
        case .iftar: .iftar
        }
    }

    public var date: Date {
        switch self {
        case let .sahurEnds(d), let .iftar(d): d
        }
    }
}

/// Belirli bir andaki Ramazan durumu.
public struct RamadanSnapshot: Sendable, Hashable {
    public let period: RamadanPeriod
    /// Bugünün (yerel gün) Ramazan günü, 1 tabanlı.
    public let dayNumber: Int
    /// Sıradaki hedef. Son günün iftarından sonra `nil`. (AC-4)
    public let target: RamadanTarget?
    /// İlerleme çizgisi için hedeften önceki an (İmsak→Akşam ya da Akşam→İmsak).
    public let intervalStart: Date?

    public var isLastDay: Bool { dayNumber == period.dayCount }
    /// Son günün iftarı geçti; geri sayımlar durur. (RM-FR-004)
    public var isCompleted: Bool { target == nil }
}

public enum RamadanState {
    /// Ramazan hedefi; `now` aralık dışındaysa ya da son günün Akşam'ı geçtiyse `nil`. (RM-FR-004, AC-4, AC-5)
    public static func target(at now: Date, schedule: PrayerSchedule, period: RamadanPeriod) -> RamadanTarget? {
        snapshot(at: now, schedule: schedule, period: period)?.target
    }

    /// `now` Ramazan aralığındaysa anlık durum; değilse `nil`.
    public static func snapshot(at now: Date, schedule: PrayerSchedule, period: RamadanPeriod) -> RamadanSnapshot? {
        let tz = schedule.calculator.timeZone
        let today = CivilDate(now, timeZone: tz)
        guard let dayNumber = period.dayNumber(of: today) else { return nil }

        let times = schedule.day(today.noon(in: tz))
        let imsak = times[.imsak]
        let aksam = times[.aksam]

        let target: RamadanTarget?
        let intervalStart: Date?
        if now < imsak {
            target = .sahurEnds(imsak)
            intervalStart = schedule.day(today.adding(days: -1).noon(in: tz))[.aksam]
        } else if now < aksam {
            target = .iftar(aksam)
            intervalStart = imsak
        } else if dayNumber < period.dayCount {
            let tomorrow = schedule.day(today.adding(days: 1).noon(in: tz))
            target = .sahurEnds(tomorrow[.imsak])
            intervalStart = aksam
        } else {
            target = nil
            intervalStart = nil
        }
        return RamadanSnapshot(period: period, dayNumber: dayNumber, target: target, intervalStart: intervalStart)
    }
}

// MARK: - Ayarlara bağlı mod

/// Kullanıcı ayarlarına göre Ramazan modu: kaynak seçimi, kaydırma ve o yıl için kapatma. (RM-FR-002…005)
public struct RamadanMode: Sendable {
    public let calendar: RamadanCalendar
    public let settings: UserSettings

    public init(settings: UserSettings, bundled: [RamadanPeriod] = RamadanCalendar.bundledPeriods) {
        self.settings = settings
        self.calendar = RamadanCalendar(bundled: bundled, offsets: settings.ramadanOffset, method: settings.method)
    }

    /// Mod etkinse (aralıktaysa ve kullanıcı o yıl kapatmadıysa) içinde bulunulan Ramazan.
    public func activePeriod(on day: CivilDate) -> RamadanPeriod? {
        guard let p = calendar.period(containing: day), settings.isRamadanModeEnabled(hijriYear: p.hijriYear) else {
            return nil
        }
        return p
    }

    public func activePeriod(at date: Date, timeZone: TimeZone) -> RamadanPeriod? {
        activePeriod(on: CivilDate(date, timeZone: timeZone))
    }

    /// Mod etkin günün Ramazan günü; değilse `nil`. Bildirim planlayıcısının gün bazlı kapanışı. (RM-FR-034)
    public func dayNumber(on date: Date, timeZone: TimeZone) -> Int? {
        let day = CivilDate(date, timeZone: timeZone)
        return activePeriod(on: day)?.dayNumber(of: day)
    }

    /// Mod etkinse anlık durum.
    public func snapshot(at now: Date, schedule: PrayerSchedule) -> RamadanSnapshot? {
        guard let p = activePeriod(at: now, timeZone: schedule.calculator.timeZone) else { return nil }
        return RamadanState.snapshot(at: now, schedule: schedule, period: p)
    }

    /// İmsakiye için gösterilecek Ramazan: süren ya da en fazla `leadDays` gün sonra başlayan. (RM-FR-010, Kararlar 3)
    public func imsakiyePeriod(at now: Date, timeZone: TimeZone, leadDays: Int = 30) -> RamadanPeriod? {
        let today = CivilDate(now, timeZone: timeZone)
        if let p = calendar.period(containing: today) { return p }
        let next = calendar.nextPeriod(after: today)
        return today.days(to: next.start) <= leadDays ? next : nil
    }

    /// Ayarlar ekranında kaydırma ve kapatma için hedef yıl: süren ya da sıradaki Ramazan.
    public func relevantHijriYear(at now: Date, timeZone: TimeZone) -> Int {
        calendar.currentOrNextPeriod(at: CivilDate(now, timeZone: timeZone)).hijriYear
    }
}

extension UserSettings {
    /// Kapatma yalnızca o yılın Ramazan'ı için geçerlidir; sonraki yıl mod yeniden açılır. (RM-FR-005, Kararlar 4)
    public func isRamadanModeEnabled(hijriYear: Int) -> Bool {
        ramadanModeEnabled || ramadanModeDisabledYear != hijriYear
    }

    /// Modu `hijriYear` Ramazan'ı için açar ya da kapatır.
    public mutating func setRamadanMode(enabled: Bool, hijriYear: Int) {
        ramadanModeEnabled = enabled
        ramadanModeDisabledYear = enabled ? nil : hijriYear
    }

    public func ramadanMode() -> RamadanMode { RamadanMode(settings: self) }
}
