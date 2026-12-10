import Foundation
import VakitKit
import Testing

struct ReligiousDaysTests {
    private let copy = RemoteCopy(bundle: nil)

    @Test func daysDecodingValidatesEntriesIndependently() throws {
        let fixture = try DaysBundle.decode(RemoteFixture.data(.days))
        #expect(fixture.items.map(\.kind) == [.kandil, .kandil, .bayram])
        #expect(fixture.items.last?.endDate == CivilDate(strictISO: "2027-05-19"))

        let mixed = try DaysBundle.decode(Data("""
        {"items":[
          {"id":"future","name":"Özel Gün","type":"new","date":"2026-12-10"},
          {"id":"future","name":"Yinelenen","type":"gun","date":"2026-12-10"},
          {"id":"invalid","name":"Geçersiz Tarih","type":"gun","date":"2026-02-29"},
          {"id":"long","name":"Uzun Aralık","type":"bayram","date":"2026-12-10","endDate":"2026-12-17"},
          {"id":"reverse","name":"Ters Aralık","type":"bayram","date":"2026-12-10","endDate":"2026-12-09"},
          {"id":"draft","name":"Taslak","type":"gun","date":"2026-12-10","reviewed":false}
        ]}
        """.utf8))
        #expect(mixed.items.map(\.id) == ["future"])
        #expect(mixed.items.first?.kind == .gun)
        #expect(throws: DecodingError.self) { try DaysBundle.decode(Data("{}".utf8)) }
    }

    @Test func flagAndOptionalPackage() throws {
        let old = try RemoteFixture.effective(replacing: [.days: Data("{}".utf8)])
        #expect(old.isReady)
        #expect(old.days == nil)
        #expect(!old.flags.religiousDays)
        #expect(old.religiousDaysCalendar(at: .now) == nil)

        let flags = try JSONDecoder().decode(FlagOverrides.self, from: Data(#"{"religiousDays":true}"#.utf8))
        #expect(flags.resolved(over: EffectiveRemoteConfig.fallbackFlags).religiousDays)

        let settings = try JSONDecoder().decode(UserSettings.self, from: Data("{}".utf8))
        #expect(settings.religiousDaysNotificationsEnabled)
    }

    @Test func mergesReviewedRamadanAndRetainsBayramDuration() throws {
        let days = try DaysBundle.decode(Data("""
        {"items":[
          {"id":"bayram","name":"Ramazan Bayramı","type":"bayram","date":"2027-03-09","greetingCategory":"ramazan"},
          {"id":"arife","name":"Ramazan Bayramı Arifesi","type":"gun","date":"2027-03-08"}
        ]}
        """.utf8))
        let ramadan = try reviewedRamadan()
        let before = try instant("2027-02-01T09:30:00+03:00")
        let combined = ReligiousDaysCalendar(days: days, ramadan: ramadan, now: before)
        #expect(combined.entries.map(\.item.name) == [
            "Ramazan Başlangıcı", "Kadir Gecesi", "Ramazan Bayramı Arifesi", "Ramazan Bayramı",
        ])
        #expect(combined.entries.last?.duration == 3)
        #expect(combined.entries.last?.item.greetingCategory == "ramazan")
        #expect(ReligiousDaysCalendar(days: nil, ramadan: ramadan, now: before).entries.count == 4)

        let during = ReligiousDaysCalendar(days: days, ramadan: ramadan, now: try instant("2027-03-10T00:15:00+03:00"))
        let nearest = try #require(during.nearest)
        #expect(during.entries.count == 1)
        #expect(nearest.visibleDate == during.today)
        #expect(nearest.upcomingText(copy: copy) == "Ramazan Bayramı · 2. gün")

        let after = ReligiousDaysCalendar(days: days, ramadan: ramadan, now: try instant("2027-03-12T00:00:00+03:00"))
        #expect(after.entries.isEmpty)
    }

