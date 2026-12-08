import Foundation
import HuzurKit
import Testing

@Suite("Ramazan: takvim, durum ve imsakiye")
struct RamadanTests {
    static let tz = TimeZone(identifier: "Europe/Istanbul")!

    static func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    static func istanbulSettings() -> UserSettings {
        var s = UserSettings()
        s.location = SavedLocation(
            name: "İstanbul",
            coordinates: Coordinates(latitude: 41.0082, longitude: 28.9784),
            timeZoneIdentifier: "Europe/Istanbul"
        )
        return s
    }

    static func schedule() -> PrayerSchedule { istanbulSettings().schedule()! }

    /// AC-1'deki örnek gömülü kayıt (Diyanet resmi kaynağıyla doğrulanacak).
    static let bundled1448 = RamadanPeriod(
        hijriYear: 1448,
        start: CivilDate(year: 2027, month: 2, day: 8),
        end: CivilDate(year: 2027, month: 3, day: 9),
        source: .bundled
    )

    // MARK: RM-T10 — RamadanCalendar

    @Test("AC-1 / RM-FR-002: Gömülü kayıt varsa 2027-02-08 03:00 → mod etkin, gün 1, kaynak gömülü")
    func ac1_bundledRecordWins() throws {
        let cal = RamadanCalendar(bundled: [Self.bundled1448], method: .diyanet)
        let now = Self.date(2027, 2, 8, 3, 0)
        let period = try #require(cal.period(containing: now, timeZone: Self.tz))
        #expect(period.source == .bundled)
        #expect(!period.isEstimated)
        #expect(period.hijriYear == 1448)
        #expect(cal.dayNumber(for: now, timeZone: Self.tz) == 1)
        #expect(period.dayCount == 30)
        #expect(cal.dayNumber(for: Self.date(2027, 3, 9, 23, 59), timeZone: Self.tz) == 30)
        #expect(cal.period(containing: Self.date(2027, 3, 10, 0, 0), timeZone: Self.tz) == nil)
        #expect(cal.period(containing: Self.date(2027, 2, 7, 23, 59), timeZone: Self.tz) == nil)
    }

    @Test("AC-2 / RM-FR-002: Gömülü kayıt yoksa Ümmü'l-Kura kullanılır ve tahminidir")
    func ac2_ummAlQuraFallbackIsEstimated() throws {
        let cal = RamadanCalendar(bundled: [], method: .diyanet)
        let period = cal.period(hijriYear: 1448)
        #expect(period.source == .ummAlQura)
        #expect(period.isEstimated)
        #expect(period.start == CivilDate(year: 2027, month: 2, day: 8))
        #expect([29, 30].contains(period.dayCount))
        let inside = try #require(cal.period(containing: Self.date(2027, 2, 20), timeZone: Self.tz))
        #expect(inside.hijriYear == 1448)
    }

    @Test("AC-2 / RM-FR-003: +1 kaydırma başlangıç ve bitişi birer gün ileri taşır; yalnızca o yıl için")
    func ac2_offsetShiftsOnlyThatYear() {
        let plain = RamadanCalendar(bundled: [Self.bundled1448])
        let shifted = RamadanCalendar(bundled: [Self.bundled1448], offsets: [1448: 1])
        let a = plain.period(hijriYear: 1448)
        let b = shifted.period(hijriYear: 1448)
        #expect(b.start == a.start.adding(days: 1))
        #expect(b.end == a.end.adding(days: 1))
        #expect(b.offsetDays == 1)
        #expect(b.dayCount == a.dayCount)
        // Sonraki yıl etkilenmez.
        #expect(shifted.period(hijriYear: 1449) == plain.period(hijriYear: 1449))
        // −1 kaydırma ve aralık dışı değerin sıkıştırılması.
        let back = RamadanCalendar(bundled: [Self.bundled1448], offsets: [1448: -5]).period(hijriYear: 1448)
        #expect(back.start == a.start.adding(days: -1))
        #expect(shifted.dayNumber(for: Self.date(2027, 2, 8, 12), timeZone: Self.tz) == nil)
        #expect(shifted.dayNumber(for: Self.date(2027, 2, 9, 12), timeZone: Self.tz) == 1)
    }

