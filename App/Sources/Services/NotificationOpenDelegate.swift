import VakitKit
import SwiftUI
import UserNotifications

final class NotificationOpenDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, ObservableObject {
    enum Destination: Equatable {
        case times(UUID)
        case religiousDays(UUID)
        case fasting(UUID)
        case hatim(UUID)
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
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping @Sendable (UNNotificationPresentationOptions) -> Void
    ) {
        let options = Self.foregroundPresentationOptions(for: notification.request.content)
        Task { @MainActor in
            completionHandler(options)
        }
    }

    nonisolated static func foregroundPresentationOptions(for content: UNNotificationContent) -> UNNotificationPresentationOptions {
        switch content.threadIdentifier {
        case "vakit.\(PlannedNotification.Kind.prayer.rawValue)", "vakit.\(PlannedNotification.Kind.reminder.rawValue)":
            content.sound == nil ? [.banner, .list] : [.banner, .list, .sound]
        default:
            []
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping @Sendable () -> Void
    ) {
        let thread = response.notification.request.content.threadIdentifier
        let action = response.actionIdentifier
        // UIKit updates scene restoration during completion and requires the main thread.
        Task { @MainActor in
            defer { completionHandler() }
            guard action == UNNotificationDefaultActionIdentifier,
                  thread.hasPrefix("vakit.") else { return }
            switch thread {
            case "vakit.\(PlannedNotification.Kind.religiousDay.rawValue)":
                notificationOpen = .religiousDays(UUID())
            case "vakit.\(PlannedNotification.Kind.fasting.rawValue)":
                notificationOpen = .fasting(UUID())
            case "vakit.\(PlannedNotification.Kind.hatim.rawValue)":
                notificationOpen = .hatim(UUID())
            default:
                notificationOpen = .times(UUID())
            }
        }
    }
}
