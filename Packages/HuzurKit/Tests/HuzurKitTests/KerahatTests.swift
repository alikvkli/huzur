import Foundation
import HuzurKit
import Testing

@Suite("Kerahat: aralıklar ve durum (specs/007-kerahat)")
struct KerahatTests {
    static let tz = TimeZone(identifier: "Europe/Istanbul")!

    static func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    /// 2027-06-01 için elle kurulmuş vakitler; `d` ile gün kaydırılır.
    static func day(
        _ d: Int = 1,
        gunes: (Int, Int) = (5, 30), ogle: (Int, Int) = (13, 0), aksam: (Int, Int) = (20, 30)
    ) -> DayPrayerTimes {
        DayPrayerTimes(day: date(2027, 6, d, 0), times: [
            .imsak: date(2027, 6, d, 3, 30),
            .gunes: date(2027, 6, d, gunes.0, gunes.1),
            .ogle: date(2027, 6, d, ogle.0, ogle.1),
            .ikindi: date(2027, 6, d, 17, 0),
            .aksam: date(2027, 6, d, aksam.0, aksam.1),
            .yatsi: date(2027, 6, d, 22, 15),
        ])
    }

    let calc = KerahatCalculator()

    // AC-1
    @Test func defaultIntervals() {
        let i = calc.intervals(for: Self.day())
        #expect(i == [
            KerahatInterval(kind: .afterSunrise, start: Self.date(2027, 6, 1, 5, 30), end: Self.date(2027, 6, 1, 6, 15)),
            KerahatInterval(kind: .beforeNoon, start: Self.date(2027, 6, 1, 12, 50), end: Self.date(2027, 6, 1, 13, 0)),
            KerahatInterval(kind: .beforeSunset, start: Self.date(2027, 6, 1, 19, 45), end: Self.date(2027, 6, 1, 20, 30)),
        ])
    }

    @Test func defaultConfigurationValues() {
        let c = KerahatConfiguration.default
        #expect(c.afterSunriseMinutes == 45 && c.beforeNoonMinutes == 10 && c.beforeSunsetMinutes == 45)
    }

    // AC-2: başlangıç içeride, bitiş dışarıda.
    @Test func boundaryInstants() {
        let days = [Self.day()]
        let sunrise = calc.intervals(for: Self.day())[0]
        #expect(calc.status(at: sunrise.start, days: days) == .inside(sunrise))
        #expect(calc.status(at: sunrise.end - 1, days: days) == .inside(sunrise))
        let after = calc.status(at: sunrise.end, days: days)
        #expect(!after.isKerahat)
        #expect(after == .outside(next: calc.intervals(for: Self.day())[1]))
        // Öğle anı istivanın dışındadır.
        #expect(!calc.status(at: Self.date(2027, 6, 1, 13, 0), days: days).isKerahat)
        #expect(calc.status(at: Self.date(2027, 6, 1, 20, 29), days: days).isKerahat)
        #expect(!calc.status(at: Self.date(2027, 6, 1, 20, 30), days: days).isKerahat)
    }

    // AC-3: gece yarısını aşan sorgu.
    @Test func midnightRollsToNextSunrise() {
        let days = [Self.day(1), Self.day(2)]
        let tomorrowSunrise = calc.intervals(for: Self.day(2))[0]
        #expect(calc.status(at: Self.date(2027, 6, 1, 23, 30), days: days) == .outside(next: tomorrowSunrise))
        #expect(calc.status(at: Self.date(2027, 6, 2, 0, 10), days: days) == .outside(next: tomorrowSunrise))
        // Son günün akşamından sonra veri yoksa sıradaki aralık bilinmez.
        #expect(calc.status(at: Self.date(2027, 6, 2, 21, 0), days: days) == .outside(next: nil))
    }

    @Test func scheduleQueryCrossesMidnight() throws {
        var s = UserSettings()
        s.location = SavedLocation(
            name: "İstanbul",
            coordinates: Coordinates(latitude: 41.0082, longitude: 28.9784),
            timeZoneIdentifier: "Europe/Istanbul"
        )
        let schedule = try #require(s.schedule())
        let tomorrow = calc.intervals(for: schedule.day(Self.date(2027, 6, 2, 12)))
        for t in [Self.date(2027, 6, 1, 23, 30), Self.date(2027, 6, 2, 0, 5)] {
            #expect(calc.status(at: t, schedule: schedule) == .outside(next: tomorrow.first))
        }
        let sunrise = try #require(tomorrow.first)
        #expect(sunrise.kind == .afterSunrise)
        #expect(calc.status(at: sunrise.start + 60, schedule: schedule) == .inside(sunrise))
    }

    // AC-4
    @Test func zeroDurationSkipsKind() {
        let c = KerahatCalculator(configuration: .init(afterSunriseMinutes: 0, beforeNoonMinutes: 10, beforeSunsetMinutes: 0))
        #expect(c.intervals(for: Self.day()).map(\.kind) == [.beforeNoon])
    }

    @Test func overlappingIntervalsAreClipped() {
        // Kış/yüksek enlem benzeri kısa gün: Güneş 11:30, Öğle 12:00, Akşam 12:30.
        let d = Self.day(gunes: (11, 30), ogle: (12, 0), aksam: (12, 30))
        let i = calc.intervals(for: d)
        // Ham: doğuş [11:30, 12:15), gurub [11:45, 12:30), istiva [11:50, 12:00).
        // Doğuş korunur, gurub 12:15'e çekilir, istiva tamamen kapsandığı için atılır.
        #expect(i == [
            KerahatInterval(kind: .afterSunrise, start: Self.date(2027, 6, 1, 11, 30), end: Self.date(2027, 6, 1, 12, 15)),
            KerahatInterval(kind: .beforeSunset, start: Self.date(2027, 6, 1, 12, 15), end: Self.date(2027, 6, 1, 12, 30)),
        ])
        // Birleşim korunur: 11:30–12:30 arası her an kerahattir.
        #expect(calc.status(at: Self.date(2027, 6, 1, 11, 55), days: [d]).isKerahat)
        #expect(calc.status(at: Self.date(2027, 6, 1, 12, 20), days: [d]).isKerahat)
    }

    // AC-5
    @Test func outOfOrderTimesProduceNothing() {
        let d = Self.day(gunes: (13, 30), ogle: (13, 0), aksam: (20, 30))
        #expect(calc.intervals(for: d).isEmpty)
        #expect(calc.status(at: Self.date(2027, 6, 1, 13, 40), days: [d]) == .outside(next: nil))
    }

    @Test(arguments: [(6, 21), (12, 21), (3, 20)])
    func highLatitudeInvariants(month: Int, dayOfMonth: Int) throws {
        var s = UserSettings()
        s.location = SavedLocation(
            name: "Tromsø",
            coordinates: Coordinates(latitude: 69.6492, longitude: 18.9553),
            timeZoneIdentifier: "Europe/Oslo"
        )
        let schedule = try #require(s.schedule())
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Oslo")!
        let noon = cal.date(from: DateComponents(year: 2027, month: month, day: dayOfMonth, hour: 12))!
        let i = calc.intervals(for: schedule.day(noon))
        #expect(i.count <= 3)
        #expect(i.allSatisfy { $0.start < $0.end })
        for (a, b) in zip(i, i.dropFirst()) { #expect(a.end <= b.start) }
        // Sorgu çökmeden çalışır.
        _ = calc.status(at: noon, schedule: schedule)
    }

    @Test func configurationCodableRoundTrip() throws {
        let c = KerahatConfiguration(afterSunriseMinutes: 50, beforeNoonMinutes: 5, beforeSunsetMinutes: 40)
        let data = try JSONEncoder().encode(c)
        #expect(try JSONDecoder().decode(KerahatConfiguration.self, from: data) == c)
    }
}
