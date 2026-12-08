import Foundation
import HuzurKit
import Observation
import UIKit
import WidgetKit

@MainActor
@Observable
public final class AppModel {
    public private(set) var settings: UserSettings
    public private(set) var todayTimes: DayPrayerTimes?
    public private(set) var currentPrayer: (prayer: Prayer, date: Date)?
    public private(set) var nextPrayer: (prayer: Prayer, date: Date)?
    /// Ramazan modu etkinse anlık durum; değilse `nil`. (RM-FR-004, RM-FR-020)
    public private(set) var ramadanSnapshot: RamadanSnapshot?
    /// İmsakiyesi gösterilebilecek Ramazan: süren ya da 30 gün içinde başlayan. (RM-FR-010)
    public private(set) var imsakiyePeriod: RamadanPeriod?
    public private(set) var todayVerse: DailyItem?
    public private(set) var todayHadith: DailyItem?
    public private(set) var healthSnapshot: NotificationHealthSnapshot = .initial
    public private(set) var plannedNotificationsCount: Int = 0
    public private(set) var isRescheduling = false
    /// Tamamlanan yeniden planlama sayısı; UI testleri yeniden planlamayı gözlemlemek için kullanır (#25).
    public private(set) var rescheduleCount: Int = 0
    #if DEBUG
    /// Birleştirme penceresinde bekleyen ya da çalışmakta olan yeniden planlama görevlerinin sayısı.
    var activeOrPendingRescheduleCount: Int = 0
    #endif

    public let locationService: LocationService

    @ObservationIgnored
    private let store: SettingsStore
    @ObservationIgnored
    private let scheduler: NotificationScheduler
    @ObservationIgnored
    private var coalescedRescheduleTask: Task<Void, Never>?

    public init(
        store: SettingsStore = SettingsStore(),
        scheduler: NotificationScheduler = .shared,
        locationService: LocationService? = nil
    ) {
        self.store = store
        self.scheduler = scheduler
        let loaded = store.load()
        // İlk açılışta üretilen rastgele `contentSeed`'i kalıcılaştır ki App ve Widget aynı içeriği seçsin.
        store.save(loaded)
        self.settings = loaded

        let locService = locationService ?? LocationService()
        locService.setBaseline(loaded.location?.coordinates)
        self.locationService = locService

        refreshDerivedState(now: AppClock.now)

        locService.onLocationEmitted = { [weak self] newLocation in
            guard let self else { return }
            self.updateSettings { settings in
                settings.location = newLocation
            }
        }
    }

    public var activeTimeZone: TimeZone {
        settings.location?.timeZone ?? .current
    }

    public var needsOnboarding: Bool {
        !settings.onboardingCompleted || settings.location == nil
    }

    public func refreshDerivedState(now: Date = AppClock.now) {
        let timeZone = activeTimeZone
        let selector = DailyContentSelector(seed: settings.contentSeed, timeZone: timeZone)
        todayVerse = selector.item(.ayet, on: now)
        todayHadith = selector.item(.hadis, on: now)

        if let schedule = settings.safeSchedule() {
            todayTimes = schedule.day(now)
            currentPrayer = schedule.current(at: now)
            nextPrayer = schedule.next(after: now)
            let mode = settings.ramadanMode()
            ramadanSnapshot = mode.snapshot(at: now, schedule: schedule)
            imsakiyePeriod = mode.imsakiyePeriod(at: now, timeZone: timeZone)
        } else {
            todayTimes = nil
            currentPrayer = nil
            nextPrayer = nil
            ramadanSnapshot = nil
            imsakiyePeriod = nil
        }
    }

    public func updateSettings(_ mutate: (inout UserSettings) -> Void) {
        var copy = settings
        mutate(&copy)
        guard copy != settings else { return }
        settings = copy
        store.save(copy)
        locationService.setBaseline(copy.location?.coordinates)
        refreshDerivedState(now: AppClock.now)
        scheduleCoalescedReschedule()
    }

    public func selectCity(_ city: TurkishCity) {
        updateSettings { settings in
            settings.location = city.savedLocation
        }
    }

    public func completeOnboarding() {
        updateSettings { settings in
            settings.onboardingCompleted = true
        }
    }

    @discardableResult
    public func requestNotificationPermission() async -> Bool {
        let granted = await scheduler.requestAuthorization()
        await reschedule()
        return granted
    }

    public func refreshHealthOnly() async {
        healthSnapshot = await scheduler.fetchHealthSnapshot()
    }

    private func scheduleCoalescedReschedule() {
        coalescedRescheduleTask?.cancel()
        #if DEBUG
        activeOrPendingRescheduleCount += 1
        #endif
        coalescedRescheduleTask = Task { [weak self] in
            #if DEBUG
            defer { self?.activeOrPendingRescheduleCount -= 1 }
            #endif
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled, let self else { return }
            await self.reschedule()
        }
    }

    /// Bildirimleri yeniden planlar, widget zaman çizelgelerini ve Live Activity durumunu günceller. (FR-024)
    public func reschedule(now: Date = AppClock.now) async {
        coalescedRescheduleTask?.cancel()
        #if DEBUG
        activeOrPendingRescheduleCount += 1
        defer { activeOrPendingRescheduleCount -= 1 }
        #endif
        isRescheduling = true
        defer { isRescheduling = false }

        refreshDerivedState(now: now)
        locationService.resumeMonitoringIfAuthorized()

        let currentSettings = settings
        let timeZone = activeTimeZone
        let selector = DailyContentSelector(seed: currentSettings.contentSeed, timeZone: timeZone)
        let planned = NotificationPlanner().plan(now: now, settings: currentSettings, content: selector)
        plannedNotificationsCount = planned.count

        healthSnapshot = await scheduler.apply(plan: planned, timeZone: timeZone)
        WidgetCenter.shared.reloadAllTimelines()
        await LiveActivityController.shared.sync(settings: currentSettings, now: now, verse: todayVerse)
        BackgroundRefresh.scheduleNext(now: now)
        rescheduleCount += 1
    }
}