    @Test("Kararlar 8 / RM-FR-002: Yöntem Diyanet değilse gömülü kayıt yok sayılır, Ümmü'l-Kura kullanılır")
    func sourceSelectedByMethodNotCountry() {
        for method in CalculationMethod.allCases {
            let p = RamadanCalendar(bundled: [Self.bundled1448], method: method).period(hijriYear: 1448)
            #expect(p.source == (method == .diyanet ? .bundled : .ummAlQura), "\(method)")
        }
    }

    @Test("RM-T17 / RM-FR-050: ramadan_tr.json 1448–1452'yi içerir; onaysız kayıtlar yüklenmez")
    func bundledJSONLoaderSkipsUnreviewed() throws {
        let records = try RamadanCalendar.loadBundledRecords()
        #expect(Set(records.map(\.hijriYear)) == Set(1448...1452))
        #expect(records.allSatisfy { !$0.source.isEmpty })
        #expect(RamadanCalendar.periods(from: records, includeUnreviewed: true).count == records.count)
        let reviewed = records.filter(\.reviewed)
        #expect(RamadanCalendar.bundledPeriods.count == reviewed.count)
        // Onaysızken uygulama Ümmü'l-Kura tahminine düşer ve "Tarihler tahminidir" notu gösterilir.
        if reviewed.isEmpty {
            #expect(RamadanCalendar().period(hijriYear: 1448).isEstimated)
        }

        let mixed = [
            BundledRamadanRecord(hijriYear: 1448, start: "2027-02-08", end: "2027-03-09", source: "Diyanet", reviewed: true),
            BundledRamadanRecord(hijriYear: 1449, start: "2028-01-28", end: "2028-02-25", source: "Diyanet", reviewed: false),
            BundledRamadanRecord(hijriYear: 1450, start: "2029-01-16", end: "2029-01-17", source: "Diyanet", reviewed: true),
        ]
        #expect(RamadanCalendar.periods(from: mixed).map(\.hijriYear) == [1448])
    }

    @Test("RM-T11 / AC-3: Ümmü'l-Kura, tabular ve gömülü takvim arasındaki fark raporlanır (≤ 1 gün)")
    func ac3_deviationReport() throws {
        let records = try RamadanCalendar.loadBundledRecords()
        let bundled = Dictionary(uniqueKeysWithValues: RamadanCalendar.periods(from: records, includeUnreviewed: true).map { ($0.hijriYear, $0) })
        for year in 1448...1452 {
            let uq = RamadanCalendar.ummAlQuraPeriod(hijriYear: year)
            let tab = RamadanCalendar.hijriMonthRange(hijriYear: year, month: 9, calendar: .islamicTabular)
            let tabDiff = tab.start.days(to: uq.start)
            if tabDiff != 0 {
                print("AC-3 rapor: \(year) Ümmü'l-Kura \(uq.start) / tabular \(tab.start) → \(tabDiff) gün")
            }
            if let b = bundled[year] {
                let diff = b.start.days(to: uq.start)
                if diff != 0 { print("AC-3 rapor: \(year) gömülü \(b.start) / Ümmü'l-Kura \(uq.start) → \(diff) gün") }
                #expect(abs(diff) <= 1, "\(year): gömülü ile Ümmü'l-Kura arasında \(diff) gün")
            }
        }
    }

    // MARK: RM-T12 — RamadanState

    @Test("AC-5 / RM-FR-020: 04:00 → Sahur sonu (İmsak), 12:00 → İftar (Akşam), 21:00 → ertesi günün İmsak'ı")
    func ac5_targets() throws {
        let schedule = Self.schedule()
        let period = Self.bundled1448
        let day = schedule.day(Self.date(2027, 2, 15))
        let tomorrow = schedule.day(Self.date(2027, 2, 16))

        let t4 = try #require(RamadanState.snapshot(at: Self.date(2027, 2, 15, 4, 0), schedule: schedule, period: period))
        #expect(t4.target == .sahurEnds(day[.imsak]))
        #expect(t4.dayNumber == 8)
        #expect(t4.intervalStart == schedule.day(Self.date(2027, 2, 14))[.aksam])

        let t12 = try #require(RamadanState.snapshot(at: Self.date(2027, 2, 15, 12, 0), schedule: schedule, period: period))
        #expect(t12.target == .iftar(day[.aksam]))
        #expect(t12.target?.kind == .iftar)
        #expect(t12.intervalStart == day[.imsak])

        let t21 = try #require(RamadanState.snapshot(at: Self.date(2027, 2, 15, 21, 0), schedule: schedule, period: period))
        #expect(t21.target == .sahurEnds(tomorrow[.imsak]))
        #expect(t21.dayNumber == 8)
        #expect(t21.intervalStart == day[.aksam])
    }

