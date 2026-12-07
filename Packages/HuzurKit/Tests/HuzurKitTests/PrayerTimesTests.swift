import Foundation
import HuzurKit
import Testing

@Suite("PrayerTimes & PrayerSchedule Tests")
struct PrayerTimesTests {
    private static func makeDate(
        year: Int,
        month: Int,
        day: Int,
        hour: Int = 12,
        minute: Int = 0,
        second: Int = 0,
        timeZone: TimeZone
    ) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal.date(
            from: DateComponents(
                year: year,
                month: month,
                day: day,
                hour: hour,
                minute: minute,
                second: second
            )
        )!
    }

    // MARK: - AC-1 (FR-002, NFR-002): Istanbul summer solstice astronomical & Diyanet times

    @Test("AC-1 / FR-002 / NFR-002: Istanbul 2026-06-21 astronomical sunrise/sunset and Diyanet temkin")
    func ac1_istanbulSummerSolsticeSunriseSunsetAndTemkin() throws {
        let tz = try #require(TimeZone(identifier: "Europe/Istanbul"))
        let istanbul = Coordinates(latitude: 41.0082, longitude: 28.9784)
        let queryDate = Self.makeDate(year: 2026, month: 6, day: 21, timeZone: tz)

        let astroCalc = PrayerTimeCalculator(
            coordinates: istanbul,
            parameters: CalculationMethod.diyanet.parameters.withoutTemkin(),
            asrMethod: .standard,
            timeZone: tz
        )
        let diyanetCalc = PrayerTimeCalculator(
            coordinates: istanbul,
            parameters: CalculationMethod.diyanet.parameters,
            asrMethod: .standard,
            timeZone: tz
        )

        let astro = astroCalc.times(on: queryDate)
        let diyanet = diyanetCalc.times(on: queryDate)

        // Expected astronomical sunrise: 05:32 ± 2 min local
        let expectedSunrise = Self.makeDate(year: 2026, month: 6, day: 21, hour: 5, minute: 32, timeZone: tz)
        let sunriseDiffSeconds = abs(astro[.gunes].timeIntervalSince(expectedSunrise))
        #expect(
            sunriseDiffSeconds <= 2 * 60,
            "Astronomical sunrise \(astro[.gunes]) should be within ±2 min of 05:32 (diff: \(sunriseDiffSeconds)s)"
        )

        // Diyanet gunes is 7 min before astronomical sunrise (±1 min for rounding)
        let gunesTemkinDiff = astro[.gunes].timeIntervalSince(diyanet[.gunes])
        #expect(
            abs(gunesTemkinDiff - 7 * 60) <= 60,
            "Diyanet gunes should be 7 min (±1 min) before astronomical sunrise (actual diff: \(gunesTemkinDiff)s)"
        )

        // Expected astronomical sunset: 20:39 ± 2 min local
        let expectedSunset = Self.makeDate(year: 2026, month: 6, day: 21, hour: 20, minute: 39, timeZone: tz)
        let sunsetDiffSeconds = abs(astro[.aksam].timeIntervalSince(expectedSunset))
        #expect(
            sunsetDiffSeconds <= 2 * 60,
            "Astronomical sunset \(astro[.aksam]) should be within ±2 min of 20:39 (diff: \(sunsetDiffSeconds)s)"
        )

        // FR-002: Verify remaining Diyanet temkins (Ogle +5, Ikindi +4, Aksam +7, Imsak 0, Yatsi 0)
        #expect(abs(diyanet[.ogle].timeIntervalSince(astro[.ogle]) - 5 * 60) <= 60)
        #expect(abs(diyanet[.ikindi].timeIntervalSince(astro[.ikindi]) - 4 * 60) <= 60)
        #expect(abs(diyanet[.aksam].timeIntervalSince(astro[.aksam]) - 7 * 60) <= 60)
        #expect(diyanet[.imsak] == astro[.imsak])
        #expect(diyanet[.yatsi] == astro[.yatsi])
    }

    // MARK: - FR-001: Chronological & same-calendar-day invariant across cities and 12 months

    struct CityFixture: Sendable, CustomTestStringConvertible {
        let name: String
        let coordinates: Coordinates
        let timeZoneID: String
        var testDescription: String { name }
    }

    static let worldCities: [CityFixture] = [
        CityFixture(name: "Istanbul", coordinates: Coordinates(latitude: 41.0082, longitude: 28.9784), timeZoneID: "Europe/Istanbul"),
        CityFixture(name: "Ankara", coordinates: Coordinates(latitude: 39.9334, longitude: 32.8597), timeZoneID: "Europe/Istanbul"),
        CityFixture(name: "Van", coordinates: Coordinates(latitude: 38.4891, longitude: 43.4089), timeZoneID: "Europe/Istanbul"),
        CityFixture(name: "London", coordinates: Coordinates(latitude: 51.5074, longitude: -0.1278), timeZoneID: "Europe/London"),
        CityFixture(name: "Jakarta", coordinates: Coordinates(latitude: -6.2088, longitude: 106.8456), timeZoneID: "Asia/Jakarta"),
        CityFixture(name: "Sydney", coordinates: Coordinates(latitude: -33.8688, longitude: 151.2093), timeZoneID: "Australia/Sydney"),
        CityFixture(name: "Tokyo", coordinates: Coordinates(latitude: 35.6762, longitude: 139.6503), timeZoneID: "Asia/Tokyo"),
    ]

    @Test("FR-001: All 6 prayer times are strictly chronological and on the local calendar day across 12 months", arguments: worldCities)
    func fr001_orderAndSameDayInvariantAcrossTwelveMonths(city: CityFixture) throws {
        let tz = try #require(TimeZone(identifier: city.timeZoneID))
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz

        let calc = PrayerTimeCalculator(
            coordinates: city.coordinates,
            parameters: CalculationMethod.diyanet.parameters,
            asrMethod: .standard,
            timeZone: tz
        )

        let start = Self.makeDate(year: 2026, month: 1, day: 1, timeZone: tz)
        let schedule = PrayerSchedule(calculator: calc)
        let allDays = schedule.days(from: start, count: 365)
        #expect(allDays.count == 365)

        for dayTimes in allDays {
            let expectedDayComps = cal.dateComponents([.year, .month, .day], from: dayTimes.day)
            let ordered = dayTimes.ordered

            #expect(ordered.count == 6)

            for i in 0..<(ordered.count - 1) {
                #expect(
                    ordered[i].date < ordered[i + 1].date,
                    "\(city.name) \(expectedDayComps): \(ordered[i].prayer) (\(ordered[i].date)) must be < \(ordered[i + 1].prayer) (\(ordered[i + 1].date))"
                )
            }

            for (prayer, time) in ordered {
                let comps = cal.dateComponents([.year, .month, .day], from: time)
                #expect(
                    comps.year == expectedDayComps.year
                        && comps.month == expectedDayComps.month
                        && comps.day == expectedDayComps.day,
                    "\(city.name) \(expectedDayComps): \(prayer) landed on \(comps) instead of local calendar day"
                )
            }
        }
    }

    // MARK: - AC-5 / FR-004: High latitudes (Oslo & Tromsø on summer and winter solstices)

    @Test("AC-5 / FR-004: High-latitude Oslo and Tromsø produce all 6 chronological times on summer and winter solstices")
    func ac5_fr004_highLatitudeOsloAndTromsoSolstices() throws {
        let tz = try #require(TimeZone(identifier: "Europe/Oslo"))
        let highLatCities = [
            ("Oslo", Coordinates(latitude: 59.91, longitude: 10.75)),
            ("Tromsø", Coordinates(latitude: 69.65, longitude: 18.96)),
        ]
        let solstices = [
            Self.makeDate(year: 2026, month: 6, day: 21, timeZone: tz),
            Self.makeDate(year: 2026, month: 12, day: 21, timeZone: tz),
        ]

        for (name, coords) in highLatCities {
            let calc = PrayerTimeCalculator(
                coordinates: coords,
                parameters: CalculationMethod.diyanet.parameters,
                asrMethod: .standard,
                timeZone: tz
            )
            for date in solstices {
                let dayTimes = calc.times(on: date)
                #expect(dayTimes.times.count == 6, "\(name) on \(date) should produce all 6 prayer times")

                let ordered = dayTimes.ordered
                for i in 0..<(ordered.count - 1) {
                    #expect(
                        ordered[i].date < ordered[i + 1].date,
                        "\(name) on \(date): \(ordered[i].prayer) (\(ordered[i].date)) must precede \(ordered[i + 1].prayer) (\(ordered[i + 1].date))"
                    )
                }
            }
        }
    }

    // MARK: - FR-003: Hanafi Asr & Umm al-Qura Yatsi interval

    @Test("FR-003: Hanafi asr is later than standard asr; Umm al-Qura yatsi equals aksam + 90 minutes")
    func fr003_hanafiAsrAndUmmAlQuraYatsiInterval() throws {
        let tz = try #require(TimeZone(identifier: "Europe/Istanbul"))
        let istanbul = Coordinates(latitude: 41.0082, longitude: 28.9784)
        let date = Self.makeDate(year: 2026, month: 6, day: 21, timeZone: tz)

        let standardCalc = PrayerTimeCalculator(
            coordinates: istanbul,
            parameters: CalculationMethod.diyanet.parameters,
            asrMethod: .standard,
            timeZone: tz
        )
        let hanafiCalc = PrayerTimeCalculator(
            coordinates: istanbul,
            parameters: CalculationMethod.diyanet.parameters,
            asrMethod: .hanafi,
            timeZone: tz
        )

        let standardTimes = standardCalc.times(on: date)
        let hanafiTimes = hanafiCalc.times(on: date)
        #expect(hanafiTimes[.ikindi] > standardTimes[.ikindi])

        // Umm al-Qura: Makkah coordinates, aksam temkin == 0, yatsi = aksam + 90 min
        let makkahTZ = try #require(TimeZone(identifier: "Asia/Riyadh"))
        let makkah = Coordinates(latitude: 21.4225, longitude: 39.8262)
        let makkahDate = Self.makeDate(year: 2026, month: 6, day: 21, timeZone: makkahTZ)
        let ummAlQuraParams = CalculationMethod.ummAlQura.parameters
        #expect((ummAlQuraParams.temkin[.aksam] ?? 0) == 0)

        let ummAlQuraCalc = PrayerTimeCalculator(
            coordinates: makkah,
            parameters: ummAlQuraParams,
            asrMethod: .standard,
            timeZone: makkahTZ
        )
        let ummAlQuraTimes = ummAlQuraCalc.times(on: makkahDate)
        #expect(ummAlQuraTimes[.yatsi].timeIntervalSince(ummAlQuraTimes[.aksam]) == 90 * 60)
    }

    // MARK: - FR-005: Minute rounding (seconds == 0)

    @Test("FR-005: All calculated prayer times are rounded to exact minutes with seconds == 0")
    func fr005_allPrayerTimesHaveZeroSeconds() throws {
        let tz = try #require(TimeZone(identifier: "Europe/Istanbul"))
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz

        let calc = PrayerTimeCalculator(
            coordinates: Coordinates(latitude: 41.0082, longitude: 28.9784),
            timeZone: tz
        )
        let schedule = PrayerSchedule(calculator: calc)
        let start = Self.makeDate(year: 2026, month: 1, day: 1, timeZone: tz)

        for day in schedule.days(from: start, count: 60) {
            for (_, date) in day.ordered {
                let comps = cal.dateComponents([.second, .nanosecond], from: date)
                #expect(comps.second == 0)
                #expect((comps.nanosecond ?? 0) == 0)
            }
        }
    }

    // MARK: - DST Transitions: Europe/London 2026-03-29 and 2026-10-25

    @Test("FR-001 / US-1: DST transitions in Europe/London (2026-03-29 & 2026-10-25) produce sane times and consecutive distinct days")
    func dst_londonSpringForwardAndFallBack() throws {
        let tz = try #require(TimeZone(identifier: "Europe/London"))
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz

        let calc = PrayerTimeCalculator(
            coordinates: Coordinates(latitude: 51.5074, longitude: -0.1278),
            parameters: CalculationMethod.diyanet.parameters,
            timeZone: tz
        )
        let schedule = PrayerSchedule(calculator: calc)

        // Check both spring-forward (2026-03-29) and fall-back (2026-10-25) windows
        let windows = [
            (year: 2026, month: 3, startDay: 27, count: 5),
            (year: 2026, month: 10, startDay: 23, count: 5),
        ]

        for w in windows {
            let fromDate = Self.makeDate(year: w.year, month: w.month, day: w.startDay, hour: 0, minute: 30, timeZone: tz)
            let days = schedule.days(from: fromDate, count: w.count)
            #expect(days.count == w.count)
            #expect(Set(days.map(\.day)).count == w.count)

            for (offset, dayTimes) in days.enumerated() {
                let dayComps = cal.dateComponents([.year, .month, .day], from: dayTimes.day)
                #expect(dayComps.year == w.year)
                #expect(dayComps.month == w.month)
                #expect(dayComps.day == w.startDay + offset)

                let ordered = dayTimes.ordered
                for i in 0..<(ordered.count - 1) {
                    #expect(ordered[i].date < ordered[i + 1].date)
                }

                // Sane local hour ranges for London in late March / late October
                let imsakHour = cal.component(.hour, from: dayTimes[.imsak])
                let gunesHour = cal.component(.hour, from: dayTimes[.gunes])
                let ogleHour = cal.component(.hour, from: dayTimes[.ogle])
                let ikindiHour = cal.component(.hour, from: dayTimes[.ikindi])
                let aksamHour = cal.component(.hour, from: dayTimes[.aksam])
                let yatsiHour = cal.component(.hour, from: dayTimes[.yatsi])

                #expect((3...6).contains(imsakHour))
                #expect((5...8).contains(gunesHour))
                #expect((11...13).contains(ogleHour))
                #expect((14...17).contains(ikindiHour))
                #expect((16...20).contains(aksamHour))
                #expect((18...22).contains(yatsiHour))
            }
        }
    }

    // MARK: - US-1 / US-5: PrayerSchedule.next(after:) and current(at:)

    @Test("US-1 / US-5: PrayerSchedule.next(after:) and current(at:) handle mid-day, before imsak, and after yatsi")
    func schedule_nextAndCurrentAcrossDayBoundaries() throws {
        let tz = try #require(TimeZone(identifier: "Europe/Istanbul"))
        let calc = PrayerTimeCalculator(
            coordinates: Coordinates(latitude: 41.0082, longitude: 28.9784),
            timeZone: tz
        )
        let schedule = PrayerSchedule(calculator: calc)

        let yesterdayDate = Self.makeDate(year: 2026, month: 6, day: 20, timeZone: tz)
        let todayDate = Self.makeDate(year: 2026, month: 6, day: 21, timeZone: tz)
        let tomorrowDate = Self.makeDate(year: 2026, month: 6, day: 22, timeZone: tz)

        let yesterday = schedule.day(yesterdayDate)
        let today = schedule.day(todayDate)
        let tomorrow = schedule.day(tomorrowDate)

        // 1. Before today's imsak -> current is yesterday's yatsi, next is today's imsak
        let beforeImsak = today[.imsak].addingTimeInterval(-30 * 60)
        let currentBeforeImsak = schedule.current(at: beforeImsak)
        #expect(currentBeforeImsak.prayer == .yatsi)
        #expect(currentBeforeImsak.date == yesterday[.yatsi])

        let nextBeforeImsak = schedule.next(after: beforeImsak)
        #expect(nextBeforeImsak.prayer == .imsak)
        #expect(nextBeforeImsak.date == today[.imsak])

        // 2. Exactly at ogle -> current is ogle, next is ikindi
        let atOgle = today[.ogle]
        let currentAtOgle = schedule.current(at: atOgle)
        #expect(currentAtOgle.prayer == .ogle)
        #expect(currentAtOgle.date == today[.ogle])

        let nextAtOgle = schedule.next(after: atOgle)
        #expect(nextAtOgle.prayer == .ikindi)
        #expect(nextAtOgle.date == today[.ikindi])

        // 3. Between ogle and ikindi -> current is ogle, next is ikindi
        let midAfternoon = today[.ogle].addingTimeInterval(45 * 60)
        #expect(schedule.current(at: midAfternoon).prayer == .ogle)
        #expect(schedule.next(after: midAfternoon).prayer == .ikindi)

        // 4. After today's yatsi -> current is today's yatsi, next is tomorrow's imsak
        let afterYatsi = today[.yatsi].addingTimeInterval(20 * 60)
        let currentAfterYatsi = schedule.current(at: afterYatsi)
        #expect(currentAfterYatsi.prayer == .yatsi)
        #expect(currentAfterYatsi.date == today[.yatsi])

        let nextAfterYatsi = schedule.next(after: afterYatsi)
        #expect(nextAfterYatsi.prayer == .imsak)
        #expect(nextAfterYatsi.date == tomorrow[.imsak])
    }

    @Test("AC-5 / FR-004 / US-5: Polar midnight boundary in Tromsø keeps next(after:) and current(at:) consistent and handles negative/high elevation")
    func ac5_fr004_polarMidnightScheduleAndElevationEdgeCases() throws {
        let osloTZ = try #require(TimeZone(identifier: "Europe/Oslo"))
        let tromsoCalc = PrayerTimeCalculator(
            coordinates: Coordinates(latitude: 69.65, longitude: 18.96, elevation: 2_500),
            timeZone: osloTZ
        )
        let tromsoSchedule = PrayerSchedule(calculator: tromsoCalc)
        let june21 = Self.makeDate(year: 2026, month: 6, day: 21, timeZone: osloTZ)
        let day21 = tromsoSchedule.day(june21)
        #expect(day21.times.count == 6)

        // Between June 21 aksam and June 21 yatsi (which falls shortly after 00:00 on June 22 in Tromsø)
        let midBetweenAksamAndYatsi = day21[.aksam].addingTimeInterval(
            day21[.yatsi].timeIntervalSince(day21[.aksam]) / 2
        )
        #expect(tromsoSchedule.current(at: midBetweenAksamAndYatsi).prayer == .aksam)
        #expect(tromsoSchedule.next(after: midBetweenAksamAndYatsi).prayer == .yatsi)
        #expect(tromsoSchedule.next(after: midBetweenAksamAndYatsi).date == day21[.yatsi])

        // Below-sea-level elevation (e.g. -400m) must not produce NaN or crash
        let deadSeaTZ = try #require(TimeZone(identifier: "Asia/Jerusalem"))
        let belowSeaCalc = PrayerTimeCalculator(
            coordinates: Coordinates(latitude: 31.5, longitude: 35.5, elevation: -400),
            timeZone: deadSeaTZ
        )
        let belowSeaTimes = belowSeaCalc.times(on: Self.makeDate(year: 2026, month: 3, day: 20, timeZone: deadSeaTZ))
        #expect(belowSeaTimes.times.count == 6)
        for i in 0..<(belowSeaTimes.ordered.count - 1) {
            #expect(belowSeaTimes.ordered[i].date < belowSeaTimes.ordered[i + 1].date)
        }
    }

    // MARK: - UX-FR-042: AsrMethod displayName & caption

    @Test("UX-FR-042: AsrMethod exposes updated Turkish displayName and explanatory caption")
    func uxFr042_asrMethodDisplayNameAndCaption() {
        #expect(AsrMethod.standard.displayName == "Asr-ı evvel (Diyanet)")
        #expect(AsrMethod.hanafi.displayName == "Asr-ı sânî")
        #expect(
            AsrMethod.standard.caption
                == "İkindi, gölge boyun bir katı olunca girer. Diyanet bu hesabı kullanır."
        )
        #expect(
            AsrMethod.hanafi.caption
                == "İkindi, gölge boyun iki katı olunca girer. Diyanet takviminden daha geç çıkar."
        )
    }
}
