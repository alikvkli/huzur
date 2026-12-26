import Foundation
import Testing
import VakitKit

struct HatimTests {
    private let start = DayKey(year: 2027, month: 2, day: 8)
    private let zone = TimeZone(identifier: "Europe/Istanbul")!
    private var ramadan: Hatim { Hatim(startedOn: start.adding(days: 9), term: .ramadan(hijriYear: 1448)) }

    private func calendar(_ length: Int = 30, shift: Int = 0) -> RamadanCalendar {
        let first = CivilDate(start).adding(days: shift)
        return RamadanCalendar(bundled: [
            RamadanPeriod(hijriYear: 1448, start: first, end: first.adding(days: length - 1), source: .remote)
        ])
    }

    @Test("AC-7, AC-13")
    func marks() {
        var h = Hatim(name: "  ", startedOn: start, term: .open, completed: [0, 2, 5, 31])
        #expect(h.name == nil)
        h.name = "  " + String(repeating: "ş", count: 45)
        #expect(h.name == String(repeating: "ş", count: 40))
        h.toggle(0)
        h.markRead(31)
        #expect(h.markThrough(31).isEmpty)
        let added = h.markThrough(7)
        #expect(h.completed == Set(1...7))
        h.unmark(added)
        #expect(h.completed == [2, 5])
        h.markThrough(6)
        h.markRead(30)
        #expect(HatimPlan.status(for: h, today: start, calendar: calendar()) == .open(next: 7))
        h.setEnd(start, today: start)
        let tomorrow = start.adding(days: 1)
        #expect(HatimPlan.status(for: h, today: tomorrow, calendar: calendar()) == .expired(remaining: 23))
        #expect(HatimPlan.primaryJuz(for: h, today: tomorrow, calendar: calendar()) == 7)
    }

    @Test("AC-3, AC-4, AC-9, AC-13")
    func mukabele() {
        var h = ramadan
        h.markThrough(10)
        let today = start.adding(days: 11)
        for shift in -1...1 {
            #expect(HatimPlan.primaryJuz(for: h, today: today, calendar: calendar(shift: shift)) == 12 - shift)
        }
        #expect(h.completed == Set(1...10))
        h.markRead(12)
        #expect(HatimPlan.primaryJuz(for: h, today: today, calendar: calendar()) == nil)
        guard case let .active(day) = HatimPlan.status(for: h, today: today, calendar: calendar()) else {
            Issue.record("AC-4")
            return
        }
        #expect(day.todayJuz == [12] && day.todayRemaining == 0 && day.carriedOver == 1)
        for offset in [27, 28] {
            guard case let .active(last) = HatimPlan.status(for: h, today: start.adding(days: offset), calendar: calendar(29)) else {
                Issue.record("AC-3")
                return
            }
            #expect(last.todayJuz == (offset == 27 ? [28] : [29, 30]))
        }
        for offset in [-1, 30] {
            #expect(HatimPlan.primaryJuz(for: h, today: start.adding(days: offset), calendar: calendar()) == nil)
        }
    }

    @Test("AC-5, AC-6")
    func targets() {
        func sequence(_ days: Int) -> [Int] { (1...days).map { HatimPlan.expected(day: $0, of: days) } }
        #expect(sequence(7) == [4, 8, 12, 17, 21, 25, 30])
        #expect(sequence(29) == Array(1...28) + [30])
        #expect(sequence(30) == Array(1...30))
        #expect(sequence(60) == (1...60).map { $0 / 2 })
        #expect(HatimPlan.expected(day: -1, of: 7) == 0)
        #expect(HatimPlan.expected(day: 8, of: 7) == 30)
        let first = DayKey(year: 2026, month: 12, day: 31)
        var h = Hatim(startedOn: first, term: .until(Hatim.weeklyEnd(from: first)), completed: [20, 25, 30])
        guard case let .active(day) = HatimPlan.status(for: h, today: DayKey(year: 2027, month: 1, day: 1), calendar: calendar()) else {
            Issue.record("AC-5")
            return
        }
        #expect(day.dayNumber == 2 && day.totalDays == 7 && day.todayJuz.isEmpty)
        #expect(day.todayRemaining == 5 && day.carriedOver == 1)
        h = Hatim(startedOn: first, term: .until(first.adding(days: 59)))
        guard case let .active(long) = HatimPlan.status(for: h, today: first, calendar: calendar()) else {
            Issue.record("AC-6")
            return
        }
        #expect(long.todayRemaining == 0)
    }

