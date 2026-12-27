import Foundation
import VakitKit
import Testing
@testable import Vakit

@MainActor
struct AppModelTests {
    private final class BundleMarker {}

    private static func fixtureRemoteConfig(trackingEnabled: Bool = true, ramadanEnabled: Bool = true) throws -> EffectiveRemoteConfig {
        let bundle = Bundle(for: BundleMarker.self)
        var values: [BundleKind: RemoteValues.Value] = [:]
        for kind in BundleKind.allCases {
            guard let url = bundle.url(forResource: kind.rawValue, withExtension: "json", subdirectory: "RemoteBundles") else {
                continue
            }
            var data = try Data(contentsOf: url)
            if kind == .config, !trackingEnabled || !ramadanEnabled,
               var obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               var flags = obj["flags"] as? [String: Bool] {
                flags["tracking"] = trackingEnabled
                flags["ramadanMode"] = ramadanEnabled
                obj["flags"] = flags
                data = try JSONSerialization.data(withJSONObject: obj)
            }
            values[kind] = RemoteValues.Value(data: data, source: .fixture)
        }
        return EffectiveRemoteConfig(values: RemoteValues(values: values))
    }

    @Test func dhikrUpdatesUseLatestStoredCountAndPersistSelection() throws {
        let suiteName = "AppModelTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let appStore = DhikrStore(defaults: defaults)
        let widgetStore = DhikrStore(defaults: try #require(UserDefaults(suiteName: suiteName)))
        let first = Dhikr(name: "Birinci", target: nil)
        let second = Dhikr(name: "İkinci", target: nil)
        appStore.save(DhikrState(items: [first, second], selectedID: first.id, didSeedDefaults: true))
        let model = AppModel(
            store: SettingsStore(defaults: defaults),
            dhikrStore: appStore,
            trackingStore: TrackingStore(defaults: defaults)
        )
        #expect(model.dhikr.selectedID == first.id)

        widgetStore.mutate { $0.updateSelected { $0.increment() } }
        model.updateDhikr { $0.selectedID = second.id }
        #expect(appStore.load().selectedID == second.id)
        #expect(appStore.load().items.first?.count == 1)

        widgetStore.mutate { $0.updateSelected { $0.increment() } }
        #expect(model.dhikr.selected?.count == 0)
        model.reloadDhikr()
        #expect(model.dhikr.selected?.count == 1)
    }

    @Test func trackingLaunchPrunesStoredLogAndUpdatesPersist() throws {
        let suiteName = "AppModelTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = TrackingStore(defaults: defaults)
        let today = DayKey(date: AppClock.now)
        let expired = today.adding(days: -400)
        let retained = today.adding(days: -399)
        var state = TrackingState()
        state.setEnabled(true, today: expired)
        state.log.toggle(.sabah, on: expired)
        state.log.toggle(.ogle, on: retained)
        store.save(state)

        let model = AppModel(
            store: SettingsStore(defaults: defaults),
            dhikrStore: DhikrStore(defaults: defaults),
            trackingStore: store
        )
        #expect(model.tracking.enabled)
        #expect(model.tracking.log.trackingStartedOn == expired)
        #expect(model.tracking.log.isPerformed(.ogle, on: retained))
        #expect(!model.tracking.log.isPerformed(.sabah, on: expired))
        let data = try #require(defaults.data(forKey: TrackingStore.key))
        #expect(try JSONDecoder().decode(TrackingState.self, from: data) == model.tracking)

        model.updateTracking { $0.qada.set(.sabah, to: 4) }
        #expect(store.load(today: today).qada.count(.sabah) == 4)
        #expect(model.tracking.qada.count(.sabah) == 4)
    }

    @Test func fastingReminderPlansThroughAppModelAndClearsWhenDebtBecomesZero() async throws {
        let suiteName = "AppModelTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settingsStore = SettingsStore(defaults: defaults)
        var initialSettings = settingsStore.load()
        initialSettings.location = SavedLocation(
            name: "İstanbul",
            coordinates: Coordinates(latitude: 41.0082, longitude: 28.9784),
            timeZoneIdentifier: "Europe/Istanbul"
        )
        settingsStore.save(initialSettings)

        let fastingStore = FastingStore(defaults: defaults)
        fastingStore.save(FastingState(
            enabled: true,
            reminderEnabled: true,
            ledger: FastingLedger(remaining: 3)
        ))

        let model = AppModel(
            store: settingsStore,
            dhikrStore: DhikrStore(defaults: defaults),
            trackingStore: TrackingStore(defaults: defaults),
            fastingStore: fastingStore
        )
        await model.applyRemote(try Self.fixtureRemoteConfig())

        let beforeReminder = try #require(ISO8601DateFormatter().date(from: "2026-12-26T12:00:00+03:00"))
        let withReminder = model.plannedNotifications(now: beforeReminder)
        #expect(withReminder.contains { $0.kind == .fasting && $0.id == "fasting-2027-02-08" })
        await model.reschedule(now: beforeReminder)
        #expect(model.plannedNotificationsCount == withReminder.count)

        // Borç 0 olunca hatırlatma kalkar ve yeniden planlama tetiklenir.
        model.updateFasting { $0.ledger.set(to: 0) }
        #expect(model.activeOrPendingRescheduleCount > 0)
        let withoutReminder = model.plannedNotifications(now: beforeReminder)
        #expect(!withoutReminder.contains { $0.kind == .fasting })
        await model.reschedule(now: beforeReminder)
        #expect(model.plannedNotificationsCount == withoutReminder.count)

        // Yeniden borç girilip oruç verisi silinince de hatırlatma kalkar.
        model.updateFasting { $0.ledger.set(to: 4) }
        #expect(model.plannedNotifications(now: beforeReminder).contains { $0.kind == .fasting })
        model.deleteFastingData()
        #expect(model.fasting.ledger.remaining == 0)
        #expect(!model.plannedNotifications(now: beforeReminder).contains { $0.kind == .fasting })

        // flags.tracking kapalıysa borç ve anahtar açık olsa bile hatırlatma kurulmaz (KO-FR-003).
        model.updateFasting { $0.ledger.set(to: 4) }
        await model.applyRemote(try Self.fixtureRemoteConfig(trackingEnabled: false))
        #expect(!model.plannedNotifications(now: beforeReminder).contains { $0.kind == .fasting })
    }

    @Test func hatimRemindersFollowMarksAndFeatureFlags() async throws {
        let suiteName = "AppModelTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settingsStore = SettingsStore(defaults: defaults)
        var initialSettings = settingsStore.load()
        initialSettings.location = SavedLocation(
            name: "İstanbul",
            coordinates: Coordinates(latitude: 41.0082, longitude: 28.9784),
            timeZoneIdentifier: "Europe/Istanbul"
        )
        settingsStore.save(initialSettings)

        let store = HatimStore(defaults: defaults)
        let model = AppModel(
            store: settingsStore,
            dhikrStore: DhikrStore(defaults: defaults),
            trackingStore: TrackingStore(defaults: defaults),
            fastingStore: FastingStore(defaults: defaults),
            hatimStore: store
        )
        await model.applyRemote(try Self.fixtureRemoteConfig())
        let now = try #require(ISO8601DateFormatter().date(from: "2027-02-19T12:00:00+03:00"))
        let today = DayKey(date: now, timeZone: model.activeTimeZone)
        let period = model.ramadanMode.calendar.currentOrNextPeriod(at: CivilDate(today))
        let item = Hatim(startedOn: today, term: .ramadan(hijriYear: period.hijriYear))
        model.updateHatim {
            $0.start(item)
            $0.reminderEnabled = true
        }
        #expect(model.plannedNotifications(now: now).contains { $0.id == "hatim-daily-2027-02-19" })
        model.updateHatim { $0.update(id: item.id) { $0.markThrough(12) } }
        #expect(!model.plannedNotifications(now: now).contains { $0.id == "hatim-daily-2027-02-19" })
        #expect(model.plannedNotifications(now: now).contains { $0.kind == .hatim })
        let saved = store.load()
        await model.applyRemote(try Self.fixtureRemoteConfig(ramadanEnabled: false))
        #expect(!model.plannedNotifications(now: now).contains { $0.kind == .hatim })
        #expect(store.load() == saved)
        #expect(model.hatim == saved)
        model.updateHatim { $0.start(Hatim(startedOn: today, term: .open)) }
        #expect(model.plannedNotifications(now: now).contains { $0.kind == .hatim })
        model.updateHatim { $0.enabled = false }
        #expect(!model.plannedNotifications(now: now).contains { $0.kind == .hatim })
        model.deleteHatimData()
        #expect(store.load().active.isEmpty)
        #expect(store.load().reminderEnabled)
    }

    @Test func worshipSectionsFollowFlagsAndSettings() async throws {
        let suiteName = "AppModelTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let model = AppModel(
            store: SettingsStore(defaults: defaults),
            dhikrStore: DhikrStore(defaults: defaults),
            trackingStore: TrackingStore(defaults: defaults),
            fastingStore: FastingStore(defaults: defaults),
            hatimStore: HatimStore(defaults: defaults)
        )
        await model.applyRemote(try Self.fixtureRemoteConfig())
        #expect(model.worshipSections == [.prayer, .fasting, .hatim, .dhikr])

        model.updateFasting { $0.enabled = false }
        #expect(model.worshipSections == [.prayer, .hatim, .dhikr])

        await model.applyRemote(try Self.fixtureRemoteConfig(trackingEnabled: false))
        #expect(model.worshipSections == [.dhikr])

        // Kayıtlı Zikirmatik seçimi İbadet olarak açılır (AC-9).
        #expect(MainTab(rawValue: "dhikr") == .worship)
    }

