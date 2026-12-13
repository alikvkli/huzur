import Foundation
import VakitKit
import Testing

@Suite("Namaz ve kaza takibi (#32)")
struct TrackingTests {
    static let istanbul = TimeZone(identifier: "Europe/Istanbul")!
    static let berlin = TimeZone(identifier: "Europe/Berlin")!

    static func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0, tz: TimeZone = istanbul) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    static var schedule: PrayerSchedule {
        PrayerSchedule(calculator: PrayerTimeCalculator(
            coordinates: Coordinates(latitude: 41.0082, longitude: 28.9784),
            timeZone: istanbul
        ))
    }

    // MARK: NT-T10

    @Test("NT-T10: Prayer → ObligatoryPrayer eşlemesi ve ters eşleme")
    func mapping() {
        #expect(ObligatoryPrayer(.imsak) == .sabah)
        #expect(ObligatoryPrayer(.gunes) == nil)
        #expect(ObligatoryPrayer(.ogle) == .ogle)
        #expect(ObligatoryPrayer(.ikindi) == .ikindi)
        #expect(ObligatoryPrayer(.aksam) == .aksam)
        #expect(ObligatoryPrayer(.yatsi) == .yatsi)
        #expect(ObligatoryPrayer.allCases.count == 5)
        for p in ObligatoryPrayer.allCases { #expect(ObligatoryPrayer(p.timeKey) == p) }
    }

    // MARK: NT-T11

    @Test("NT-T11: DayKey metin, aritmetik ve sıralama")
    func dayKey() {
        let key = DayKey(year: 2026, month: 3, day: 1)
        #expect(key.description == "2026-03-01")
        #expect(DayKey(string: "2026-03-01") == key)
        #expect(DayKey(string: "2026-13-01") == nil)
        #expect(key.adding(days: -1) == DayKey(year: 2026, month: 2, day: 28))
        #expect(DayKey(year: 2026, month: 12, day: 31).adding(days: 1) == DayKey(year: 2027, month: 1, day: 1))
        #expect(DayKey(year: 2026, month: 1, day: 1).days(to: DayKey(year: 2026, month: 12, day: 31)) == 364)
        #expect(DayKey(year: 2026, month: 1, day: 31) < DayKey(year: 2026, month: 2, day: 1))
    }

    @Test("NT-T11: toggle aç/kapat; boş gün silinir")
    func toggle() {
        var log = PrayerLog()
        let day = DayKey(year: 2026, month: 12, day: 8)
        do { let r = log.toggle(.ogle, on: day); #expect(r) }
        #expect(log.isPerformed(.ogle, on: day))
        #expect(!log.isPerformed(.ikindi, on: day))
        do { let r = log.toggle(.ogle, on: day); #expect(!r) }
        #expect(log.days[day] == nil)
    }

    @Test("AC-3: saat dilimi İstanbul → Berlin değişince işaretler aynı günde kalır")
    func timeZoneChange() throws {
        var log = PrayerLog()
        // İstanbul'da 00:30 → Berlin'de bir önceki gün 22:30.
        let instant = Self.date(2026, 12, 7, 0, 30)
        let day = DayKey(date: instant, timeZone: Self.istanbul)
        log.toggle(.yatsi, on: day)
        let data = try JSONEncoder().encode(log)
        let decoded = try JSONDecoder().decode(PrayerLog.self, from: data)
        #expect(DayKey(date: instant, timeZone: Self.berlin) != day)
        #expect(decoded.isPerformed(.yatsi, on: DayKey(year: 2026, month: 12, day: 7)))
        #expect(String(decoding: data, as: UTF8.self).contains("2026-12-07"))
    }

    @Test("AC-2: vakti girmemiş namaz işaretlenemez, girmişse işaretlenebilir")
    func canMarkToday() {
        let schedule = Self.schedule
        let today = DayKey(year: 2026, month: 12, day: 8)
        let ogle = schedule.day(Self.date(2026, 12, 8))[.ogle]
        let before = ogle.addingTimeInterval(-60)
        let after = ogle.addingTimeInterval(60)
        #expect(!PrayerLog.canMark(.ogle, on: today, now: before, schedule: schedule))
        #expect(PrayerLog.canMark(.ogle, on: today, now: after, schedule: schedule))
        #expect(PrayerLog.canMark(.sabah, on: today, now: after, schedule: schedule))
        #expect(!PrayerLog.canMark(.yatsi, on: today, now: after, schedule: schedule))
    }

    @Test("NT-FR-012: gelecek gün olmaz, geçmişte son 30 gün (bugün dahil)")
    func canMarkRange() {
        let schedule = Self.schedule
        let now = Self.date(2026, 12, 8, 12)
        let today = DayKey(date: now, timeZone: Self.istanbul)
        #expect(!PrayerLog.canMark(.sabah, on: today.adding(days: 1), now: now, schedule: schedule))
        #expect(PrayerLog.canMark(.yatsi, on: today.adding(days: -1), now: now, schedule: schedule))
        #expect(PrayerLog.canMark(.yatsi, on: today.adding(days: -29), now: now, schedule: schedule))
        #expect(!PrayerLog.canMark(.yatsi, on: today.adding(days: -30), now: now, schedule: schedule))
    }

    @Test("AC-6: prune son 400 günü tutar")
    func prune() {
        let today = DayKey(year: 2026, month: 12, day: 8)
        var log = PrayerLog()
        log.toggle(.sabah, on: today)
        log.toggle(.sabah, on: today.adding(days: -399))
        log.toggle(.sabah, on: today.adding(days: -400))
        log.prune(keepingLast: 400, today: today)
        #expect(log.days.count == 2)
        #expect(!log.isPerformed(.sabah, on: today.adding(days: -400)))
    }

    @Test("NT-FR-014: işaretlenmemiş geçmiş vakitler kazaya eklenmez")
    func unmarkedNotQada() {
        let store = TrackingStore(defaults: UserDefaults(suiteName: "TrackingTests.\(UUID().uuidString)"))
        var state = store.load()
        state.setEnabled(true, today: DayKey(year: 2026, month: 11, day: 1))
        store.save(state)
        #expect(store.load(today: DayKey(year: 2026, month: 12, day: 8)).qada.total == 0)
    }

    // MARK: NT-T12

    @Test("NT-T12: set sınırları, performOne, undo, ay sayacı")
    func qada() {
        var ledger = QadaLedger()
        ledger.set(.sabah, to: 120_000)
        #expect(ledger.count(.sabah) == 99_999)
        ledger.set(.sabah, to: -5)
        #expect(ledger.count(.sabah) == 0)
        ledger.set(.sabah, to: 3)
        ledger.set(.ogle, to: 2)
        #expect(ledger.total == 5)

        let dec = Self.date(2026, 12, 8)
        let jan = Self.date(2027, 1, 2)
        do { let r = ledger.performOne(.sabah, now: dec, timeZone: Self.istanbul); #expect(r) }
        do { let r = ledger.performOne(.sabah, now: jan, timeZone: Self.istanbul); #expect(r) }
        #expect(ledger.count(.sabah) == 1)
        #expect(ledger.performed(inMonthOf: dec, timeZone: Self.istanbul) == 1)
        #expect(ledger.performedByMonth["2027-01"] == 1)

        ledger.undo(.sabah, now: jan, timeZone: Self.istanbul)
        #expect(ledger.count(.sabah) == 2)
        #expect(ledger.performedByMonth["2027-01"] == 0)
    }

    @Test("AC-4: kaza 0 iken performOne etkisiz, geri al 1 artırır")
    func qadaZero() {
        var ledger = QadaLedger()
        do { let r = ledger.performOne(.yatsi); #expect(!r) }
        #expect(ledger.count(.yatsi) == 0)
        #expect(ledger.performedByMonth.isEmpty)
        ledger.undo(.yatsi)
        #expect(ledger.count(.yatsi) == 1)
    }

    // MARK: NT-T13

    @Test("NT-T13: 7/30 gün sayımı")
    func stats() {
        let today = DayKey(year: 2026, month: 12, day: 8)
        var log = PrayerLog(trackingStartedOn: today.adding(days: -100))
        for offset in 0..<40 { log.toggle(.sabah, on: today.adding(days: -offset)) }
        log.toggle(.ogle, on: today.adding(days: -3))
        log.toggle(.ogle, on: today.adding(days: 1)) // gelecek sayılmaz

        let week = PrayerStats(log: log, lastDays: 7, today: today)
        #expect(week.perPrayer[.sabah] == .init(performed: 7, total: 7))
        #expect(week.perPrayer[.ogle] == .init(performed: 1, total: 7))
        let month = PrayerStats(log: log, lastDays: 30, today: today)
        #expect(month.perPrayer[.sabah] == .init(performed: 30, total: 30))
        #expect(month.total == 150)
        #expect(month.performed == 31)
    }

    @Test("AC-5: takip 10 gün önce açıldıysa 30 gün paydası 10")
    func statsDenominator() {
        let today = DayKey(year: 2026, month: 12, day: 8)
        var log = PrayerLog(trackingStartedOn: today.adding(days: -9))
        log.toggle(.aksam, on: today.adding(days: -20)) // başlangıçtan önce
        log.toggle(.aksam, on: today)
        let stats = PrayerStats(log: log, lastDays: 30, today: today)
        #expect(stats.perPrayer[.aksam] == .init(performed: 1, total: 10))
        #expect(stats.total == 50)
    }

    // MARK: NT-T14

    @Test("NT-FR-001: ilk kurulumda açık; kaydet/yükle; App Group anahtarı")
    func storeRoundTrip() throws {
        let defaults = try #require(UserDefaults(suiteName: "TrackingTests.\(UUID().uuidString)"))
        let store = TrackingStore(defaults: defaults)
        let today = DayKey(year: 2026, month: 12, day: 8)
        var state = store.load(today: today)
        #expect(state.enabled)
        #expect(state.log.trackingStartedOn == today)
        #expect(state.log.days.isEmpty)
        #expect(state.qada == QadaLedger())

        state.log.toggle(.ikindi, on: today)
        state.qada.set(.ikindi, to: 4)
        store.save(state)
        #expect(defaults.data(forKey: "tracking.state.v1") != nil)
        #expect(TrackingStore.key == "tracking.state.v1")

        state.setEnabled(false, today: today)
        store.save(state)
        let reloaded = store.load(today: today)
        #expect(!reloaded.enabled)
        #expect(reloaded.log.isPerformed(.ikindi, on: today))
        #expect(reloaded.log.trackingStartedOn == today)
        #expect(reloaded.qada.count(.ikindi) == 4)
    }

    @Test("Codable geri uyum: eksik anahtarlar varsayılan alır")
    func backwardCompatible() throws {
        let defaults = try #require(UserDefaults(suiteName: "TrackingTests.\(UUID().uuidString)"))
        defaults.set(Data(#"{"enabled":true,"log":{"days":{"2026-12-08":["sabah"]}}}"#.utf8), forKey: TrackingStore.key)
        let state = TrackingStore(defaults: defaults).load(today: DayKey(year: 2026, month: 12, day: 8))
        #expect(state.enabled)
        #expect(state.log.isPerformed(.sabah, on: DayKey(year: 2026, month: 12, day: 8)))
        #expect(state.log.trackingStartedOn == nil)
        #expect(state.qada == QadaLedger())

        let empty = try JSONDecoder().decode(TrackingState.self, from: Data("{}".utf8))
        #expect(empty == TrackingState())
    }

    @Test("AC-6: yüklemede 400 günden eski işaretler atılır")
    func loadPrunes() throws {
        let defaults = try #require(UserDefaults(suiteName: "TrackingTests.\(UUID().uuidString)"))
        let store = TrackingStore(defaults: defaults)
        let today = DayKey(year: 2026, month: 12, day: 8)
        var state = TrackingState()
        state.log.toggle(.sabah, on: today.adding(days: -400))
        state.log.toggle(.sabah, on: today.adding(days: -399))
        store.save(state)
        #expect(store.load(today: today).log.days.count == 1)
    }

    @Test("NT-FR-002: deleteAll işaretleri ve kazayı siler, tercihi korur")
    func deleteAll() throws {
        let defaults = try #require(UserDefaults(suiteName: "TrackingTests.\(UUID().uuidString)"))
        let store = TrackingStore(defaults: defaults)
        let today = DayKey(year: 2026, month: 12, day: 8)
        var state = TrackingState()
        state.setEnabled(true, today: today.adding(days: -20))
        state.log.toggle(.ogle, on: today)
        state.qada.set(.ogle, to: 10)
        state.qada.performOne(.ogle)
        store.save(state)

        let cleared = store.deleteAll(today: today)
        #expect(cleared.enabled)
        #expect(cleared.log.days.isEmpty)
        #expect(cleared.log.trackingStartedOn == today)
        #expect(cleared.qada == QadaLedger())
        #expect(store.load(today: today) == cleared)
    }
}
