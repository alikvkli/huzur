@preconcurrency import ActivityKit
import Foundation
import HuzurKit

/// Kilit ekranı ve Dynamic Island Canlı Etkinlik yöneticisi. (T-032, FR-043)
@MainActor
public final class LiveActivityController {
    public static let shared = LiveActivityController()

    private init() {}

    public func sync(settings: UserSettings, now: Date = .now, verse: DailyItem?) async {
        guard settings.liveActivityEnabled,
              let location = settings.location,
              let schedule = settings.safeSchedule(),
              ActivityAuthorizationInfo().areActivitiesEnabled
        else {
            await endAll()
            return
        }

        let next = schedule.next(after: now)
        let current = schedule.current(at: now)
        let state = PrayerActivityAttributes.ContentState(
            locationName: location.name,
            nextPrayer: next.prayer,
            nextPrayerDate: next.date,
            currentPrayer: current.prayer,
            currentPrayerDate: current.date,
            verseSnippet: PrayerTimeFormat.snippet(verse?.text ?? "", maxLength: 96),
            verseReference: verse?.reference ?? ""
        )
        let content = ActivityContent(state: state, staleDate: next.date)

        let existing = Activity<PrayerActivityAttributes>.activities
        if let primary = existing.first {
            await primary.update(content)
            for extra in existing.dropFirst() {
                await extra.end(nil, dismissalPolicy: .immediate)
            }
        } else {
            _ = try? Activity.request(
                attributes: PrayerActivityAttributes(),
                content: content,
                pushType: nil
            )
        }
    }

    public func endAll() async {
        for activity in Activity<PrayerActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