    @Test("AC-1, AC-2, AC-8")
    func stateTransitions() {
        var state = HatimState()
        let first = DayKey(year: 2027, month: 1, day: 9)
        #expect(state.ramadanStartAvailableOn(today: first, calendar: calendar()) == first)
        #expect(!state.canStartRamadan(today: first.adding(days: -1), calendar: calendar()))
        #expect(state.canStartRamadan(today: first, calendar: calendar()))
        #expect(state.canStartRamadan(today: start, calendar: calendar()))
        #expect(state.start(ramadan) == true)
        #expect(!state.canStartRamadan(today: start, calendar: calendar()))
        #expect(state.start(ramadan) == false)
        let h = Hatim(startedOn: start, term: .open)
        #expect(state.start(h) == true)
        #expect(state.start(Hatim(startedOn: start, term: .until(start))) == false)
        state.update(id: h.id) { $0 = Hatim(id: h.id, startedOn: h.startedOn, term: .ramadan(hijriYear: 1448)) }
        #expect(state.active.last == h)
        state.update(id: h.id) { $0.markThrough(30) }
        #expect(state.active.last?.isComplete == true && state.finished.isEmpty)
        state.update(id: h.id) { $0.toggle(30) }
        #expect(state.finish(id: h.id, on: start) == false)
        state.update(id: h.id) { $0.markRead(30) }
        #expect(state.finish(id: h.id, on: start) == true)
        #expect(state.finished.first?.id == h.id)
        state.deleteFinished(id: h.id)
        state.deleteActive(id: state.active[0].id)
        #expect(state.active.isEmpty && state.finished.isEmpty)
        for days in [-1, 0, 365, 366] {
            #expect(HatimState.isValidEnd(start.adding(days: days), today: start) == (0...365).contains(days))
        }
    }

