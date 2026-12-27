import Foundation
import VakitKit
import Testing

@Suite("NotificationPlanner Tests")
struct NotificationsTests {
    private static func istanbulLocation() -> SavedLocation {
        SavedLocation(
            name: "İstanbul",
            coordinates: Coordinates(latitude: 41.0082, longitude: 28.9784),
            timeZoneIdentifier: "Europe/Istanbul"
        )
    }

    private static func makeDate(
        year: Int,
        month: Int,
        day: Int,
        hour: Int,
        minute: Int,
        timeZone: TimeZone
    ) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: 0)
        )!
    }

    @Test("Per-prayer sound changes carry through to the new plan", arguments: NotificationSound.allCases)
    func perPrayerSoundSelection(sound: NotificationSound) throws {
        let location = Self.istanbulLocation()
        let now = Self.makeDate(year: 2026, month: 6, day: 21, hour: 1, minute: 0, timeZone: location.timeZone)
        var settings = UserSettings()
        settings.location = location
        let planner = NotificationPlanner(horizonDays: 1)
        let previous = planner.plan(now: now, settings: settings, content: nil)
        settings.prayerPreferences[.ogle] = PrayerPreference(reminderMinutes: 15, sound: sound)
        let plan = planner.plan(now: now, settings: settings, content: nil)

        let prayer = try #require(plan.first { $0.prayer == .ogle && $0.kind == .prayer })
        let reminder = try #require(plan.first { $0.prayer == .ogle && $0.kind == .reminder })
        #expect(previous.first { $0.id == prayer.id }?.sound == .adhan)
        #expect(prayer.sound == sound)
        #expect(prayer.isTimeSensitive)
        #expect(reminder.sound == (sound == .silent ? .silent : .system))

        let split = PrayerAlarmPlan.split(plan: plan, alarmPrayers: [.ogle])
        #expect(split.alarms.contains(prayer))
        #expect(split.notifications.contains(reminder))
        #expect(!split.notifications.contains(prayer))
    }

    // MARK: - AC-2 / FR-022: 64-notification budget, fallback placement, unique IDs, future fireDates

    @Test("AC-2 / FR-022: 6 prayers enabled + 15 min reminders + verse/hadith over 30 days yields 64 notifications ending with fallback")
    func ac2_fr022_sixtyFourLimitAndFallbackAtEnd() throws {
        let tz = try #require(TimeZone(identifier: "Europe/Istanbul"))
        var settings = UserSettings()
        settings.location = Self.istanbulLocation()
        settings.verseEnabled = true
        settings.hadithEnabled = true
        settings.prayerPreferences = Dictionary(
            uniqueKeysWithValues: Prayer.allCases.map {
                ($0, PrayerPreference(enabled: true, reminderMinutes: 15, sound: .adhan))
            }
        )

        let repo = try RemoteFixture.content()
        let selector = DailyContentSelector(repository: repo, seed: settings.contentSeed, timeZone: tz)
        let now = Self.makeDate(year: 2026, month: 6, day: 21, hour: 1, minute: 0, timeZone: tz)

        let planner = NotificationPlanner(budget: 64, horizonDays: 30)
        let planned = planner.plan(now: now, settings: settings, content: selector)

        #expect(planned.count == 64)

        let last = try #require(planned.last)
        #expect(last.kind == .fallback)

        let nonFallback = planned.dropLast()
        #expect(nonFallback.allSatisfy { $0.kind != .fallback })
        #expect(nonFallback.allSatisfy { last.fireDate > $0.fireDate })

        // All IDs unique and all fireDates strictly after `now`
        #expect(Set(planned.map(\.id)).count == planned.count)
        #expect(planned.allSatisfy { $0.fireDate > now })

        // Non-fallback notifications are in chronological order
        for i in 0..<(nonFallback.count - 1) {
            #expect(nonFallback[i].fireDate <= nonFallback[i + 1].fireDate)
        }

        // FR-025: Prayer & reminder notifications are timeSensitive; content notifications are not
        for item in nonFallback {
            switch item.kind {
            case .prayer, .sahur, .reminder:
                #expect(item.isTimeSensitive)
            case .ayet, .hadis, .kerahat, .religiousDay, .fasting, .hatim:
                #expect(!item.isTimeSensitive)
            case .fallback:
                Issue.record("Unexpected fallback before last slot")
            }
        }
    }

    // MARK: - AC-3 / FR-023: Chronological priority truncation and tie-breaking prayer < reminder < content

    @Test("AC-3 / FR-023: Budget 10 selects earliest candidates and breaks fireDate ties as prayer < reminder < content")
    func ac3_fr023_budgetTenSelectsEarliestAndTieOrder() throws {
        let tz = try #require(TimeZone(identifier: "Europe/Istanbul"))
        var settings = UserSettings()
        settings.location = Self.istanbulLocation()
        settings.verseEnabled = true
        settings.hadithEnabled = true
        settings.prayerPreferences = Dictionary(
            uniqueKeysWithValues: Prayer.allCases.map {
                ($0, PrayerPreference(enabled: true, reminderMinutes: 15, sound: .adhan))
            }
        )

        let repo = try RemoteFixture.content()
        let selector = DailyContentSelector(repository: repo, seed: 99, timeZone: tz)
        let now = Self.makeDate(year: 2026, month: 6, day: 21, hour: 1, minute: 0, timeZone: tz)

        // Compute full candidate set with a large budget
        var fullPlanner = NotificationPlanner(horizonDays: 14)
        fullPlanner.budget = 1_000
        let fullPlan = fullPlanner.plan(now: now, settings: settings, content: selector)
        let allCandidates = Array(fullPlan.filter { $0.kind != .fallback })
        #expect(allCandidates.count > 64)

        // Compute budget-10 plan (9 candidates + 1 fallback)
        let smallPlanner = NotificationPlanner(budget: 10, horizonDays: 14)
        let smallPlan = smallPlanner.plan(now: now, settings: settings, content: selector)
        #expect(smallPlan.count == 10)
        #expect(smallPlan.last?.kind == .fallback)

        let selected = Array(smallPlan.dropLast())
        let selectedIDs = Set(selected.map(\.id))
        let notSelected = allCandidates.filter { !selectedIDs.contains($0.id) }

        #expect(selected.count == 9)
        #expect(!notSelected.isEmpty)

        let maxSelectedDate = try #require(selected.map(\.fireDate).max())
        let minNotSelectedDate = try #require(notSelected.map(\.fireDate).min())
        #expect(maxSelectedDate <= minNotSelectedDate)

        // Tie ordering verification: craft a day where prayer, reminder, and content collide at exact 08:00
        let tieDayStart = Self.makeDate(year: 2026, month: 6, day: 21, hour: 0, minute: 0, timeZone: tz)
        let tieTime = Self.makeDate(year: 2026, month: 6, day: 21, hour: 8, minute: 0, timeZone: tz)
        let syntheticTimes: [Prayer: Date] = [
            .imsak: Self.makeDate(year: 2026, month: 6, day: 21, hour: 3, minute: 30, timeZone: tz),
            .gunes: tieTime, // prayer at 08:00
            .ogle: tieTime.addingTimeInterval(15 * 60), // 15-min reminder also lands at 08:00
            .ikindi: Self.makeDate(year: 2026, month: 6, day: 21, hour: 17, minute: 0, timeZone: tz),
            .aksam: Self.makeDate(year: 2026, month: 6, day: 21, hour: 20, minute: 45, timeZone: tz),
            .yatsi: Self.makeDate(year: 2026, month: 6, day: 21, hour: 22, minute: 30, timeZone: tz),
        ]
        // Construct DayPrayerTimes via calculator and adjust or align verse/hadith times to a real prayer collision:
        let schedule = try #require(settings.schedule())
        let realDay = schedule.day(tieDayStart)
        let collisionDate = realDay[.ogle]

        // Make ikindi's reminder land on ogle's exact fireDate, and set verseTime & hadithTime to ogle's exact HH:mm
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let ogleHM = cal.dateComponents([.hour, .minute], from: collisionDate)
        let diffMinutes = Int(realDay[.ikindi].timeIntervalSince(collisionDate) / 60)

        var tieSettings = settings
        tieSettings.verseTime = TimeOfDay(hour: ogleHM.hour!, minute: ogleHM.minute!)
        tieSettings.hadithTime = TimeOfDay(hour: ogleHM.hour!, minute: ogleHM.minute!)
        tieSettings.prayerPreferences[.ogle] = PrayerPreference(enabled: true, reminderMinutes: 0, sound: .adhan)
        tieSettings.prayerPreferences[.ikindi] = PrayerPreference(enabled: true, reminderMinutes: diffMinutes, sound: .adhan)

        let justBeforeCollision = collisionDate.addingTimeInterval(-30)

        // All 4 colliding candidates occur at `collisionDate`:
        // 1. prayer (ogle)
        // 2. reminder (ikindi)
        // 3. content (ayet)
        // 4. content (hadis)
        let tieFull = fullPlanner.plan(
            now: justBeforeCollision,
            days: [realDay],
            settings: tieSettings,
            timeZone: tz,
            content: { kind, date in selector.item(kind, on: date) }
        )
        let colliding = tieFull.filter { $0.fireDate == collisionDate }
        #expect(colliding.count == 4)
        #expect(colliding[0].kind == .prayer)
        #expect(colliding[1].kind == .reminder)
        #expect(colliding[2].kind == .ayet || colliding[2].kind == .hadis)
        #expect(colliding[3].kind == .ayet || colliding[3].kind == .hadis)

        // Also check strict budget cutoff right inside the tie:
        // budget = 2 -> 1 selected + fallback -> only `.prayer` wins
        let tieBudget2 = NotificationPlanner(budget: 2, horizonDays: 1).plan(
            now: justBeforeCollision,
            days: [realDay],
            settings: tieSettings,
            timeZone: tz,
            content: { kind, date in selector.item(kind, on: date) }
        )
        #expect(tieBudget2.dropLast().map(\.kind) == [.prayer])

        // budget = 3 -> 2 selected + fallback -> `.prayer`, `.reminder`
        let tieBudget3 = NotificationPlanner(budget: 3, horizonDays: 1).plan(
            now: justBeforeCollision,
            days: [realDay],
            settings: tieSettings,
            timeZone: tz,
            content: { kind, date in selector.item(kind, on: date) }
        )
        #expect(tieBudget3.dropLast().map(\.kind) == [.prayer, .reminder])
        _ = syntheticTimes
    }

    // MARK: - FR-020 / FR-021: Disabled prayer produces no notifications & gunes disabled by default

    @Test("FR-020 / FR-021: gunes is disabled by default, and disabled prayers emit neither prayer nor reminder notifications")
    func fr020_fr021_disabledPrayersAndDefaultGunes() throws {
        let tz = try #require(TimeZone(identifier: "Europe/Istanbul"))
        var settings = UserSettings()

        // Default gunes is disabled; the 5 obligatory prayers are enabled
        #expect(!settings.preference(for: .gunes).enabled)
        for prayer in [Prayer.imsak, .ogle, .ikindi, .aksam, .yatsi] {
            #expect(settings.preference(for: prayer).enabled)
        }

        settings.location = Self.istanbulLocation()
        // Explicitly disable ikindi even with reminderMinutes > 0
        settings.prayerPreferences[.ikindi] = PrayerPreference(enabled: false, reminderMinutes: 15, sound: .adhan)
        settings.prayerPreferences[.ogle] = PrayerPreference(enabled: true, reminderMinutes: 10, sound: .adhan)

        let repo = try RemoteFixture.content()
        let selector = DailyContentSelector(repository: repo, seed: 1, timeZone: tz)
        let now = Self.makeDate(year: 2026, month: 6, day: 21, hour: 1, minute: 0, timeZone: tz)

        let planned = NotificationPlanner(budget: 64, horizonDays: 5).plan(
            now: now,
            settings: settings,
            content: selector
        )

        #expect(!planned.isEmpty)
        #expect(planned.allSatisfy { $0.prayer != .gunes })
        #expect(planned.allSatisfy { $0.prayer != .ikindi })
        #expect(planned.contains { $0.prayer == .ogle && $0.kind == .prayer })
        #expect(planned.contains { $0.prayer == .ogle && $0.kind == .reminder })
    }

    // MARK: - AC-2 / UX-FR-043: Notification copy with and without location name

    @Test("AC-2 / UX-FR-043: Notification copy uses updated sentence-case titles and location · HH:mm bodies")
    func ac2_uxFr043_notificationCopyWithAndWithoutLocation() throws {
        let tz = try #require(TimeZone(identifier: "Europe/Istanbul"))
        var settings = UserSettings()
        settings.location = Self.istanbulLocation()
        settings.verseEnabled = true
        settings.hadithEnabled = true
        settings.verseTime = TimeOfDay(hour: 9, minute: 0)
        settings.hadithTime = TimeOfDay(hour: 21, minute: 0)
        settings.prayerPreferences = Dictionary(
            uniqueKeysWithValues: Prayer.allCases.map {
                ($0, PrayerPreference(enabled: true, reminderMinutes: 15, sound: .adhan))
            }
        )

        let schedule = try #require(settings.schedule())
        let dayDate = Self.makeDate(year: 2026, month: 6, day: 21, hour: 12, minute: 0, timeZone: tz)
        let dayTimes = schedule.day(dayDate)
        let now = Self.makeDate(year: 2026, month: 6, day: 21, hour: 0, minute: 1, timeZone: tz)

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = tz
            return cal
        }()
        formatter.timeZone = tz
        formatter.dateFormat = "HH:mm"

        let sampleVerse = DailyItem(
            id: "v1",
            kind: .ayet,
            text: "Şüphesiz güçlükle beraber bir kolaylık vardır.",
            reference: "İnşirah 94:5",
            reviewed: true
        )
        let sampleHadith = DailyItem(
            id: "h1",
            kind: .hadis,
            text: "Kolaylaştırınız, zorlaştırmayınız.",
            reference: "Buhârî, İlim 11",
            reviewed: true
        )

        let planner = NotificationPlanner(budget: 64, horizonDays: 1)
        let withLocation = planner.plan(
            now: now,
            days: [dayTimes],
            settings: settings,
            timeZone: tz,
            content: { kind, _ in kind == .ayet ? sampleVerse : sampleHadith }
        )

        let ogleTime = formatter.string(from: dayTimes[.ogle])
        let gunesTime = formatter.string(from: dayTimes[.gunes])

        let oglePrayer = try #require(withLocation.first { $0.kind == .prayer && $0.prayer == .ogle })
        #expect(oglePrayer.title == "Öğle vakti")
        #expect(oglePrayer.body == "İstanbul · \(ogleTime)")

        let gunesPrayer = try #require(withLocation.first { $0.kind == .prayer && $0.prayer == .gunes })
        #expect(gunesPrayer.title == "Güneş doğdu")
        #expect(gunesPrayer.body == "İstanbul · \(gunesTime) · Kerahat vakti başladı.")

        let ogleReminder = try #require(withLocation.first { $0.kind == .reminder && $0.prayer == .ogle })
        #expect(ogleReminder.title == "Öğle vaktine 15 dakika kaldı")
        #expect(ogleReminder.body == "İstanbul · \(ogleTime)")

        let fallback = try #require(withLocation.last)
        #expect(fallback.kind == .fallback)
        #expect(fallback.title == "Bildirimler yakında duracak")
        #expect(fallback.body == "Namaz bildirimlerinin sürmesi için Vakit'i bir kez açın.")

        // Ayet & hadis notifications remain unchanged
        let ayetNotif = try #require(withLocation.first { $0.kind == .ayet })
        #expect(ayetNotif.title == "Günün Ayeti")
        #expect(ayetNotif.body == "\(sampleVerse.text)\n— \(sampleVerse.reference)")

        let hadisNotif = try #require(withLocation.first { $0.kind == .hadis })
        #expect(hadisNotif.title == "Günün Hadisi")
        #expect(hadisNotif.body == "\(sampleHadith.text)\n— \(sampleHadith.reference)")

        // Without location name -> body omits city prefix and separator
        var namelessSettings = settings
        namelessSettings.location = nil

        let withoutLocation = planner.plan(
            now: now,
            days: [dayTimes],
            settings: namelessSettings,
            timeZone: tz,
            content: { kind, _ in kind == .ayet ? sampleVerse : sampleHadith }
        )

        let namelessOgle = try #require(withoutLocation.first { $0.kind == .prayer && $0.prayer == .ogle })
        #expect(namelessOgle.title == "Öğle vakti")
        #expect(namelessOgle.body == ogleTime)

        let namelessGunes = try #require(withoutLocation.first { $0.kind == .prayer && $0.prayer == .gunes })
        #expect(namelessGunes.title == "Güneş doğdu")
        #expect(namelessGunes.body == "\(gunesTime) · Kerahat vakti başladı.")

        let namelessReminder = try #require(withoutLocation.first { $0.kind == .reminder && $0.prayer == .ogle })
        #expect(namelessReminder.title == "Öğle vaktine 15 dakika kaldı")
        #expect(namelessReminder.body == ogleTime)
    }

    // MARK: - Saatten bağımsızlık: yedek her zaman en son ve tek, sınır aşılmaz

    @Test("FR-022: sabit tarihte sabah/akşam/gece yarısına yakın saatlerde yedek tek ve en geç tarihli, sayı ≤ 64",
          arguments: [(6, 5), (12, 0), (19, 29), (23, 59), (0, 1)])
    func fallbackIsAlwaysLastAndUniqueAtAnyHour(hour: Int, minute: Int) throws {
        let tz = try #require(TimeZone(identifier: "Europe/Istanbul"))
        var settings = UserSettings()
        settings.location = Self.istanbulLocation()
        settings.verseEnabled = true
        settings.hadithEnabled = true
        settings.kerahatNotificationsEnabled = true
        settings.prayerPreferences = Dictionary(
            uniqueKeysWithValues: Prayer.allCases.map { ($0, PrayerPreference(enabled: true, reminderMinutes: 15, sound: .system)) }
        )
        let now = Self.makeDate(year: 2026, month: 12, day: 9, hour: hour, minute: minute, timeZone: tz)
        let content = try DailyContentSelector(repository: RemoteFixture.content(), seed: settings.contentSeed, timeZone: tz)
        let plan = NotificationPlanner().plan(now: now, settings: settings, content: content, kerahat: KerahatCalculator())

        #expect(plan.count == NotificationPlanner.systemLimit)
        #expect(plan.filter { $0.kind == .fallback }.count == 1)
        let fallback = try #require(plan.last)
        #expect(fallback.kind == .fallback)
        #expect(plan.dropLast().allSatisfy { $0.fireDate > now && $0.fireDate < fallback.fireDate })
        #expect(Set(plan.map(\.id)).count == plan.count)
    }
}
