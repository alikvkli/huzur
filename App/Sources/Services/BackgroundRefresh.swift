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
    public static func performHeadlessRefresh(now: Date = .now) async {
        let store = SettingsStore()
        let settings = store.load()
        guard let location = settings.location else { return }

        let selector = DailyContentSelector(seed: settings.contentSeed, timeZone: location.timeZone)
        let planned = NotificationPlanner().plan(now: now, settings: settings, content: selector)
        _ = await NotificationScheduler.shared.apply(plan: planned, timeZone: location.timeZone)

        WidgetCenter.shared.reloadAllTimelines()

        let todayVerse = selector.item(.ayet, on: now)
        await LiveActivityController.shared.sync(settings: settings, now: now, verse: todayVerse)
    }
}