    @Test func featuredHatimPrefersMukabeleOnlyInRamadan() async throws {
        let suiteName = "AppModelTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let model = AppModel(
            store: SettingsStore(defaults: defaults),
            dhikrStore: DhikrStore(defaults: defaults),
            trackingStore: TrackingStore(defaults: defaults),
            fastingStore: FastingStore(defaults: defaults),
            hatimStore: HatimStore(defaults: defaults)
        )
        await model.applyRemote(try Self.fixtureRemoteConfig())
        let day = DayKey(year: 2027, month: 2, day: 10)
        let mukabele = Hatim(startedOn: day, term: .ramadan(hijriYear: 1448))
        let personal = Hatim(startedOn: day, term: .open)
        model.updateHatim { $0.start(mukabele) }
        #expect(model.featuredHatim(isRamadan: false)?.id == mukabele.id)
        model.updateHatim { $0.start(personal) }
        #expect(model.featuredHatim(isRamadan: true)?.id == mukabele.id)
        #expect(model.featuredHatim(isRamadan: false)?.id == personal.id)

        await model.applyRemote(try Self.fixtureRemoteConfig(ramadanEnabled: false))
        #expect(model.featuredHatim(isRamadan: true)?.id == personal.id)
    }

    @Test func deletingTrackingDataPreservesFastingAndViceVersa() throws {
        let suiteName = "AppModelTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let trackingStore = TrackingStore(defaults: defaults)
        let fastingStore = FastingStore(defaults: defaults)
        let model = AppModel(
            store: SettingsStore(defaults: defaults),
            dhikrStore: DhikrStore(defaults: defaults),
            trackingStore: trackingStore,
            fastingStore: fastingStore,
            hatimStore: HatimStore(defaults: defaults)
        )

        let day = DayKey(year: 2027, month: 2, day: 10)
        let item = Hatim(startedOn: day, term: .open)
        model.updateHatim { $0.start(item) }
        model.updateTracking {
            $0.qada.set(.sabah, to: 7)
            $0.log.toggle(.ogle, on: day)
        }
        model.updateFasting {
            $0.ledger.set(to: 5)
            $0.mark(.missed, on: day)
            _ = $0.addToDebt(day)
        }
        #expect(model.fasting.ledger.remaining == 6)

        model.deleteTrackingData()
        #expect(model.hatim.active == [item])
        #expect(model.tracking.qada.total == 0)
        #expect(!model.tracking.log.isPerformed(.ogle, on: day))
        #expect(model.fasting.ledger.remaining == 6)
        #expect(model.fasting.log.marks[day] == .missed)
        #expect(model.fasting.log.linkedDays.contains(day))
        #expect(fastingStore.load() == model.fasting)

        model.updateTracking { $0.qada.set(.ikindi, to: 3) }
        model.deleteFastingData()
        #expect(model.hatim.active == [item])
        #expect(HatimStore(defaults: defaults).load().active == [item])
        #expect(model.fasting.ledger.remaining == 0)
        #expect(model.fasting.log.marks.isEmpty)
        #expect(model.tracking.qada.count(.ikindi) == 3)
    }

    @Test func fastingLaunchPrunesAndMarkRespectsMaghribGate() throws {
        let suiteName = "AppModelTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settingsStore = SettingsStore(defaults: defaults)
        var initialSettings = settingsStore.load()
        initialSettings.location = SavedLocation(
            name: "İstanbul",
            coordinates: Coordinates(latitude: 41.0082, longitude: 28.9784),
            timeZoneIdentifier: "Europe/Istanbul"
        )
        settingsStore.save(initialSettings)

        let ancientDay = DayKey(year: 2020, month: 5, day: 1)
        let fastingStore = FastingStore(defaults: defaults)
        var stored = FastingState(ledger: FastingLedger(remaining: 2))
        stored.mark(.fasted, on: ancientDay)
        fastingStore.save(stored)

        let model = AppModel(
            store: settingsStore,
            dhikrStore: DhikrStore(defaults: defaults),
            trackingStore: TrackingStore(defaults: defaults),
            fastingStore: fastingStore
        )
        #expect(model.fasting.log.marks[ancientDay] == nil)
        #expect(model.fasting.ledger.remaining == 2)
        #expect(fastingStore.load().log.marks[ancientDay] == nil)

        let day = DayKey(year: 2027, month: 2, day: 19)
        let beforeIftar = try #require(ISO8601DateFormatter().date(from: "2027-02-19T14:00:00+03:00"))
        let afterIftar = try #require(ISO8601DateFormatter().date(from: "2027-02-19T20:30:00+03:00"))
        #expect(!model.markFast(.fasted, on: day, now: beforeIftar))
        #expect(model.markFast(.missed, on: day, now: beforeIftar))
        #expect(model.markFast(.fasted, on: day, now: afterIftar))
        #expect(model.fasting.log.marks[day] == .fasted)
    }
}
