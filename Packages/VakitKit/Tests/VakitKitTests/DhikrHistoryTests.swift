import Foundation
import Testing
import VakitKit

@Suite("Zikir geçmişi")
struct DhikrHistoryTests {
    private func withStore(
        _ body: (DhikrStore, DhikrHistoryStore, URL) throws -> Void
    ) throws {
        let id = UUID().uuidString
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(id, isDirectory: true)
        let history = DhikrHistoryStore(directory: directory)
        let defaults = try #require(UserDefaults(suiteName: id))
        let counters = DhikrStore(defaults: defaults, historyStore: history)
        defer {
            try? FileManager.default.removeItem(at: directory)
            defaults.removePersistentDomain(forName: id)
        }
        try body(counters, history, directory)
    }

    private func calendar(_ zone: String = "Europe/Istanbul") -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        calendar.firstWeekday = 2
        return calendar
    }

    private func date(_ iso8601: String) -> Date {
        try! Date(iso8601, strategy: .iso8601)
    }

    @Test func localMidnightSeparatesCountsAndPersistsAcrossInstances() throws {
        try withStore { counters, _, directory in
            let dhikr = Dhikr(name: "Zikir", target: 2)
            counters.save(DhikrState(items: [dhikr]))
            let calendar = calendar()
            #expect(counters.incrementSelected(at: date("2026-12-13T20:59:59Z"), calendar: calendar) == .counted)
            let midnight = date("2026-12-13T21:00:00Z")
            #expect(counters.incrementSelected(at: midnight, calendar: calendar) == .targetReached)

            let history = try DhikrHistoryStore(directory: directory).load(now: midnight, calendar: calendar)
            #expect(history.today == 1)
            #expect(history.thisWeek == 1)
            #expect(history.total == 2)
            #expect(history.lastDays(3).map(\.total) == [0, 1, 1])
            #expect(counters.load().selected?.rounds == 1)
        }
    }

    @Test func travellingDoesNotMoveEarlierCountsToAnotherDay() throws {
        try withStore { counters, history, _ in
            counters.save(DhikrState(items: [Dhikr(name: "Zikir")]))
            let instant = date("2026-12-13T22:00:00Z")
            counters.incrementSelected(at: instant, calendar: calendar())
            let losAngeles = calendar("America/Los_Angeles")
            let before = try history.load(now: instant, calendar: losAngeles)
            #expect(before.today == 0)
            counters.incrementSelected(at: instant, calendar: losAngeles)
            let later = date("2026-12-14T19:00:00Z")
            let after = try history.load(now: later, calendar: losAngeles)
            #expect(after.lastDays(2).map(\.total) == [1, 1])
        }
    }

    @Test func simultaneousWritesFromSeparateStoresPreserveEveryCount() throws {
        try withStore { counters, history, directory in
            let id = UUID().uuidString
            let defaults = try #require(UserDefaults(suiteName: id))
            defer { defaults.removePersistentDomain(forName: id) }
            let secondStore = DhikrStore(defaults: defaults, historyStore: DhikrHistoryStore(directory: directory))
            let dhikr = Dhikr(name: "Zikir")
            let now = date("2026-12-13T12:00:00Z")
            let calendar = calendar()
            counters.save(DhikrState(items: [dhikr]))
            secondStore.save(DhikrState(items: [dhikr]))

            DispatchQueue.concurrentPerform(iterations: 40) { index in
                let store = index.isMultiple(of: 2) ? counters : secondStore
                store.incrementSelected(at: now, calendar: calendar)
            }
            let snapshot = try history.load(now: now, calendar: calendar)
            #expect(snapshot.today == 40)
        }
    }

    @Test func resetDeletionAndExplicitClearAreIndependent() throws {
        try withStore { counters, history, _ in
            let now = date("2026-12-13T12:00:00Z")
            let calendar = calendar()
            let first = Dhikr(name: "Birinci")
            let second = Dhikr(name: "İkinci")
            counters.save(DhikrState(items: [first, second]))
            counters.incrementSelected(at: now, calendar: calendar)
            counters.mutate { $0.updateSelected { $0.reset() } }
            counters.mutate { $0.removeItems(withIDs: [first.id]) }
            counters.incrementSelected(at: now, calendar: calendar)
            let snapshot = try history.load(now: now, calendar: calendar)
            let entries = try #require(snapshot.lastDays(1).first?.entries)
            #expect(entries.first { $0.id == first.id }?.name == first.name)
            #expect(entries.first { $0.id == second.id }?.count == 1)
            #expect(snapshot.today == 2)
            try history.clear()
            let cleared = try history.load(now: now, calendar: calendar)
            #expect(cleared.total == 0)
            #expect(counters.load().selected?.count == 1)
        }
    }

    @Test func streakEndsYesterdayUntilAnEntireDayIsMissed() throws {
        try withStore { counters, history, _ in
            counters.save(DhikrState(items: [Dhikr(name: "Zikir")]))
            let calendar = calendar()
            for day in ["10", "12", "13"] {
                counters.incrementSelected(at: date("2026-12-\(day)T12:00:00Z"), calendar: calendar)
            }
            for (day, expected) in [("13", 2), ("14", 2), ("15", 0)] {
                let snapshot = try history.load(now: date("2026-12-\(day)T18:00:00Z"), calendar: calendar)
                #expect(snapshot.streak == expected)
            }
        }
    }

    @Test func pruneKeepsTodayAndPrevious364DayKeys() throws {
        try withStore { counters, history, _ in
            counters.save(DhikrState(items: [Dhikr(name: "Zikir")]))
            let calendar = calendar()
            let now = date("2026-12-13T12:00:00Z")
            for offset in [-365, -364, 0] {
                let day = try #require(calendar.date(byAdding: .day, value: offset, to: now))
                counters.incrementSelected(at: day, calendar: calendar)
            }
            let snapshot = try history.load(now: now, calendar: calendar)
            #expect(snapshot.total == 2)
            #expect(snapshot.lastDays(365).first?.total == 1)
            let earlier = try #require(calendar.date(byAdding: .day, value: -365, to: now))
            let pruned = try history.load(now: earlier, calendar: calendar)
            #expect(pruned.today == 0)
        }
    }
}