    @Test("HT-NFR-003, HT-NFR-005, HT-FR-041")
    func persistence() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = HatimStore(defaults: defaults)
        var state = HatimState(enabled: false, reminderEnabled: true)
        for i in 0...100 {
            let h = Hatim(name: String(i), startedOn: start, term: .open, completed: Set(1...30))
            #expect(state.start(h) == true)
            #expect(state.finish(id: h.id, on: start) == true)
        }
        #expect(state.finished.count == 100 && state.finished.first?.name == "100" && state.finished.last?.name == "1")
        #expect(state.start(ramadan) == true)
        store.save(state)
        #expect(store.load() == state)
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as? [String: Any])
        var entry = try #require((json["active"] as? [[String: Any]])?.first)
        entry["completed"] = [-1, 4, 31]
        var duplicate = entry
        duplicate["id"] = UUID().uuidString
        json["active"] = [NSNull(), entry, duplicate] as [Any]
        let history = try #require(json["finished"] as? [Any])
        json["finished"] = [false, history[0]] as [Any]
        json["reminderHour"] = 25
        json["reminderMinute"] = -4
        defaults.set(try JSONSerialization.data(withJSONObject: json), forKey: HatimStore.key)
        let loaded = store.load()
        #expect(loaded.active.count == 1 && loaded.active.first?.completed == [4])
        #expect(loaded.finished.count == 1)
        #expect(loaded.reminderHour == 23 && loaded.reminderMinute == 0)
        store.deleteAll()
        #expect(store.load() == HatimState(enabled: false, reminderEnabled: true, reminderHour: 23))
        defaults.set(Data("{}".utf8), forKey: HatimStore.key)
        #expect(store.load() == HatimState())
    }

    @Test("AC-10, HT-FR-030…034")
    func reminders() {
        let h = Hatim(name: "Özel", startedOn: start, term: .until(Hatim.monthlyEnd(from: start)), completed: [30])
        var state = HatimState(active: [h])
        let now = CivilDate(start).noon(in: zone)
        func list(_ date: Date) -> [PersonalReminder] {
            HatimReminders.make(state: state, now: date, calendar: calendar(), timeZone: zone)
        }
        #expect(list(now).isEmpty)
        state.reminderEnabled = true
        #expect(list(now).map(\.id) == ["hatim-last-2027-03-09", "hatim-daily-2027-02-09", "hatim-daily-2027-02-10"])
        #expect(list(now).allSatisfy { !($0.title + $0.body).contains("Özel") && !($0.title + $0.body).contains(where: \.isNumber) })
        #expect(state.start(ramadan) == true)
        #expect(list(now).count == 4)
        #expect(list(now.addingTimeInterval(9 * 3600)).count == 3)
        #expect(list(CivilDate(start).adding(days: 29).noon(in: zone)).map(\.id) == ["hatim-last-2027-03-09"])
        state.enabled = false
        #expect(list(now).isEmpty)
    }

    @Test("HT-FR-031…033: Önceki günlerden kalanlar ve dönem sınırları")
    func reminderPeriods() {
        var h = ramadan
        let today = CivilDate(start).adding(days: 11).noon(in: zone)
        func ids(_ now: Date) -> [String] {
            HatimReminders.make(state: HatimState(reminderEnabled: true, active: [h]),
                                now: now, calendar: calendar(), timeZone: zone).map(\.id)
        }
        let last = "hatim-last-2027-03-09"
        #expect(ids(CivilDate(start).adding(days: -3).noon(in: zone)) == [last])
        h.markThrough(10)
        h.markRead(12)
        // Bugünün cüzü okunduysa eski bir cüz kalsa da o gün bildirim gelmez (AC-10).
        #expect(!ids(today).contains("hatim-daily-2027-02-19"))
        #expect(ids(CivilDate(start).adding(days: 30).noon(in: zone)).isEmpty)
        h.markThrough(30)
        #expect(ids(today).isEmpty)
        #expect(HatimPlan.status(for: h, today: start, calendar: calendar()) == .complete)
        #expect(HatimPlan.primaryJuz(for: h, today: start, calendar: calendar()) == nil)
        h = Hatim(startedOn: start, term: .open)
        #expect(ids(today).count == 3)
        h.markThrough(30)
        #expect(ids(today).isEmpty)
    }

    @Test("HT-FR-027: Yeni bitiş tarihi kalan cüzleri bugünden dağıtır")
    func replanning() throws {
        var h = Hatim(startedOn: start, term: .until(start.adding(days: 9)), completed: Set(1...10))
        let today = start.adding(days: 20)
        h.setEnd(today.adding(days: 19), today: today)
        guard case .active(let day) = HatimPlan.status(for: h, today: today, calendar: calendar()) else {
            Issue.record("Hatim sürmeli"); return
        }
        #expect(day.dayNumber == 1 && day.totalDays == 20 && day.todayRemaining == 1 && day.carriedOver == 0)
        guard case .active(let last) = HatimPlan.status(for: h, today: today.adding(days: 19), calendar: calendar()) else {
            Issue.record("Son gün sürmeli"); return
        }
        #expect(last.todayRemaining == 20 && last.carriedOver == 19)
        #expect(try JSONDecoder().decode(Hatim.self, from: JSONEncoder().encode(h)) == h)

        let same = h
        h.setEnd(today.adding(days: 19), today: today.adding(days: 3))
        #expect(h == same)
        h.setEnd(nil, today: today)
        #expect(h.term == .open && h.replan == nil)
        let original = ramadan
        var mukabele = original
        mukabele.setEnd(today, today: today)
        #expect(mukabele == original)
    }

    @Test("HT-FR-013: Bitirme geri alınabilir")
    func undoFinish() {
        let h = Hatim(startedOn: start, term: .open, completed: Set(1...30))
        var state = HatimState(active: [h])
        #expect(state.finish(id: h.id, on: start) == true)
        #expect(state.undoFinish(id: h.id) == true)
        #expect(state.active == [h] && state.finished.isEmpty)
        #expect(state.finish(id: h.id, on: start) == true)
        #expect(state.start(Hatim(startedOn: start, term: .open)) == true)
        #expect(state.undoFinish(id: h.id) == false)
        #expect(state.finished.count == 1)
    }

    @Test("AC-11")
    func budget() throws {
        let today = DayKey(year: 2026, month: 12, day: 10)
        let now = CivilDate(today).noon(in: zone)
        let fasting = try #require(FastingReminder.make(
            state: FastingState(reminderEnabled: true, ledger: FastingLedger(remaining: 5)),
            now: now, calendar: calendar(), timeZone: zone
        ))
        let h = Hatim(startedOn: today, term: .until(Hatim.weeklyEnd(from: today)))
        let items = HatimReminders.make(state: HatimState(reminderEnabled: true, active: [h, ramadan]),
                                        now: now, calendar: calendar(), timeZone: zone)
        #expect(items.count == 5)
        let tight = NotificationPlanner(budget: 2).plan(now: now, settings: UserSettings(), content: nil,
                                                         personalReminders: [fasting] + items)
        #expect(Set(tight.map(\.id)) == [fasting.id, "hatim-last-2026-12-16"])
        let content = try DailyContentSelector(repository: RemoteFixture.content(), seed: 42, timeZone: zone)
        var settings = UserSettings()
        settings.location = SavedLocation(name: "İstanbul", coordinates: Coordinates(latitude: 41, longitude: 29),
                                          timeZoneIdentifier: zone.identifier)
        settings.verseEnabled = true
        settings.hadithEnabled = true
        settings.kerahatNotificationsEnabled = true
        settings.religiousDaysNotificationsEnabled = true
        let days = ReligiousDaysCalendar(days: try DaysBundle.decode(RemoteFixture.data(.days)), ramadan: nil, now: now)
        func plan(_ extra: [PersonalReminder]) -> [PlannedNotification] {
            NotificationPlanner().plan(now: now, settings: settings, content: content, kerahat: KerahatCalculator(),
                                       religiousDays: days, personalReminders: [fasting] + extra)
        }
        let base = plan([])
        let full = plan(items)
        #expect(base.count == 64 && full.count == 64)
        #expect(full.contains { $0.kind == .hatim } && full.contains { $0.kind == .fasting })
        let protected: Set<PlannedNotification.Kind> = [.prayer, .sahur, .reminder, .kerahat, .religiousDay, .fallback, .fasting]
        #expect(base.filter { protected.contains($0.kind) } == full.filter { protected.contains($0.kind) })
    }
}
