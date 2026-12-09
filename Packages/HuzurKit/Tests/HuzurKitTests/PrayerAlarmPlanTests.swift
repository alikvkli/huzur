import Foundation
import Testing
@testable import HuzurKit

struct PrayerAlarmPlanTests {
    @Test("AK-AC-2: Yalnızca alarmı açık vakit girişleri bildirim listesinden çıkar")
    func enabledPrayerMovesToAlarms() {
        let imsak = notification("imsak", at: 30, kind: .prayer, prayer: .imsak)
        let reminder = notification("imsak-reminder", at: 15, kind: .reminder, prayer: .imsak)
        let ogle = notification("ogle", at: 60, kind: .prayer, prayer: .ogle)
        let fallback = notification("fallback", at: 90, kind: .fallback)

        let split = PrayerAlarmPlan.split(plan: [reminder, imsak, ogle, fallback], alarmPrayers: [.imsak])

        #expect(split.alarms == [imsak])
        #expect(split.notifications == [reminder, ogle, fallback])
    }

    @Test("AK-AC-3: En yakın 12 vakit alarm olur, bütçeyi aşanlar bildirim olarak kalır")
    func nearestPrayersFitDefaultBudget() {
        let prayers = (1...14).map { day in
            notification("imsak-\(day)", at: day * 24 * 60, kind: .prayer, prayer: .imsak)
        }

        let split = PrayerAlarmPlan.split(plan: Array(prayers.reversed()), alarmPrayers: [.imsak])

        #expect(split.alarms == Array(prayers.prefix(12)))
        #expect(split.notifications == [prayers[13], prayers[12]])
    }

    private func notification(
        _ id: String,
        at minutes: Int,
        kind: PlannedNotification.Kind,
        prayer: Prayer? = nil
    ) -> PlannedNotification {
        PlannedNotification(
            id: id,
            kind: kind,
            fireDate: Date(timeIntervalSince1970: TimeInterval(minutes * 60)),
            title: id,
            body: "",
            sound: .silent,
            isTimeSensitive: kind == .prayer,
            prayer: prayer
        )
    }
}
