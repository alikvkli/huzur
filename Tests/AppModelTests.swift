import Foundation
import HuzurKit
import Testing
@testable import Huzur

@MainActor
struct AppModelTests {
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
}
