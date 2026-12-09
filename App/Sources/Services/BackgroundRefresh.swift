@preconcurrency import BackgroundTasks
import Foundation
import HuzurKit
import WidgetKit

/// Yaklaşık her 12 saatte bir bildirim planını ve widget'ları tazeleyen arka plan görevi. (T-025, FR-024)
public enum BackgroundRefresh {
    public static let taskIdentifier = "com.huzur.app.refresh"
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

    public static func scheduleNext(now: Date = .now) {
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
    public static func performHeadlessRefresh(now: Date = .now) async {
        await planLocally(now: now)

        guard !Task.isCancelled else { return }
        let soundBefore = AppRemote.adhanStore.currentName
        let result = await AppRemote.sync.run(
            trigger: .background,
            policy: AppRemote.currentPolicy(),
            metricsEnabled: AppRemote.metricsEnabled
        )
        // Yeni değerler (ör. şehir düzeltmesi) geldiyse plan bir kez daha, yine ağsız hesaplanır (RC-FR-036).
        let soundChanged = AppRemote.adhanStore.currentName != soundBefore
        if case .ran(let outcome) = result, !outcome.updated.isEmpty || soundChanged, !Task.isCancelled {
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
        guard let location = settings.location else { return }

        let selector = DailyContentSelector(seed: settings.contentSeed, timeZone: location.timeZone, remote: remote)
        let planned = NotificationPlanner().plan(
            now: now,
            settings: settings,
            content: remote.flags.dailyContent ? selector : nil,
            ramadanPeriods: remote.ramadanPeriods,
            ramadanEnabled: remote.flags.ramadanMode,
            copy: remote.ramadanCopy,
            kerahat: remote.flags.kerahat ? remote.kerahatCalculator : nil
        )
        _ = await NotificationScheduler.shared.apply(
            plan: planned,
            timeZone: location.timeZone,
            alarmPrayers: AlarmPreferences.load()
        )

        WidgetCenter.shared.reloadAllTimelines()

        let todayVerse = remote.flags.dailyContent ? selector.item(.ayet, on: now) : nil
        await LiveActivityController.shared.sync(settings: settings, now: now, verse: todayVerse, remote: remote)
    }
}
