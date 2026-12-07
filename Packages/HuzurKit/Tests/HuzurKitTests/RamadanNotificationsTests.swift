import Foundation
import HuzurKit
import Testing

@Suite("Ramazan: bildirim planı (RM-T16)")
struct RamadanNotificationsTests {
    static let tz = RamadanTests.tz
    static let period = RamadanTests.bundled1448

    static func fullSettings(sahur: Int = 45) -> UserSettings {
        var s = RamadanTests.istanbulSettings()
        s.verseEnabled = true
        s.hadithEnabled = true
        s.sahurReminderMinutes = sahur
        s.prayerPreferences = Dictionary(uniqueKeysWithValues: Prayer.allCases.map {
            ($0, PrayerPreference(enabled: true, reminderMinutes: 15, sound: .adhan))
        })
        return s
    }

    static func ramadanClosure(_ period: RamadanPeriod = period) -> (Date) -> Int? {
        { period.dayNumber(of: CivilDate($0, timeZone: tz)) }
    }

    static func days(from start: Date, count: Int) -> [DayPrayerTimes] {
        RamadanTests.schedule().days(from: start, count: count)
    }

    static let sampleItem: @Sendable (DailyItem.Kind, Date) -> DailyItem? = { kind, _ in
        DailyItem(id: kind.rawValue, kind: kind, text: "Metin", reference: "Künye", reviewed: true)
    }

    @Test("AC-7 / RM-FR-030…033: Ramazan içinde 14 günlük ufuk → 64 istek, sonuncusu yedek, Akşam başlığı İftar vakti")
    func ac7_budgetAndIftarTitles() throws {
        let settings = Self.fullSettings()
        let now = RamadanTests.date(2027, 2, 10, 1, 0)
        // Üst düzey API: gömülü kayıt onaysız → Ümmü'l-Kura (1448: 2027-02-08 … 2027-03-08).
        let planned = NotificationPlanner(budget: 64, horizonDays: 14).plan(
            now: now,
            settings: settings,
            content: DailyContentSelector(repository: try ContentRepository.bundled(), seed: 1, timeZone: Self.tz)
        )
        #expect(planned.count == 64)
        #expect(planned.last?.kind == .fallback)
        #expect(Set(planned.map(\.id)).count == 64)

        let aksam = planned.filter { $0.kind == .prayer && $0.prayer == .aksam }
        #expect(!aksam.isEmpty)
        #expect(aksam.allSatisfy { $0.title == "İftar vakti" && $0.body.hasPrefix("İstanbul · ") })

        let sahur = planned.filter { $0.kind == .sahur }
        #expect(sahur.count >= 3)
        let schedule = RamadanTests.schedule()
        for item in sahur {
            #expect(item.id.hasPrefix("sahur-"))
            #expect(item.isTimeSensitive)
            let imsak = schedule.day(item.fireDate.addingTimeInterval(45 * 60))[.imsak]
            #expect(item.fireDate == imsak.addingTimeInterval(-45 * 60))
        }
        // Tarih önceliği: yedek dışındakiler kronolojik.
        let body = planned.dropLast()
        #expect(zip(body, body.dropFirst()).allSatisfy { $0.fireDate <= $1.fireDate })
    }