    @Test("AC-4 / RM-FR-004: Son günün Akşam'ından sonra hedef nil; ertesi gün ve ilk gün öncesi akşam mod kapalı")
    func ac4_boundaries() throws {
        let schedule = Self.schedule()
        let period = Self.bundled1448
        let lastDay = schedule.day(Self.date(2027, 3, 9))

        let beforeIftar = try #require(RamadanState.snapshot(at: lastDay[.aksam].addingTimeInterval(-60), schedule: schedule, period: period))
        #expect(beforeIftar.target == .iftar(lastDay[.aksam]))
        #expect(beforeIftar.isLastDay)

        let afterIftar = try #require(RamadanState.snapshot(at: lastDay[.aksam].addingTimeInterval(60), schedule: schedule, period: period))
        #expect(afterIftar.target == nil)
        #expect(afterIftar.isCompleted)
        #expect(RamadanState.target(at: Self.date(2027, 3, 9, 23, 59), schedule: schedule, period: period) == nil)

        #expect(RamadanState.snapshot(at: Self.date(2027, 3, 10, 0, 0), schedule: schedule, period: period) == nil)
        #expect(RamadanState.snapshot(at: Self.date(2027, 2, 7, 21, 0), schedule: schedule, period: period) == nil)

        let firstMidnight = try #require(RamadanState.snapshot(at: Self.date(2027, 2, 8, 0, 0), schedule: schedule, period: period))
        #expect(firstMidnight.dayNumber == 1)
        #expect(firstMidnight.target?.kind == .sahur)
    }

    @Test("RM-FR-005 / Kararlar 4: Kapatma yalnızca o yılın Ramazan'ı için geçerlidir")
    func modeDisabledOnlyForThatYear() {
        var settings = Self.istanbulSettings()
        settings.setRamadanMode(enabled: false, hijriYear: 1448)
        let mode = RamadanMode(settings: settings, bundled: [Self.bundled1448])
        #expect(mode.activePeriod(at: Self.date(2027, 2, 10), timeZone: Self.tz) == nil)
        #expect(mode.snapshot(at: Self.date(2027, 2, 10), schedule: Self.schedule()) == nil)
        // Ertesi yıl mod yeniden açılır.
        let next = RamadanCalendar.ummAlQuraPeriod(hijriYear: 1449)
        #expect(mode.activePeriod(on: next.start.adding(days: 2)) != nil)

        settings.setRamadanMode(enabled: true, hijriYear: 1448)
        #expect(RamadanMode(settings: settings, bundled: [Self.bundled1448]).activePeriod(at: Self.date(2027, 2, 10), timeZone: Self.tz) != nil)
    }

    @Test("RM-FR-010 / Kararlar 3: İmsakiye 30 gün kala ve Ramazan sürerken görünür")
    func imsakiyeVisibilityWindow() {
        let mode = RamadanMode(settings: Self.istanbulSettings(), bundled: [Self.bundled1448])
        #expect(mode.imsakiyePeriod(at: Self.date(2026, 12, 7), timeZone: Self.tz) == nil)
        #expect(mode.imsakiyePeriod(at: Self.date(2027, 1, 9), timeZone: Self.tz)?.hijriYear == 1448)
        #expect(mode.imsakiyePeriod(at: Self.date(2027, 1, 8), timeZone: Self.tz) == nil)
        #expect(mode.imsakiyePeriod(at: Self.date(2027, 3, 1), timeZone: Self.tz)?.hijriYear == 1448)
        #expect(mode.imsakiyePeriod(at: Self.date(2027, 3, 10), timeZone: Self.tz) == nil)
        #expect(mode.relevantHijriYear(at: Self.date(2026, 12, 7), timeZone: Self.tz) == 1448)
    }

    // MARK: RM-T13 — İmsakiye

