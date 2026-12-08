import Foundation
import HuzurKit
import SwiftUI
#if canImport(AlarmKit)
import ActivityKit
import AlarmKit
#endif

/// Planı alarm ve bildirim olarak ikiye ayıran saf kural. (AK-FR-004, AK-FR-005)
enum PrayerAlarmPlan {
    /// Aynı anda kurulan en fazla alarm. Apple sayı yayınlamaz; aşan girişler bildirim olarak kalır.
    static let alarmBudget = 12

    /// - Returns: `alarms`: alarm olarak kurulacak en yakın `budget` adet vakit girişi.
    ///            `notifications`: geri kalan her şey (bir giriş asla iki listede birden olmaz).
    static func split(
        plan: [PlannedNotification],
        alarmPrayers: Set<Prayer>,
        budget: Int = alarmBudget
    ) -> (alarms: [PlannedNotification], notifications: [PlannedNotification]) {
        guard !alarmPrayers.isEmpty, budget > 0 else { return ([], plan) }
        let candidateIDs = plan
            .filter { item in
                guard item.kind == .prayer, let prayer = item.prayer else { return false }
                return alarmPrayers.contains(prayer)
            }
            .sorted { $0.fireDate < $1.fireDate }
            .prefix(budget)
            .map(\.id)
        let chosen = Set(candidateIDs)
        let alarms = plan.filter { chosen.contains($0.id) }.sorted { $0.fireDate < $1.fireDate }
        let notifications = plan.filter { !chosen.contains($0.id) }
        return (alarms, notifications)
    }
}

#if canImport(AlarmKit)
@available(iOS 26.0, *)
struct PrayerAlarmMetadata: AlarmMetadata {
    var prayer: String
}

/// AlarmKit ile sessiz modu delen vakit alarmları. (AK-FR-003, AK-FR-006, AK-FR-007)
@available(iOS 26.0, *)
@MainActor
enum PrayerAlarmScheduler {
    static var isAuthorized: Bool {
        AlarmManager.shared.authorizationState == .authorized
    }

    /// İzin yoksa ister; sonuç izinli mi.
    static func requestAuthorization() async -> Bool {
        switch AlarmManager.shared.authorizationState {
        case .authorized: return true
        case .denied: return false
        case .notDetermined:
            let state = try? await AlarmManager.shared.requestAuthorization()
            return state == .authorized
        @unknown default: return false
        }
    }

    /// Uygulamanın tüm alarmlarını siler, verilen girişleri kurar.
    /// - Returns: Kurulamayan girişler (çağıran bunları bildirim olarak kurar).
    static func replaceAll(with items: [PlannedNotification]) async -> [PlannedNotification] {
        let manager = AlarmManager.shared
        if let existing = try? manager.alarms {
            for alarm in existing {
                try? manager.cancel(id: alarm.id)
            }
        }
        guard !items.isEmpty else { return [] }
        guard manager.authorizationState == .authorized else { return items }

        var failed: [PlannedNotification] = []
        for (index, item) in items.enumerated() {
            do {
                _ = try await manager.schedule(id: UUID(), configuration: configuration(for: item))
            } catch AlarmManager.AlarmError.maximumLimitReached {
                failed.append(contentsOf: items[index...])
                break
            } catch {
                failed.append(item)
            }
        }
        return failed
    }

    nonisolated private static func configuration(for item: PlannedNotification) -> AlarmManager.AlarmConfiguration<PrayerAlarmMetadata> {
        let title = LocalizedStringResource(String.LocalizationValue(item.title))
        let alert: AlarmPresentation.Alert
        if #available(iOS 26.1, *) {
            alert = AlarmPresentation.Alert(title: title)
        } else {
            alert = AlarmPresentation.Alert(
                title: title,
                stopButton: AlarmButton(text: "Durdur", textColor: .white, systemImageName: "stop.circle")
            )
        }
        let attributes = AlarmAttributes<PrayerAlarmMetadata>(
            presentation: AlarmPresentation(alert: alert),
            metadata: PrayerAlarmMetadata(prayer: item.prayer?.rawValue ?? ""),
            tintColor: .accentColor
        )
        let sound: AlertConfiguration.AlertSound = item.sound == .adhan ? .named("adhan_short.caf") : .default
        return .alarm(schedule: .fixed(item.fireDate), attributes: attributes, sound: sound)
    }
}
#endif