    @Test func turkeyDayRelativeLabelsAndTwelveMonthWindow() throws {
        let days = try DaysBundle.decode(Data("""
        {"items":[
          {"id":"a","name":"Regaip Kandili","type":"kandil","date":"2026-12-10"},
          {"id":"b","name":"Aşure Günü","type":"gun","date":"2026-12-11"},
          {"id":"c","name":"Berat Kandili","type":"kandil","date":"2026-12-15"},
          {"id":"d","name":"Son Gün","type":"gun","date":"2027-12-09"},
          {"id":"e","name":"Sonraki Yıl","type":"gun","date":"2027-12-10"}
        ]}
        """.utf8))
        let calendar = ReligiousDaysCalendar(days: days, ramadan: nil, now: try instant("2026-12-09T21:10:00Z"))
        #expect(calendar.today == CivilDate(strictISO: "2026-12-10"))
        #expect(calendar.entries.map(\.item.id) == ["a", "b", "c", "d"])
        #expect(calendar.entries.prefix(3).map { $0.upcomingText(copy: copy) } == [
            "Bu gece Regaip Kandili", "Yarın Aşure Günü", "Berat Kandili · 5 gün sonra",
        ])
        #expect(calendar.entries.prefix(3).map { String(localized: $0.remainingLabel) } == ["Bu gece", "Yarın", "5 gün"])

        let tomorrow = ReligiousDaysCalendar(days: days, ramadan: nil, now: try instant("2026-12-10T21:00:00Z"))
        #expect(tomorrow.nearest?.upcomingText(copy: copy) == "Bugün Aşure Günü")
    }

    @Test func hijriOffsetUsesUmmAlQuraAndValidatesCalc() throws {
        let now = try instant("2026-12-09T21:30:00Z")
        let baseline = ReligiousDaysCalendar(days: nil, ramadan: nil, now: now)
        let buffer = try RemoteFixture.data(.calc)
        let object = try #require(JSONSerialization.jsonObject(with: buffer) as? [String: Any])
        let defaults = try #require(object["defaults"] as? [String: Any])
        #expect(try CalcBundle.decode(buffer).defaults.hijriOffset == 0)

        for (input, expected) in [(-3, 0), (-2, -2), (2, 2), (3, 0)] {
            var modified = object
            modified["defaults"] = defaults.merging(["hijriOffset": input]) { _, replacement in replacement }
            let calc = try CalcBundle.decode(JSONSerialization.data(withJSONObject: modified))
            #expect(calc.defaults.hijriOffset == expected)
            let shifted = ReligiousDaysCalendar(days: nil, ramadan: nil, now: now, hijriOffset: calc.defaults.hijriOffset)
            #expect(shifted.hijriDate(for: shifted.today) == baseline.hijriDate(for: baseline.today.adding(days: expected)))
        }

        var modified = object
        modified["defaults"] = defaults.merging(["hijriOffset": 1.5]) { _, replacement in replacement }
        #expect(try CalcBundle.decode(JSONSerialization.data(withJSONObject: modified)).defaults.hijriOffset == 0)
        let hijri = baseline.hijriDate(for: baseline.today)
        var ummAlQura = Calendar(identifier: .islamicUmmAlQura)
        ummAlQura.timeZone = ReligiousDaysCalendar.timeZone
        let parts = ummAlQura.dateComponents([.day, .month, .year], from: now)
        #expect(parts.month == 7)
        #expect(hijri == "\(parts.day!) Recep \(parts.year!)")
    }

    @Test func notificationsUseTurkeyNineAndRemoteCopyWithThreeReminderLimit() throws {
        let now = try instant("2026-12-10T08:00:00+03:00")
        let calendar = ReligiousDaysCalendar(days: try DaysBundle.decode(RemoteFixture.data(.days)),
                                             ramadan: try reviewedRamadan(), now: now)
        let bundle = try CopyBundle.decode(Data("""
        {"strings":{"Bu gece %@. Hayırlı kandiller.":{"tr":"Hayırlı kandiller: %@","group":"Bildirimler"}}}
        """.utf8))
        var settings = UserSettings()
        let planner = NotificationPlanner()
        let plan = planner.plan(now: now, settings: settings, content: nil,
                                religiousDays: calendar, religiousDaysCopy: ReligiousDaysCopy(bundle: bundle))
        #expect(plan.map(\.kind) == [.religiousDay, .religiousDay, .religiousDay])
        #expect(plan.map(\.body) == ["Hayırlı kandiller: Regaip Kandili", "Hayırlı kandiller: Miraç Kandili", "Bugün Ramazan Başlangıcı."])
        #expect(plan.first?.fireDate == (try instant("2026-12-10T06:00:00Z")))
        let afterNine = try instant("2026-12-10T09:01:00+03:00")
        #expect(planner.plan(now: afterNine, settings: settings, content: nil,
                             religiousDays: calendar).first?.body == "Bu gece Miraç Kandili. Hayırlı kandiller.")

        settings.religiousDaysNotificationsEnabled = false
        #expect(planner.plan(now: now, settings: settings, content: nil, religiousDays: calendar).isEmpty)
    }

    @Test func notificationsPreservePrayerSlotsAndUseRemainingBudget() throws {
        let now = try instant("2026-12-10T08:00:00+03:00")
        let calendar = ReligiousDaysCalendar(days: try DaysBundle.decode(RemoteFixture.data(.days)), ramadan: nil, now: now)
        var settings = UserSettings()
        settings.location = SavedLocation(name: "İstanbul", coordinates: .init(latitude: 41.01, longitude: 28.97),
                                          timeZoneIdentifier: "Europe/Istanbul")
        for (budget, expected) in [(64, 0), (8, 3)] {
            let planner = NotificationPlanner(budget: budget, horizonDays: budget == 64 ? 14 : 2)
            if budget == 8 {
                settings.prayerPreferences = Dictionary(uniqueKeysWithValues: Prayer.allCases.map {
                    ($0, PrayerPreference(enabled: $0 == .ogle))
                })
            }
            let base = planner.plan(now: now, settings: settings, content: nil)
            let combined = planner.plan(now: now, settings: settings, content: nil, religiousDays: calendar)
            #expect(combined.filter { $0.kind != .religiousDay } == base)
            #expect(combined.filter { $0.kind == .religiousDay }.count == expected)
            #expect(combined.count <= budget)
        }
    }

    private func reviewedRamadan() throws -> RamadanBundle {
        try RamadanBundle.decode(Data("""
        {"years":[
          {"hijriYear":1448,"start":"2027-02-08","end":"2027-03-09","reviewed":true,"specialDays":[
            {"date":"2027-03-06","key":"kadir"},{"date":"2027-03-08","key":"arife"},{"date":"2027-03-09","key":"bayram"}
          ]},
          {"hijriYear":1449,"start":"2028-01-28","end":"2028-02-26","reviewed":false}
        ]}
        """.utf8))
    }

    private func instant(_ value: String) throws -> Date {
        try #require(ISO8601DateFormatter().date(from: value))
    }
}
