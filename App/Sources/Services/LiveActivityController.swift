@preconcurrency import ActivityKit
import Foundation
import VakitKit

/// Kilit ekranı ve Dynamic Island Canlı Etkinlik yöneticisi. (T-032, FR-043)
@MainActor
public final class LiveActivityController {
    public static let shared = LiveActivityController()

    private init() {}

    /// - Parameter remote: `flags.liveActivity` kapalıysa etkinlik başlatılmaz, süren etkinlik kapatılır (RC-FR-030).
    public func sync(settings: UserSettings, now: Date = .now, verse: DailyItem?, remote: EffectiveRemoteConfig) async {
        guard remote.isReady, remote.flags.liveActivity,
              settings.liveActivityEnabled,
              let location = settings.location,
              let schedule = settings.safeSchedule(),
              ActivityAuthorizationInfo().areActivitiesEnabled
        else {
            await endAll()
            return
        }

        let next = schedule.next(after: now)
        let current = schedule.current(at: now)
        // RM-FR-023: mod etkinse etkinlik Ramazan hedefini gösterir; hedef saat `staleDate` olur.
        let ramadan = RamadanDisplay(snapshot: remote.activeRamadanMode(settings: settings)?.snapshot(at: now, schedule: schedule), copy: remote.ramadanCopy)
        let state = PrayerActivityAttributes.ContentState(
            locationName: location.name,
            nextPrayer: next.prayer,
            nextPrayerDate: next.date,
            currentPrayer: current.prayer,
            currentPrayerDate: current.date,
            verseSnippet: PrayerTimeFormat.snippet(verse?.text ?? "", maxLength: 96),
            verseReference: verse?.reference ?? "",
            ramadan: ramadan,
            timeZoneIdentifier: location.timeZone.identifier
        )
        let content = ActivityContent(state: state, staleDate: ramadan?.targetDate ?? next.date)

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
