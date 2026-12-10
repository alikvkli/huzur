import Foundation
import HuzurKit
import WidgetKit

struct PrayerTimelineEntry: TimelineEntry {
    let date: Date
    let locationName: String?
    let timeZone: TimeZone
    let dayTimes: DayPrayerTimes?
    let currentPrayer: Prayer?
    let currentPrayerDate: Date?
    let nextPrayer: Prayer?
    let nextPrayerDate: Date?
    let verse: DailyItem?
    /// Ramazan modu etkinse hedef. (RM-FR-022)
    var ramadan: RamadanDisplay? = nil
    var isContentReady = true

    var hasLocation: Bool {
        locationName != nil && nextPrayer != nil && nextPrayerDate != nil
    }

    /// Ramazan'da "İftar"/"Sahur sonu", değilse sıradaki vakit adı.
    var targetName: String? { ramadan?.label ?? nextPrayer?.displayName }
    var targetDate: Date? { ramadan?.targetDate ?? nextPrayerDate }
    /// İlerleme başlangıcı: Ramazan'da İmsak→Akşam ya da Akşam→İmsak, değilse içinde bulunulan vakit.
    var progressStart: Date? { ramadan == nil ? currentPrayerDate : ramadan?.intervalStart }

    static func pending(at date: Date = .now) -> PrayerTimelineEntry {
        PrayerTimelineEntry(
            date: date,
            locationName: nil,
            timeZone: .current,
            dayTimes: nil,
            currentPrayer: nil,
            currentPrayerDate: nil,
            nextPrayer: nil,
            nextPrayerDate: nil,
            verse: nil,
            isContentReady: false
        )
    }

    #if DEBUG
    static func sample(at now: Date = .now) -> PrayerTimelineEntry {
        let timeZone = TimeZone(identifier: "Europe/Istanbul") ?? .current
        let calc = PrayerTimeCalculator(
            coordinates: Coordinates(latitude: 41.0082, longitude: 28.9784),
            parameters: CalculationMethod.diyanet.parameters,
            asrMethod: .standard,
            timeZone: timeZone
        )
        let schedule = PrayerSchedule(calculator: calc)
        let dayTimes = schedule.day(now)
        let current = schedule.current(at: now)
        let next = schedule.next(after: now)
        return PrayerTimelineEntry(
            date: now,
            locationName: "İstanbul",
            timeZone: timeZone,
            dayTimes: dayTimes,
            currentPrayer: current.prayer,
            currentPrayerDate: current.date,
            nextPrayer: next.prayer,
            nextPrayerDate: next.date,
            verse: nil
        )
    }
    #endif
}

struct PrayerTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> PrayerTimelineEntry {
        .pending()
    }

    func getSnapshot(in context: Context, completion: @escaping (PrayerTimelineEntry) -> Void) {
        let remote = EffectiveRemoteConfig.loadShared()
        let settings = SettingsStore().load(calc: remote.calc)
        completion(Self.makeEntry(at: .now, settings: settings, remote: remote))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerTimelineEntry>) -> Void) {
        let now = Date.now
        let remote = EffectiveRemoteConfig.loadShared()
        let settings = SettingsStore().load(calc: remote.calc)

        guard remote.isReady, remote.flags.widgets, let location = settings.location,
              let schedule = settings.safeSchedule()
        else {
            let entry = Self.makeEntry(at: now, settings: settings, remote: remote)
            let retryDate = now.addingTimeInterval(3600)
            completion(Timeline(entries: [entry], policy: .after(retryDate)))
            return
        }

        let timeZone = location.timeZone
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone

        // Bugün + yarının vakit geçişlerini ve gece yarısını zaman çizelgesine ekle. (FR-042)
        // RM-FR-022: İmsak ve Akşam zaten vakit geçişidir; gece yarısı girişi Ramazan'ın ilk ve son gün sınırını karşılar.
        var transitionDates: Set<Date> = [now]
        for day in schedule.days(from: now, count: 2) {
            for (_, prayerDate) in day.ordered where prayerDate > now {
                transitionDates.insert(prayerDate)
            }
        }
        if let tomorrowStart = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)),
           tomorrowStart > now {
            transitionDates.insert(tomorrowStart)
        }

        let sortedDates = transitionDates.sorted()
        // RC-NFR-003: widget yalnızca App Group önbelleğini okur; ağ isteği yapmaz.
        let selector = DailyContentSelector(seed: settings.contentSeed, timeZone: timeZone, remote: remote)

        let mode = remote.activeRamadanMode(settings: settings)
        let entries: [PrayerTimelineEntry] = sortedDates.map { entryDate in
            let dayTimes = schedule.day(entryDate)
            let current = schedule.current(at: entryDate)
            let next = schedule.next(after: entryDate)
            let verse = remote.flags.dailyContent ? selector.item(.ayet, on: entryDate) : nil
            return PrayerTimelineEntry(
                date: entryDate,
                locationName: location.name,
                timeZone: timeZone,
                dayTimes: dayTimes,
                currentPrayer: current.prayer,
                currentPrayerDate: current.date,
                nextPrayer: next.prayer,
                nextPrayerDate: next.date,
                verse: verse,
                ramadan: RamadanDisplay(snapshot: mode?.snapshot(at: entryDate, schedule: schedule), copy: remote.ramadanCopy)
            )
        }

        let lastDate = entries.last?.date ?? now.addingTimeInterval(3600)
        completion(Timeline(entries: entries, policy: .after(lastDate)))
    }

    private static func makeEntry(at date: Date, settings: UserSettings, remote: EffectiveRemoteConfig) -> PrayerTimelineEntry {
        guard remote.isReady else { return .pending(at: date) }
        let timeZone = settings.location?.timeZone ?? .current
        let selector = DailyContentSelector(seed: settings.contentSeed, timeZone: timeZone, remote: remote)
        let verse = remote.flags.widgets && remote.flags.dailyContent ? selector.item(.ayet, on: date) : nil

        guard remote.flags.widgets, let location = settings.location,
              let schedule = settings.safeSchedule()
        else {
            return PrayerTimelineEntry(
                date: date,
                locationName: nil,
                timeZone: timeZone,
                dayTimes: nil,
                currentPrayer: nil,
                currentPrayerDate: nil,
                nextPrayer: nil,
                nextPrayerDate: nil,
                verse: verse
            )
        }

        let dayTimes = schedule.day(date)
        let current = schedule.current(at: date)
        let next = schedule.next(after: date)
        return PrayerTimelineEntry(
            date: date,
            locationName: location.name,
            timeZone: timeZone,
            dayTimes: dayTimes,
            currentPrayer: current.prayer,
            currentPrayerDate: current.date,
            nextPrayer: next.prayer,
            nextPrayerDate: next.date,
            verse: verse,
            ramadan: RamadanDisplay(snapshot: remote.activeRamadanMode(settings: settings)?.snapshot(at: date, schedule: schedule), copy: remote.ramadanCopy)
        )
    }
}
