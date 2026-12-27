@preconcurrency import BackgroundTasks
import Foundation
import VakitKit
import WidgetKit

/// Yaklaşık her 12 saatte bir bildirim planını ve widget'ları tazeleyen arka plan görevi. (T-025, FR-024)
public enum BackgroundRefresh {
    public static let taskIdentifier = "com.cloudkit.vakit.app.refresh"
    public static let refreshInterval: TimeInterval = 12 * 3600

    public static func register(onRefresh: @escaping @Sendable () async -> Void) {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: taskIdentifier,
            using: nil
        ) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handle(refreshTask, onRefresh: onRefresh)
        }
    }

    public static func scheduleNext(now: Date = AppClock.now) {
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = now.addingTimeInterval(refreshInterval)
        try? BGTaskScheduler.shared.submit(request)
    }

    private static func handle(
        _ task: BGAppRefreshTask,
        onRefresh: @escaping @Sendable () async -> Void
    ) {
        scheduleNext()

        let workTask = Task {
            await onRefresh()
            task.setTaskCompleted(success: !Task.isCancelled)
        }

        task.expirationHandler = {
            workTask.cancel()
        }
    }

    /// Uygulama modeli bellekte olmasa bile ayarları App Group'tan okuyup planı yenileyen bağımsız işleyici.
    ///
    /// Sıra (RC-FR-060, 061): önce bildirim yeniden planı (ağsız, her zaman tamamlanır), sonra uzak tur ve metrik.
    /// Görevin süresi dolarsa çağıran `Task` iptal edilir; bu, süren uzak turu iptal eder, plan etkilenmez.
    public static func performHeadlessRefresh(now: Date = AppClock.now) async {
        await planLocally(now: now)

        guard !Task.isCancelled else { return }
        let result = await AppRemote.sync.run(
            trigger: .background,
            metricsEnabled: AppRemote.metricsEnabled,
            isResourceConstrained: AppRemote.isResourceConstrained
        )
        // Yeni değerler (ör. şehir düzeltmesi) geldiyse plan bir kez daha, yine ağsız hesaplanır (RC-FR-036).
        if case .ran(let outcome) = result, !outcome.updated.isEmpty || outcome.adhanChanged, !Task.isCancelled {
            await planLocally(now: now)
        }
    }

    private static func planLocally(now: Date) async {
        let store = SettingsStore()
        let remote = AppRemote.loadEffective()
        PanelText.update(remote.remoteCopy)
        var settings = store.load(calc: remote.calc)
        if let corrected = CityCorrection.corrected(settings.location, remote: remote) {
            settings.location = corrected
            store.save(settings)
        }
        let timeZone = settings.location?.timeZone ?? .current
        let selector = DailyContentSelector(seed: settings.contentSeed, timeZone: timeZone, remote: remote)
        let planned = NotificationPlanner().plan(
            now: now,
            settings: settings,
            content: remote.flags.dailyContent ? selector : nil,
            ramadanPeriods: remote.ramadanPeriods,
            ramadanEnabled: remote.flags.ramadanMode,
            copy: remote.ramadanCopy,
            kerahat: remote.flags.kerahat ? remote.kerahatCalculator : nil,
            religiousDays: remote.religiousDaysCalendar(at: now),
            religiousDaysCopy: remote.religiousDaysCopy,
            personalReminders: remote.personalReminders(
                fasting: FastingStore().load(),
                hatim: HatimStore().load(),
                groups: HatimGroupStore().load().entries.map(\.visible),
                settings: settings,
                now: now,
                timeZone: timeZone
            )
        )
        _ = await NotificationScheduler.shared.apply(
            plan: planned,
            timeZone: timeZone,
            alarmPrayers: AlarmPreferences.load()
        )

        WidgetCenter.shared.reloadAllTimelines()

        let todayVerse = remote.flags.dailyContent ? selector.item(.ayet, on: now) : nil
        await LiveActivityController.shared.sync(settings: settings, now: now, verse: todayVerse, remote: remote)
    }
}
