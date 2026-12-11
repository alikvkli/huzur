import VakitKit
import SwiftUI
import UserNotifications

final class NotificationOpenDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, ObservableObject {
    enum Destination: Equatable {
        case times(UUID)
        case religiousDays(UUID)
    }

    @Published private(set) var notificationOpen: Destination?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        Self.foregroundPresentationOptions(for: notification.request.content)
    }

    nonisolated static func foregroundPresentationOptions(for content: UNNotificationContent) -> UNNotificationPresentationOptions {
        switch content.threadIdentifier {
        case "vakit.\(PlannedNotification.Kind.prayer.rawValue)", "vakit.\(PlannedNotification.Kind.reminder.rawValue)":
            content.sound == nil ? [.banner, .list] : [.banner, .list, .sound]
        default:
            []
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let thread = response.notification.request.content.threadIdentifier
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier,
              thread.hasPrefix("vakit.") else { return }
        let isReligiousDay = thread == "vakit.\(PlannedNotification.Kind.religiousDay.rawValue)"
        await MainActor.run {
            notificationOpen = isReligiousDay ? .religiousDays(UUID()) : .times(UUID())
        }
    }
}
