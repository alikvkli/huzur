import Foundation
import VakitKit
@preconcurrency import UserNotifications

public struct NotificationHealthSnapshot: Sendable, Equatable {
    public var authorizationStatus: UNAuthorizationStatus
    public var timeSensitiveEnabled: Bool
    public var pendingCount: Int
    public var lastFireDate: Date?

    public static let initial = NotificationHealthSnapshot(
        authorizationStatus: .notDetermined,
        timeSensitiveEnabled: false,
        pendingCount: 0,
        lastFireDate: nil
    )

    public var authorizationDescription: String {
        switch authorizationStatus {
        case .authorized: PanelText.string("İzin Verildi")
        case .denied: PanelText.string("Reddedildi")
        case .notDetermined: PanelText.string("Henüz Sorulmadı")
        case .provisional: PanelText.string("Geçici İzin")
        case .ephemeral: PanelText.string("Kısa Süreli İzin")
        @unknown default: PanelText.string("Bilinmiyor")
        }
    }

    public var isAuthorized: Bool {
        switch authorizationStatus {
        case .authorized, .provisional, .ephemeral: true
        default: false
        }
    }
}

/// `PlannedNotification` planını `UNUserNotificationCenter` isteklerine dönüştüren idempotent adaptör. (T-020, FR-020, FR-025)
public actor NotificationScheduler {
    public static let shared = NotificationScheduler()

    public init() {
        Task { await registerCategories() }
    }

    public func registerCategories() {
        #if DEBUG
        if UITestSupport.isActive { return }
        #endif
        let center = UNUserNotificationCenter.current()
        let categories: Set<UNNotificationCategory> = [
            UNNotificationCategory(identifier: Self.categoryIdentifier(for: .prayer), actions: [], intentIdentifiers: []),
            UNNotificationCategory(identifier: Self.categoryIdentifier(for: .sahur), actions: [], intentIdentifiers: []),
            UNNotificationCategory(identifier: Self.categoryIdentifier(for: .reminder), actions: [], intentIdentifiers: []),
            UNNotificationCategory(identifier: Self.categoryIdentifier(for: .ayet), actions: [], intentIdentifiers: []),
            UNNotificationCategory(identifier: Self.categoryIdentifier(for: .hadis), actions: [], intentIdentifiers: []),
            UNNotificationCategory(identifier: Self.categoryIdentifier(for: .religiousDay), actions: [], intentIdentifiers: []),
            UNNotificationCategory(identifier: Self.categoryIdentifier(for: .fasting), actions: [], intentIdentifiers: []),
            UNNotificationCategory(identifier: Self.categoryIdentifier(for: .hatim), actions: [], intentIdentifiers: []),
            UNNotificationCategory(identifier: Self.categoryIdentifier(for: .fallback), actions: [], intentIdentifiers: []),
        ]
        center.setNotificationCategories(categories)
    }

    @discardableResult
    public func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        registerCategories()
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    /// Mevcut bekleyen bildirimleri (iOS 26+'da alarmları da) temizleyip planı yeniden uygular (idempotent).
    /// - Parameter alarmPrayers: "Alarm olarak çal" açık vakitler. Bu vakitlerin girişleri yalnızca alarm olur;
    ///   kurulamayanlar bildirime düşer. (AK-FR-004, AK-FR-005)
    public func apply(
        plan: [PlannedNotification],
        timeZone: TimeZone,
        alarmPrayers: Set<Prayer> = []
    ) async -> NotificationHealthSnapshot {
        // Actor `await` noktalarında yeniden girişlidir: uygulama açılışı, ön plan ve arka plan yenilemesi
        // eşzamanlı `apply` çağırırsa "tümünü sil + ekle" adımları iç içe geçip iki planın karışımı kalır
        // (yedek son sırada olmaz). Çağrıları sıraya diz; son çağrının planı kazanır.
        let previous = applyTail
        let task = Task { () -> NotificationHealthSnapshot in
            await previous?.value
            return await self.applyNow(plan: plan, timeZone: timeZone, alarmPrayers: alarmPrayers)
        }
        applyTail = Task { _ = await task.value }
        return await task.value
    }

    private var applyTail: Task<Void, Never>?

    private func applyNow(
        plan: [PlannedNotification],
        timeZone: TimeZone,
        alarmPrayers: Set<Prayer>
    ) async -> NotificationHealthSnapshot {
        #if DEBUG
        // Yeni/silinmiş simülatörün ilk soğuk açılışında SpringBoard UserNotifications XPC servisi
        // 40-100 sn boyunca yanıt vermeyebilir; UI sıfırlama kipinde sistem XPC'sini bekleme.
        if UITestSupport.isActive {
            return .initial
        }
        #endif
        // Tek tur boyunca tek ses adı: ağ turu ortada adı değiştirse de bildirim ve alarm tutarlı kalır.
        let adhanSound = AppRemote.adhanStore.currentName
        let notificationPlan = await Self.scheduleAlarms(from: plan, alarmPrayers: alarmPrayers, adhanSound: adhanSound)

        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()

        center.removeAllPendingNotificationRequests()

        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone

            for item in notificationPlan {
                let request = Self.makeRequest(for: item, calendar: calendar, timeZone: timeZone, adhanSound: adhanSound)
                try? await center.add(request)
            }
        default:
            break
        }

        return await fetchHealthSnapshot()
    }

    /// iOS 26+'da alarm girişlerini AlarmKit'e verir; bildirim olarak kurulacak listeyi döndürür.
    private static func scheduleAlarms(
        from plan: [PlannedNotification],
        alarmPrayers: Set<Prayer>,
        adhanSound: String
    ) async -> [PlannedNotification] {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            let split = PrayerAlarmPlan.split(plan: plan, alarmPrayers: alarmPrayers)
            let failed = await PrayerAlarmScheduler.replaceAll(with: split.alarms, adhanSound: adhanSound)
            return (split.notifications + failed).sorted { $0.fireDate < $1.fireDate }
        }
        #endif
        return plan
    }

    public func fetchHealthSnapshot() async -> NotificationHealthSnapshot {
        #if DEBUG
        if UITestSupport.isActive {
            return .initial
        }
        #endif
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        let pending = await center.pendingNotificationRequests()

        let triggerDates: [Date] = pending.compactMap { request in
            (request.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()
        }

        return NotificationHealthSnapshot(
            authorizationStatus: settings.authorizationStatus,
            timeSensitiveEnabled: settings.timeSensitiveSetting == .enabled,
            pendingCount: pending.count,
            lastFireDate: triggerDates.max()
        )
    }

    public static func makeRequest(
        for item: PlannedNotification,
        calendar: Calendar,
        timeZone: TimeZone,
        adhanSound: String
    ) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = item.title
        content.body = item.body
        content.threadIdentifier = "vakit.\(item.kind.rawValue)"
        content.categoryIdentifier = categoryIdentifier(for: item.kind)
        content.interruptionLevel = item.isTimeSensitive ? .timeSensitive : .active

        switch item.sound {
        case .adhan:
            content.sound = UNNotificationSound(named: UNNotificationSoundName(adhanSound))
        case .system:
            content.sound = .default
        case .silent:
            content.sound = nil
        }

        var triggerCalendar = calendar
        triggerCalendar.timeZone = item.kind == .religiousDay ? ReligiousDaysCalendar.timeZone : timeZone
        var components = triggerCalendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: item.fireDate
        )
        components.timeZone = triggerCalendar.timeZone

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: item.id, content: content, trigger: trigger)
    }

    private static func categoryIdentifier(for kind: PlannedNotification.Kind) -> String {
        "VAKIT_\(kind.rawValue.uppercased())"
    }
}