    @Test("AC-7 / RM-FR-033: Bütçe 10 iken tarih önceliği korunur; eşitlikte vakit > sahur > hatırlatma > içerik")
    func ac7_tieOrder() throws {
        let settings = Self.fullSettings()
        let now = RamadanTests.date(2027, 2, 10, 1, 0)
        let days = Self.days(from: RamadanTests.date(2027, 2, 9), count: 15)

        var full = NotificationPlanner(horizonDays: 14)
        full.budget = 1_000
        let all = full.plan(now: now, days: days, settings: settings, timeZone: Self.tz, content: Self.sampleItem, ramadan: Self.ramadanClosure())
            .filter { $0.kind != .fallback }
        let small = NotificationPlanner(budget: 10, horizonDays: 14)
            .plan(now: now, days: days, settings: settings, timeZone: Self.tz, content: Self.sampleItem, ramadan: Self.ramadanClosure())
        #expect(small.count == 10)
        let picked = Set(small.dropLast().map(\.id))
        let maxPicked = try #require(small.dropLast().map(\.fireDate).max())
        let minRest = try #require(all.filter { !picked.contains($0.id) }.map(\.fireDate).min())
        #expect(maxPicked <= minRest)

        // Yapay çakışma: önceki günün (kutup) yatsısı, sahur, İmsak ön hatırlatması ve ayet aynı anda.
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = Self.tz
        let dayStart = RamadanTests.date(2027, 2, 15, 0, 0)
        let imsak = RamadanTests.date(2027, 2, 15, 5, 0)
        let collision = imsak.addingTimeInterval(-45 * 60) // 04:15
        func at(_ h: Int, _ m: Int, _ base: Date) -> Date { cal.date(bySettingHour: h, minute: m, second: 0, of: base)! }
        let prevStart = RamadanTests.date(2027, 2, 14, 0, 0)
        let prev = DayPrayerTimes(day: prevStart, times: [
            .imsak: at(5, 0, prevStart), .gunes: at(7, 0, prevStart), .ogle: at(12, 0, prevStart),
            .ikindi: at(15, 0, prevStart), .aksam: at(18, 0, prevStart), .yatsi: collision,
        ])
        let day = DayPrayerTimes(day: dayStart, times: [
            .imsak: imsak, .gunes: at(7, 0, dayStart), .ogle: at(12, 0, dayStart),
            .ikindi: at(15, 0, dayStart), .aksam: at(18, 0, dayStart), .yatsi: at(19, 30, dayStart),
        ])
        var tie = settings
        tie.prayerPreferences = Dictionary(uniqueKeysWithValues: Prayer.allCases.map {
            ($0, PrayerPreference(enabled: true, reminderMinutes: $0 == .imsak ? 45 : 0, sound: .adhan))
        })
        tie.verseTime = TimeOfDay(hour: 4, minute: 15)
        tie.hadithEnabled = false
        let justBefore = collision.addingTimeInterval(-30)
        let plan = full.plan(now: justBefore, days: [prev, day], settings: tie, timeZone: Self.tz, content: Self.sampleItem, ramadan: Self.ramadanClosure())
        let colliding = plan.filter { $0.fireDate == collision }
        #expect(colliding.map(\.kind) == [.prayer, .sahur, .reminder, .ayet])

        for (budget, expected) in [(2, [PlannedNotification.Kind.prayer]), (3, [.prayer, .sahur]), (4, [.prayer, .sahur, .reminder])] {
            let p = NotificationPlanner(budget: budget, horizonDays: 1)
                .plan(now: justBefore, days: [prev, day], settings: tie, timeZone: Self.tz, content: Self.sampleItem, ramadan: Self.ramadanClosure())
            #expect(p.dropLast().map(\.kind) == expected)
        }
    }

    @Test("AC-8 / RM-FR-034: Ufuk son günü aşarsa sınırdan sonra Akşam vakti başlığı döner, sahur üretilmez")
    func ac8_horizonCrossesRamadanEnd() throws {
        let settings = Self.fullSettings()
        let now = RamadanTests.date(2027, 3, 8, 1, 0)
        let days = Self.days(from: RamadanTests.date(2027, 3, 7), count: 5) // 7, 8, 9 Mart (Ramazan) + 10, 11
        var planner = NotificationPlanner(horizonDays: 4)
        planner.budget = 1_000
        let plan = planner.plan(now: now, days: days, settings: settings, timeZone: Self.tz, content: Self.sampleItem, ramadan: Self.ramadanClosure())
        let boundary = RamadanTests.date(2027, 3, 10, 0, 0)

        let aksamInside = plan.filter { $0.prayer == .aksam && $0.kind == .prayer && $0.fireDate < boundary }
        let aksamAfter = plan.filter { $0.prayer == .aksam && $0.kind == .prayer && $0.fireDate >= boundary }
        #expect(aksamInside.count == 2)
        #expect(aksamInside.allSatisfy { $0.title == "İftar vakti" })
        #expect(aksamAfter.count == 2)
        #expect(aksamAfter.allSatisfy { $0.title == "Akşam vakti" })

        let sahur = plan.filter { $0.kind == .sahur }
        #expect(sahur.count == 2) // 8 ve 9 Mart
        #expect(sahur.allSatisfy { $0.fireDate < boundary })
        // İmsak bildirimi de sınırdan sonra olağan metne döner.
        let imsakAfter = plan.filter { $0.prayer == .imsak && $0.kind == .prayer && $0.fireDate >= boundary }
        #expect(imsakAfter.allSatisfy { $0.title == "İmsak vakti" && $0.body.hasPrefix("İstanbul · ") })
    }

