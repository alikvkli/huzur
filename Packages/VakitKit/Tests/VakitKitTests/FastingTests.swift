import Foundation
import Testing
import VakitKit

@Suite("Kaza orucu takibi ve Ramazan oruç günleri (#224)")
struct FastingTests {
    static let istanbul = TimeZone(identifier: "Europe/Istanbul")!
    static let berlin = TimeZone(identifier: "Europe/Berlin")!
    static let utc = TimeZone(identifier: "UTC")!

    static func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0, tz: TimeZone = istanbul) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min, second: 0))!
    }

    static let ramadan1448 = RamadanPeriod(
        hijriYear: 1448,
        start: CivilDate(year: 2027, month: 2, day: 8),
        end: CivilDate(year: 2027, month: 3, day: 9),
        source: .bundled
    )
    static let ramadan1449 = RamadanPeriod(
        hijriYear: 1449,
        start: CivilDate(year: 2028, month: 1, day: 28),
        end: CivilDate(year: 2028, month: 2, day: 26),
        source: .bundled
    )
    static let ramadan1450 = RamadanPeriod(
        hijriYear: 1450,
        start: CivilDate(year: 2029, month: 1, day: 16),
        end: CivilDate(year: 2029, month: 2, day: 14),
        source: .bundled
    )

    // MARK: - KO-T10: FastingLedger

    @Test("AC-2 / KO-FR-010…012: borç 0 iken etkisiz; performOne borcu azaltır ve yıl sayacını artırır; undo geri alır")
    func ac2_ledgerPerformUndoAndClamping() {
        var ledger = FastingLedger()
        let _: any Sendable = ledger
        #expect(FastingLedger.maxCount == 9_999)
        #expect(ledger.remaining == 0)
        #expect(ledger.performedByYear.isEmpty)

        let now = Self.date(2026, 12, 26, 15, 0)
        do { let r = ledger.performOne(now: now, timeZone: Self.istanbul); #expect(!r) }
        #expect(ledger.remaining == 0)
        #expect(ledger.performed(inYearOf: now, timeZone: Self.istanbul) == 0)

        ledger.set(to: 5)
        #expect(ledger.remaining == 5)
        #expect(ledger.performedByYear.isEmpty)

        do { let r = ledger.performOne(now: now, timeZone: Self.istanbul); #expect(r) }
        #expect(ledger.remaining == 4)
        #expect(ledger.performed(inYearOf: now, timeZone: Self.istanbul) == 1)

        // KO-FR-012: elle düzeltme yıl sayacını değiştirmez; 0…9999 aralığına sıkıştırır.
        ledger.set(to: 25_000)
        #expect(ledger.remaining == 9_999)
        #expect(ledger.performed(inYearOf: now, timeZone: Self.istanbul) == 1)

        ledger.set(to: -10)
        #expect(ledger.remaining == 0)
        #expect(ledger.performed(inYearOf: now, timeZone: Self.istanbul) == 1)

        ledger.set(to: 4)
        ledger.undo(now: now, timeZone: Self.istanbul)
        #expect(ledger.remaining == 5)
        #expect(ledger.performed(inYearOf: now, timeZone: Self.istanbul) == 0)
    }

    @Test("KO-T10: yıl sınırında undo borcu geri yükler, yeni yıl sayacı 0'ın altına inmez ve saat dilimine uyar")
    func undoAtYearBoundary() {
        var ledger = FastingLedger(remaining: 5)
        let newYearsEve = Self.date(2026, 12, 31, 23, 59, tz: Self.istanbul)
        let newYearsDay = Self.date(2027, 1, 1, 0, 1, tz: Self.istanbul)

        do { let r = ledger.performOne(now: newYearsEve, timeZone: Self.istanbul); #expect(r) }
        #expect(ledger.remaining == 4)
        #expect(ledger.performed(inYearOf: newYearsEve, timeZone: Self.istanbul) == 1)
        #expect(ledger.performed(inYearOf: newYearsDay, timeZone: Self.istanbul) == 0)

        // Gece yarısından hemen sonra geri alınırsa borç 5'e döner, 2027 sayacı negatife düşmez.
        ledger.undo(now: newYearsDay, timeZone: Self.istanbul)
        #expect(ledger.remaining == 5)
        #expect(ledger.performed(inYearOf: newYearsDay, timeZone: Self.istanbul) == 0)
        #expect(ledger.performedByYear["2027", default: 0] >= 0)
        #expect(ledger.performed(inYearOf: newYearsEve, timeZone: Self.istanbul) == 1)

        // UTC'de hâlâ 2026 iken İstanbul'da 2027 olan anda saat dilimi baz alınır.
        let utc2026Istanbul2027 = Self.date(2026, 12, 31, 22, 30, tz: Self.utc)
        do { let r = ledger.performOne(now: utc2026Istanbul2027, timeZone: Self.istanbul); #expect(r) }
        #expect(ledger.performedByYear["2027"] == 1)
        ledger.undo(now: utc2026Istanbul2027, timeZone: Self.istanbul)
        #expect(ledger.performedByYear["2027"] == 0)
        #expect(ledger.remaining == 5)
    }

    // MARK: - KO-T11: FastingLog, DayKey <-> CivilDate, latestPeriod

    @Test("AC-3 / KO-FR-021: Akşam'dan önce bugün Tuttum seçilemez, Tutmadım seçilir; yarın işaretlenemez; geçmiş gün seçilir")
    func ac3_canMarkRules() {
        let today = DayKey(year: 2027, month: 2, day: 10)
        let yesterday = today.adding(days: -1)
        let tomorrow = today.adding(days: 1)
        let maghrib = Self.date(2027, 2, 10, 18, 38)
        let beforeMaghrib = maghrib.addingTimeInterval(-60)
        let afterMaghrib = maghrib.addingTimeInterval(60)

        #expect(!FastingLog.canMark(.fasted, on: tomorrow, now: afterMaghrib, maghrib: maghrib, timeZone: Self.istanbul))
        #expect(!FastingLog.canMark(.missed, on: tomorrow, now: afterMaghrib, maghrib: maghrib, timeZone: Self.istanbul))

        #expect(FastingLog.canMark(.fasted, on: yesterday, now: beforeMaghrib, maghrib: nil, timeZone: Self.istanbul))
        #expect(FastingLog.canMark(.missed, on: yesterday, now: beforeMaghrib, maghrib: nil, timeZone: Self.istanbul))

        #expect(!FastingLog.canMark(.fasted, on: today, now: beforeMaghrib, maghrib: maghrib, timeZone: Self.istanbul))
        #expect(FastingLog.canMark(.missed, on: today, now: beforeMaghrib, maghrib: maghrib, timeZone: Self.istanbul))

        #expect(FastingLog.canMark(.fasted, on: today, now: maghrib, maghrib: maghrib, timeZone: Self.istanbul))
        #expect(FastingLog.canMark(.fasted, on: today, now: afterMaghrib, maghrib: maghrib, timeZone: Self.istanbul))

        #expect(!FastingLog.canMark(.fasted, on: today, now: afterMaghrib, maghrib: nil, timeZone: Self.istanbul))
        #expect(FastingLog.canMark(.missed, on: today, now: afterMaghrib, maghrib: nil, timeZone: Self.istanbul))
    }

    @Test("AC-6 / KO-FR-026: DayKey<->CivilDate dönüşümü, saat dilimi değişimi ve Ramazan kaymasında işaretin korunması")
    func ac6_timeZoneIndependenceAndPeriodShift() throws {
        let civil = CivilDate(year: 2027, month: 2, day: 8)
        let key = DayKey(civil)
        #expect(key == DayKey(year: 2027, month: 2, day: 8))
        #expect(CivilDate(key) == civil)

        // İstanbul'da 00:30 (2027-02-08) → Berlin'de bir önceki gün 22:30 (2027-02-07).
        let instant = Self.date(2027, 2, 8, 0, 30, tz: Self.istanbul)
        let markedDay = DayKey(date: instant, timeZone: Self.istanbul)
        #expect(DayKey(date: instant, timeZone: Self.berlin) != markedDay)

        var state = FastingState()
        state.mark(.fasted, on: markedDay)
        state.mark(.fasted, on: DayKey(year: 2027, month: 2, day: 9))

        let encoded = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(FastingState.self, from: encoded)
        #expect(decoded.log.marks[DayKey(year: 2027, month: 2, day: 8)] == .fasted)
        #expect(decoded.log.marks[DayKey(year: 2027, month: 2, day: 9)] == .fasted)

        // Ramazan başlangıcı panelden 1 gün ileri kayarsa 2027-02-08 işareti silinmez, yeni aralıkta sayılmaz.
        let shifted = RamadanPeriod(
            hijriYear: 1448,
            start: CivilDate(year: 2027, month: 2, day: 9),
            end: CivilDate(year: 2027, month: 3, day: 10),
            source: .remote
        )
        #expect(decoded.log.marks[markedDay] == .fasted)
        let fastedInOriginal = decoded.log.marks.count { Self.ramadan1448.contains(CivilDate($0.key)) && $0.value == .fasted }
        let fastedInShifted = decoded.log.marks.count { shifted.contains(CivilDate($0.key)) && $0.value == .fasted }
        #expect(fastedInOriginal == 2)
        #expect(fastedInShifted == 1)
    }

    @Test("KO-T11 / KO-FR-020: latestPeriod Ramazan içindeyse o dönemi, değilse son biten dönemi döner")
    func latestPeriodOnOrBefore() {
        let cal = RamadanCalendar(bundled: [Self.ramadan1448, Self.ramadan1449], method: .diyanet)
        #expect(cal.latestPeriod(onOrBefore: CivilDate(year: 2027, month: 2, day: 8)) == Self.ramadan1448)
        #expect(cal.latestPeriod(onOrBefore: CivilDate(year: 2027, month: 2, day: 20)) == Self.ramadan1448)
        #expect(cal.latestPeriod(onOrBefore: CivilDate(year: 2027, month: 3, day: 9)) == Self.ramadan1448)
        #expect(cal.latestPeriod(onOrBefore: CivilDate(year: 2027, month: 3, day: 10)) == Self.ramadan1448)
        #expect(cal.latestPeriod(onOrBefore: CivilDate(year: 2028, month: 1, day: 27)) == Self.ramadan1448)
        #expect(cal.latestPeriod(onOrBefore: CivilDate(year: 2028, month: 1, day: 28)) == Self.ramadan1449)
        #expect(cal.latestPeriod(onOrBefore: CivilDate(year: 2027, month: 2, day: 7)).hijriYear == 1447)
    }

    // MARK: - KO-T12: FastingState borç bağı kuralları

    @Test("AC-4 / KO-FR-022, 023: Tutmadım kendiliğinden borç eklemez; Borca ekle en fazla bir kez 1 artırır")
    func ac4_missedAndAddToDebtRules() {
        var state = FastingState(ledger: FastingLedger(remaining: 2))
        let _: any Sendable = state
        let day = DayKey(year: 2027, month: 2, day: 12)
        let fastedDay = DayKey(year: 2027, month: 2, day: 13)
        let emptyDay = DayKey(year: 2027, month: 2, day: 14)

        // İşaretsiz ya da .fasted gün borca eklenemez.
        do { let r = state.addToDebt(emptyDay); #expect(!r) }
        state.mark(.fasted, on: fastedDay)
        do { let r = state.addToDebt(fastedDay); #expect(!r) }
        #expect(state.ledger.remaining == 2)

        // "Tutmadım" → "Şimdi değil": borç değişmez.
        state.mark(.missed, on: day)
        #expect(state.log.marks[day] == .missed)
        #expect(!state.log.linkedDays.contains(day))
        #expect(state.ledger.remaining == 2)

        // "Borca ekle": borç 1 artar, gün bağlanır; ikinci kez eklenemez.
        do { let r = state.addToDebt(day); #expect(r) }
        #expect(state.ledger.remaining == 3)
        #expect(state.log.linkedDays.contains(day))
        do { let r = state.addToDebt(day); #expect(!r) }
        #expect(state.ledger.remaining == 3)

        // Zaten bağlı günde tekrar .missed etkisizdir.
        state.mark(.missed, on: day)
        #expect(state.ledger.remaining == 3)
        #expect(state.log.linkedDays.contains(day))

        // Borç maxCount iken addToDebt false döner ve bağlamaz.
        state.ledger.set(to: FastingLedger.maxCount)
        let anotherMissed = DayKey(year: 2027, month: 2, day: 15)
        state.mark(.missed, on: anotherMissed)
        do { let r = state.addToDebt(anotherMissed); #expect(!r) }
        #expect(state.ledger.remaining == FastingLedger.maxCount)
        #expect(!state.log.linkedDays.contains(anotherMissed))
    }

    @Test("AC-5 / KO-FR-024: borca bağlı gün Tuttum yapılınca veya silinince borç 1 azalır (≥0), yıl sayacı değişmez")
    func ac5_unlinkingReducesDebtWithoutTouchingYearCounter() {
        let now = Self.date(2027, 1, 15)
        var state = FastingState(ledger: FastingLedger(remaining: 4))
        state.ledger.performOne(now: now, timeZone: Self.istanbul) // borç 3, 2027 sayacı 1

        let d1 = DayKey(year: 2027, month: 2, day: 10)
        let d2 = DayKey(year: 2027, month: 2, day: 11)
        let d3 = DayKey(year: 2027, month: 2, day: 12)

        state.mark(.missed, on: d1)
        state.addToDebt(d1) // borç 4
        state.mark(.missed, on: d2)
        state.addToDebt(d2) // borç 5
        state.mark(.missed, on: d3) // bağlı değil

        // Bağlı gün .fasted olunca borç 1 azalır, bağ kalkar, yıl sayacı 1 kalır.
        state.mark(.fasted, on: d1)
        #expect(state.ledger.remaining == 4)
        #expect(!state.log.linkedDays.contains(d1))
        #expect(state.log.marks[d1] == .fasted)
        #expect(state.ledger.performed(inYearOf: now, timeZone: Self.istanbul) == 1)

        // Bağsız .missed gün silinince borç değişmez.
        state.clearMark(on: d3)
        #expect(state.log.marks[d3] == nil)
        #expect(state.ledger.remaining == 4)

        // Borç elle 0'a çekilmişse bağlı gün .fasted veya clearMark olunca 0'ın altına inmez.
        state.ledger.set(to: 0)
        state.clearMark(on: d2)
        #expect(state.ledger.remaining == 0)
        #expect(!state.log.linkedDays.contains(d2))
        #expect(state.log.marks[d2] == nil)
        #expect(state.ledger.performed(inYearOf: now, timeZone: Self.istanbul) == 1)
    }

    // MARK: - KO-T13: FastingStore, Codable, budama, silme

    @Test("KO-T13 / KO-NFR-005: varsayılan durum, bozuk JSON ve tek bozuk FastMark kaydı")
    func storeDefaultsAndCorruptedRecords() throws {
        let defaults = try #require(UserDefaults(suiteName: "FastingTests.\(UUID().uuidString)"))
        let store = FastingStore(defaults: defaults)
        let _: any Sendable = store
        #expect(FastingStore.key == "fasting.state.v1")

        // Kayıt yokken varsayılan: enabled = true, reminderEnabled = false.
        let initial = store.load()
        #expect(initial.enabled)
        #expect(!initial.reminderEnabled)
        #expect(initial.ledger == FastingLedger())
        #expect(initial.log == FastingLog())

        // Tümden bozuk veri uygulamayı çökertmez, varsayılan döner.
        defaults.set(Data("bozuk-veri".utf8), forKey: FastingStore.key)
        let fallback = store.load()
        #expect(fallback.enabled)
        #expect(fallback.ledger.remaining == 0)

        // Eksik alanlar varsayılan alır; sınır dışı borç sıkıştırılır.
        let emptyDecoded = try JSONDecoder().decode(FastingState.self, from: Data("{}".utf8))
        #expect(emptyDecoded == FastingState())
        let negativeDebt = try JSONDecoder().decode(FastingState.self, from: Data(#"{"ledger":{"remaining":-42}}"#.utf8))
        #expect(negativeDebt.ledger.remaining == 0)
        let hugeDebt = try JSONDecoder().decode(FastingState.self, from: Data(#"{"ledger":{"remaining":123456}}"#.utf8))
        #expect(hugeDebt.ledger.remaining == FastingLedger.maxCount)

        // Tek bir bozuk FastMark değeri yalnızca o işareti atar, bütün kaydı kaybettirmez.
        let partialJSON = Data("""
        {
          "enabled": false,
          "reminderEnabled": true,
          "ledger": { "remaining": 7, "performedByYear": { "2026": 3 } },
          "log": {
            "marks": {
              "2027-02-08": "fasted",
              "2027-02-09": "taninmayan_deger",
              "2027-02-10": "missed"
            },
            "linkedDays": ["2027-02-10"]
          }
        }
        """.utf8)
        defaults.set(partialJSON, forKey: FastingStore.key)
        let recovered = store.load()
        #expect(!recovered.enabled)
        #expect(recovered.reminderEnabled)
        #expect(recovered.ledger.remaining == 7)
        #expect(recovered.ledger.performedByYear["2026"] == 3)
        #expect(recovered.log.marks[DayKey(year: 2027, month: 2, day: 8)] == .fasted)
        #expect(recovered.log.marks[DayKey(year: 2027, month: 2, day: 9)] == nil)
        #expect(recovered.log.marks[DayKey(year: 2027, month: 2, day: 10)] == .missed)
        #expect(recovered.log.linkedDays == [DayKey(year: 2027, month: 2, day: 10)])
    }

    @Test("AC-10 / KO-NFR-003, KO-FR-002: üçüncü Ramazan'da budama eski işaretleri siler ama borcu korur; silme eylemleri birbirine dokunmaz")
    func ac10_pruneAndIsolatedDeleteAll() throws {
        let cal = RamadanCalendar(
            bundled: [Self.ramadan1448, Self.ramadan1449, Self.ramadan1450],
            method: .diyanet
        )
        var state = FastingState(enabled: false, reminderEnabled: true, ledger: FastingLedger(remaining: 4))
        let oldDay = DayKey(year: 2027, month: 2, day: 10) // 1448
        let beforeCutoff = DayKey(Self.ramadan1449.start).adding(days: -6) // 2028-01-22 (< eşik)
        let atCutoff = DayKey(Self.ramadan1449.start).adding(days: -5) // 2028-01-23 (== eşik)
        let prevDay = DayKey(year: 2028, month: 2, day: 1) // 1449
        let currentDay = DayKey(year: 2029, month: 1, day: 20) // 1450

        state.mark(.missed, on: oldDay)
        state.addToDebt(oldDay) // borç 5
        state.mark(.fasted, on: beforeCutoff)
        state.mark(.fasted, on: atCutoff)
        state.mark(.fasted, on: prevDay)
        state.mark(.missed, on: currentDay)

        state.prune(today: currentDay, calendar: cal)
        #expect(state.log.marks[oldDay] == nil)
        #expect(!state.log.linkedDays.contains(oldDay))
        #expect(state.log.marks[beforeCutoff] == nil)
        #expect(state.log.marks[atCutoff] == .fasted)
        #expect(state.log.marks[prevDay] == .fasted)
        #expect(state.log.marks[currentDay] == .missed)
        #expect(state.ledger.remaining == 5) // borç değişmez

        // Aynı UserDefaults üzerinde FastingStore.deleteAll ve TrackingStore.deleteAll birbirine dokunmaz.
        let defaults = try #require(UserDefaults(suiteName: "FastingTests.\(UUID().uuidString)"))
        let fastingStore = FastingStore(defaults: defaults)
        let trackingStore = TrackingStore(defaults: defaults)

        state.ledger.performOne(now: Self.date(2029, 1, 20), timeZone: Self.istanbul)
        fastingStore.save(state)

        var tracking = trackingStore.load(today: currentDay)
        tracking.log.toggle(.sabah, on: currentDay)
        tracking.qada.set(.sabah, to: 11)
        trackingStore.save(tracking)

        let clearedFasting = fastingStore.deleteAll()
        #expect(!clearedFasting.enabled)
        #expect(clearedFasting.reminderEnabled)
        #expect(clearedFasting.ledger == FastingLedger())
        #expect(clearedFasting.log == FastingLog())
        #expect(fastingStore.load() == clearedFasting)
        #expect(trackingStore.load(today: currentDay).qada.count(.sabah) == 11)
        #expect(trackingStore.load(today: currentDay).log.isPerformed(.sabah, on: currentDay))

        // Oruç verisini tekrar yaz, namaz verisini sil → oruç verisi korunur.
        fastingStore.save(state)
        trackingStore.deleteAll(today: currentDay)
        #expect(fastingStore.load() == state)
    }

    // MARK: - KO-T14: FastingReminder & NotificationPlanner

    @Test("AC-7 / KO-FR-030…032: 2027-02-08 başlangıcı için 2027-01-09 10.00 Europe/Istanbul; borç 0 / kapalı / geçmiş an → nil; metinde borç sayısı ve kaza yok")
    func ac7_fastingReminderCreation() throws {
        let cal = RamadanCalendar(bundled: [Self.ramadan1448, Self.ramadan1449], method: .diyanet)
        let beforeReminder = Self.date(2026, 12, 26, 12, 0, tz: Self.istanbul)
        let exactFire = Self.date(2027, 1, 9, 10, 0, tz: Self.istanbul)
        let afterFireBeforeRamadan = Self.date(2027, 1, 20, 12, 0, tz: Self.istanbul)

        let state = FastingState(enabled: true, reminderEnabled: true, ledger: FastingLedger(remaining: 47))
        let reminder = try #require(FastingReminder.make(
            state: state,
            now: beforeReminder,
            calendar: cal,
            timeZone: Self.istanbul
        ))
        let _: any Sendable = reminder
        #expect(PlannedNotification.Kind.fasting.priority == 4)
        #expect(reminder.id == "fasting-2027-02-08")
        #expect(reminder.kind == .fasting)
        #expect(reminder.fireDate == exactFire)
        #expect(reminder.title == "Ramazan'a 30 gün kaldı")
        #expect(reminder.body == "Oruç takibine göz atmak ister misiniz?")
        #expect(!reminder.title.contains("47") && !reminder.body.contains("47"))
        #expect(!reminder.title.localizedCaseInsensitiveContains("kaza"))
        #expect(!reminder.body.localizedCaseInsensitiveContains("kaza"))

        // Borç 0 → nil
        var zeroDebt = state
        zeroDebt.ledger.set(to: 0)
        #expect(FastingReminder.make(state: zeroDebt, now: beforeReminder, calendar: cal, timeZone: Self.istanbul) == nil)

        // reminderEnabled kapalı → nil
        var reminderOff = state
        reminderOff.reminderEnabled = false
        #expect(FastingReminder.make(state: reminderOff, now: beforeReminder, calendar: cal, timeZone: Self.istanbul) == nil)

        // Oruç takibi kapalı → nil
        var trackingOff = state
        trackingOff.enabled = false
        #expect(FastingReminder.make(state: trackingOff, now: beforeReminder, calendar: cal, timeZone: Self.istanbul) == nil)

        // Hatırlatma anı eşit ya da geçmişse o yıl kurulmaz → nil
        #expect(FastingReminder.make(state: state, now: exactFire, calendar: cal, timeZone: Self.istanbul) == nil)
        #expect(FastingReminder.make(state: state, now: afterFireBeforeRamadan, calendar: cal, timeZone: Self.istanbul) == nil)
    }

    @Test("AC-8 / KO-FR-033: dolu bütçede ≤64 ve korunan türler değişmez; ayet/hadis yokken hatırlatma düşer; konum yokken kurulabilir")
    func ac8_plannerBudgetAndProtection() throws {
        let now = Self.date(2026, 12, 10, 8, 0, tz: Self.istanbul)
        let cal = RamadanCalendar(bundled: [Self.ramadan1448], method: .diyanet)
        let state = FastingState(enabled: true, reminderEnabled: true, ledger: FastingLedger(remaining: 5))
        let fastingReminder = try #require(FastingReminder.make(
            state: state,
            now: now,
            calendar: cal,
            timeZone: Self.istanbul
        ))

        let religiousDays = ReligiousDaysCalendar(
            days: try DaysBundle.decode(RemoteFixture.data(.days)),
            ramadan: nil,
            now: now
        )
        let content = try DailyContentSelector(
            repository: RemoteFixture.content(),
            seed: 42,
            timeZone: Self.istanbul
        )

        var settings = UserSettings()
        settings.location = SavedLocation(
            name: "İstanbul",
            coordinates: Coordinates(latitude: 41.0082, longitude: 28.9784),
            timeZoneIdentifier: "Europe/Istanbul"
        )
        settings.verseEnabled = true
        settings.hadithEnabled = true
        settings.kerahatNotificationsEnabled = true
        settings.religiousDaysNotificationsEnabled = true
        settings.prayerPreferences = Dictionary(
            uniqueKeysWithValues: Prayer.allCases.map {
                ($0, PrayerPreference(enabled: true, reminderMinutes: 15, sound: .adhan))
            }
        )

        let planner = NotificationPlanner(budget: 64, horizonDays: 14)
        let basePlan = planner.plan(
            now: now,
            settings: settings,
            content: content,
            ramadanPeriods: [Self.ramadan1448],
            kerahat: KerahatCalculator(),
            religiousDays: religiousDays
        )
        #expect(basePlan.count == 64)

        let pastReminder = PersonalReminder(
            id: "fasting-past",
            kind: .fasting,
            fireDate: now,
            title: "Geçmiş",
            body: "Kurulmamalı"
        )
        let planWithPersonal = planner.plan(
            now: now,
            settings: settings,
            content: content,
            ramadanPeriods: [Self.ramadan1448],
            kerahat: KerahatCalculator(),
            religiousDays: religiousDays,
            personalReminders: [pastReminder, fastingReminder]
        )

        #expect(planWithPersonal.count == 64)
        #expect(!planWithPersonal.contains { $0.id == "fasting-past" })
        let plannedFasting = try #require(planWithPersonal.first { $0.kind == .fasting })
        #expect(plannedFasting.id == "fasting-2027-02-08")
        #expect(plannedFasting.sound == .system)
        #expect(!plannedFasting.isTimeSensitive)
        #expect(plannedFasting.prayer == nil)

        // Korunan türlerin tamamı kişisel hatırlatmasız planla bire bir aynıdır (fallback dahil).
        let protectedKinds: Set<PlannedNotification.Kind> = [
            .prayer, .sahur, .reminder, .kerahat, .religiousDay, .fallback,
        ]
        #expect(planWithPersonal.filter { protectedKinds.contains($0.kind) } == basePlan.filter { protectedKinds.contains($0.kind) })
        // En geç tarihli 1 ayet/hadis çıkarılmıştır.
        let baseContent = basePlan.filter { $0.kind == .ayet || $0.kind == .hadis }
        let newContent = planWithPersonal.filter { $0.kind == .ayet || $0.kind == .hadis }
        #expect(newContent == Array(baseContent.dropLast()))
        // Sonuç tarih sıralıdır.
        for i in 0..<(planWithPersonal.count - 1) {
            #expect(planWithPersonal[i].fireDate <= planWithPersonal[i + 1].fireDate)
        }

        // Ayet/hadis hiç yokken dolu bütçede kişisel hatırlatma düşer; öncelik sırasındaki liste sonundan düşürülür.
        var noContentSettings = settings
        noContentSettings.verseEnabled = false
        noContentSettings.hadithEnabled = false
        let fullProtectedBase = planner.plan(
            now: now,
            settings: noContentSettings,
            content: nil,
            ramadanPeriods: [Self.ramadan1448],
            kerahat: KerahatCalculator(),
            religiousDays: religiousDays
        )
        #expect(fullProtectedBase.count == 64)
        let droppedPlan = planner.plan(
            now: now,
            settings: noContentSettings,
            content: nil,
            ramadanPeriods: [Self.ramadan1448],
            kerahat: KerahatCalculator(),
            religiousDays: religiousDays,
            personalReminders: [fastingReminder]
        )
        #expect(droppedPlan == fullProtectedBase)
        #expect(!droppedPlan.contains { $0.kind == .fasting })

        // Yalnızca 1 yer varken iki kişisel hatırlatmadan ikincisi listenin sonundan düşer.
        let secondReminder = PersonalReminder(
            id: "fasting-second",
            kind: .fasting,
            fireDate: fastingReminder.fireDate.addingTimeInterval(3_600),
            title: "İkinci",
            body: "Düşmeli"
        )
        let tightPlanner = NotificationPlanner(budget: 1, horizonDays: 1)
        let tightPlan = tightPlanner.plan(
            now: now,
            settings: UserSettings(),
            content: nil,
            personalReminders: [fastingReminder, secondReminder]
        )
        #expect(tightPlan.map(\.id) == [fastingReminder.id])

        // Konum yokken kişisel hatırlatma kurulabilir ve fallback üretilmez.
        let namelessPlan = planner.plan(
            now: now,
            settings: UserSettings(),
            content: nil,
            personalReminders: [fastingReminder]
        )
        #expect(namelessPlan.count == 1)
        #expect(namelessPlan.first?.id == "fasting-2027-02-08")
        #expect(!namelessPlan.contains { $0.kind == .fallback })
    }
}