    @Test("AC-6 / RM-NFR-003 / RM-NFR-004: İmsakiye 29/30 satır, PrayerSchedule ile birebir, < 50 ms")
    func ac6_imsakiyeMatchesSchedule() {
        let schedule = Self.schedule()
        for period in [Self.bundled1448, RamadanCalendar.ummAlQuraPeriod(hijriYear: 1448)] {
            let clock = ContinuousClock()
            var rows: [ImsakiyeRow] = []
            let elapsed = clock.measure { rows = Imsakiye.rows(for: period, schedule: schedule) }
            #expect(elapsed < .milliseconds(50), "İmsakiye \(elapsed)")
            #expect(rows.count == period.dayCount)
            #expect([29, 30].contains(rows.count))
            let expected = schedule.days(from: period.start.noon(in: Self.tz), count: period.dayCount)
            #expect(rows.map(\.times) == expected)
            #expect(rows.map(\.day) == Array(1...period.dayCount))
            #expect(rows.first?.civilDate == period.start)
            #expect(rows.last?.civilDate == period.end)
            // Ana ekrandaki gün hesabıyla aynı.
            #expect(rows[11].times == schedule.day(period.date(ofDay: 12).noon(in: Self.tz)))
            #expect(rows.last?.specialDay == .arife)
            #expect(rows[25].specialDay == .kadirGecesi)
        }
    }

    // MARK: RM-T15 — RamadanCopy

    @Test("AC-9 / RM-FR-050: Onaysız Ramazan metni yerine nötr metin döner")
    func ac9_unreviewedCopyIsNeutral() {
        let shipped = RamadanCopy.shipped
        #expect(shipped.reviewedKeys.isEmpty)
        #expect(shipped.targetLabel(.sahur) == "İmsak")
        #expect(shipped.targetLabel(.iftar) == "İftar")
        #expect(shipped.dayLine(12) == nil)
        #expect(shipped.bayramGreeting == nil)
        #expect(shipped.specialDayLine(.kadirGecesi) == nil)
        #expect(shipped.specialDayLine(.arife) == nil)
        #expect(shipped.imsakNotification(place: "İstanbul · 05:12", clock: "05:12") == ("İmsak vakti", "İstanbul · 05:12"))
        #expect(shipped.sahurReminder(minutes: 45, clock: "05:12") == ("İmsak vaktine 45 dakika kaldı", "İmsak 05:12"))

        let reviewed = RamadanCopy(reviewedKeys: Set(RamadanCopy.Key.allCases))
        #expect(reviewed.targetLabel(.sahur) == "Sahur sonu")
        #expect(reviewed.dayLine(12) == "Ramazan'ın 12. günü")
        #expect(reviewed.bayramGreeting == "Ramazan bayramınız mübarek olsun")
        #expect(reviewed.imsakNotification(place: "x", clock: "05:12").body == "Sahur sona erdi · 05:12")
        #expect(reviewed.sahurReminder(minutes: 45, clock: "05:12").title == "Sahur için 45 dakika kaldı")

        // RM-FR-051: ünlem ve emoji yok.
        let all = [reviewed.targetLabel(.sahur), reviewed.dayLine(1)!, reviewed.bayramGreeting!,
                   reviewed.specialDayLine(.kadirGecesi)!, reviewed.specialDayLine(.arife)!]
        #expect(all.allSatisfy { !$0.contains("!") && !$0.unicodeScalars.contains { $0.properties.isEmojiPresentation } })
    }

    // MARK: RM-T14 — UserSettings

    @Test("RM-T14: Ramazan alanları olmayan eski kayıt varsayılanlarla çözülür; yeni alanlar gidip gelir")
    func settingsCodableMigration() throws {
        let legacy = #"{"method":"diyanet","verseEnabled":false,"onboardingCompleted":true,"contentSeed":7}"#
        let decoded = try JSONDecoder().decode(UserSettings.self, from: Data(legacy.utf8))
        #expect(decoded.ramadanModeEnabled)
        #expect(decoded.ramadanModeDisabledYear == nil)
        #expect(decoded.ramadanOffset.isEmpty)
        #expect(decoded.sahurReminderMinutes == 0)
        #expect(!decoded.sahurPromptShown)
        #expect(!decoded.verseEnabled)
        #expect(decoded.onboardingCompleted)

        var s = UserSettings()
        s.setRamadanMode(enabled: false, hijriYear: 1448)
        s.ramadanOffset = [1448: -1, 1449: 1]
        s.sahurReminderMinutes = 45
        s.sahurPromptShown = true
        let round = try JSONDecoder().decode(UserSettings.self, from: JSONEncoder().encode(s))
        #expect(round == s)
        #expect(!round.isRamadanModeEnabled(hijriYear: 1448))
        #expect(round.isRamadanModeEnabled(hijriYear: 1449))
        #expect(UserSettings.sahurReminderOptions == [0, 30, 45, 60, 90])
    }
}