    @Test("RM-FR-030 / RM-FR-035: Akşam kapalıysa iftar bildirimi yok; sahur İmsak bildiriminden bağımsız; sahur kapalıysa üretilmez")
    func iftarFollowsAksamAndSahurIndependent() {
        var settings = Self.fullSettings()
        settings.prayerPreferences[.aksam] = PrayerPreference(enabled: false)
        settings.prayerPreferences[.imsak] = PrayerPreference(enabled: false)
        let now = RamadanTests.date(2027, 2, 10, 1, 0)
        let days = Self.days(from: RamadanTests.date(2027, 2, 10), count: 2)
        var planner = NotificationPlanner(horizonDays: 2)
        planner.budget = 1_000
        let plan = planner.plan(now: now, days: days, settings: settings, timeZone: Self.tz, content: Self.sampleItem, ramadan: Self.ramadanClosure())
        #expect(!plan.contains { $0.title == "İftar vakti" })
        #expect(!plan.contains { $0.prayer == .aksam })
        #expect(plan.filter { $0.kind == .sahur }.count == 2)

        settings.sahurReminderMinutes = 0
        let off = planner.plan(now: now, days: days, settings: settings, timeZone: Self.tz, content: Self.sampleItem, ramadan: Self.ramadanClosure())
        #expect(!off.contains { $0.kind == .sahur })

        // Ramazan dışında sahur üretilmez ve metinler değişmez.
        settings.sahurReminderMinutes = 45
        settings.prayerPreferences[.aksam] = PrayerPreference(enabled: true)
        let outside = planner.plan(now: now, days: days, settings: settings, timeZone: Self.tz, content: Self.sampleItem, ramadan: { _ in nil })
        #expect(!outside.contains { $0.kind == .sahur })
        #expect(outside.filter { $0.prayer == .aksam }.allSatisfy { $0.title == "Akşam vakti" })
    }

    @Test("AC-9 / RM-FR-050: Onaysızken bildirimlerde Sahur/bayram/gün metni görünmez; onaylıyken görünür")
    func ac9_noUnreviewedTextInNotifications() {
        let settings = Self.fullSettings()
        let now = RamadanTests.date(2027, 2, 10, 1, 0)
        let days = Self.days(from: RamadanTests.date(2027, 2, 10), count: 3)
        var planner = NotificationPlanner(horizonDays: 3)
        planner.budget = 1_000
        let shipped = planner.plan(now: now, days: days, settings: settings, timeZone: Self.tz, content: Self.sampleItem, ramadan: Self.ramadanClosure())
        let texts = shipped.flatMap { [$0.title, $0.body] }
        for banned in ["Sahur", "sahur", "Ramazan'ın", "bayram", "Kadir"] {
            #expect(!texts.contains { $0.contains(banned) }, "\(banned)")
        }
        let sahur = shipped.filter { $0.kind == .sahur }
        #expect(sahur.allSatisfy { $0.title == "İmsak vaktine 45 dakika kaldı" && $0.body.hasPrefix("İmsak ") })

        let reviewed = planner.plan(now: now, days: days, settings: settings, timeZone: Self.tz, content: Self.sampleItem,
                                    ramadan: Self.ramadanClosure(), copy: RamadanCopy(reviewedKeys: Set(RamadanCopy.Key.allCases)))
        #expect(reviewed.contains { $0.kind == .sahur && $0.title == "Sahur için 45 dakika kaldı" })
        #expect(reviewed.contains { $0.prayer == .imsak && $0.kind == .prayer && $0.body.hasPrefix("Sahur sona erdi · ") })
    }
}
