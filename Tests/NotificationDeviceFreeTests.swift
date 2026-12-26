import Foundation
import VakitKit
import Testing
@preconcurrency import UserNotifications
@testable import Vakit

/// #27 (T-048): gerçek cihaz gerektirmeyen kısım. Simülatörde gerçek `UNUserNotificationCenter` kullanır.
/// İzin, `scripts/test-notifications.sh` içinde `simctl privacy grant notifications` ile önceden verilir.
/// Gerçek cihaz adımları: docs/app-store/yayin-kontrol-listesi.md ("Bildirim doğrulaması (#27)").
@Suite("Bildirim planı — gerçek merkez (simülatör)", .serialized)
@MainActor
struct NotificationDeviceFreeTests {
    private final class BundleMarker {}
    private static func fullSettings() -> UserSettings {
        var settings = UserSettings()
        settings.location = SavedLocation(
            name: "İstanbul",
            coordinates: Coordinates(latitude: 41.0082, longitude: 28.9784),
            timeZoneIdentifier: "Europe/Istanbul"
        )
        settings.verseEnabled = true
        settings.hadithEnabled = true
        settings.kerahatNotificationsEnabled = true
        settings.prayerPreferences = Dictionary(
            uniqueKeysWithValues: Prayer.allCases.map {
                ($0, PrayerPreference(enabled: true, reminderMinutes: 15, sound: .system))
            }
        )
        return settings
    }

    private static func makePlan(now: Date = .now) throws -> [PlannedNotification] {
        let settings = fullSettings()
        let location = try #require(settings.location)
        let fixture = try #require(Bundle(for: BundleMarker.self).url(
            forResource: "content", withExtension: "json", subdirectory: "RemoteBundles"
        ))
        let content = try ContentBundle.decode(Data(contentsOf: fixture))
        let selector = DailyContentSelector(repository: ContentRepository(bundle: content),
                                            seed: settings.contentSeed, timeZone: location.timeZone)
        return NotificationPlanner().plan(now: now, settings: settings, content: selector, kerahat: KerahatCalculator())
    }

    private static func requireAuthorized() async throws {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        try #require(
            status == .authorized || status == .provisional,
            "Bildirim izni yok. scripts/test-notifications.sh ile çalıştırın (simctl privacy grant)."
        )
    }

    @Test func planIsAppliedWithinSystemLimitWithFallbackLast() async throws {
        try await Self.requireAuthorized()
        let plan = try Self.makePlan()
        let tz = try #require(TimeZone(identifier: "Europe/Istanbul"))

        let snapshot = await NotificationScheduler.shared.apply(plan: plan, timeZone: tz)
        let pending = await UNUserNotificationCenter.current().pendingNotificationRequests()

        #expect(pending.count <= NotificationPlanner.systemLimit)
        #expect(pending.count == plan.count)
        #expect(snapshot.pendingCount == pending.count)
        #expect(plan.last?.kind == .fallback)

        // En geç tetiklenen bekleyen bildirim yedek bildirimdir.
        let sorted = pending.compactMap { r -> (String, Date)? in
            guard let date = (r.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() else { return nil }
            return (r.identifier, date)
        }.sorted { $0.1 < $1.1 }
        #expect(sorted.last?.0 == "fallback")
        #expect(pending.filter { $0.identifier == "fallback" }.count == 1)

        // İdempotent: ikinci uygulama sayıyı çoğaltmaz.
        _ = await NotificationScheduler.shared.apply(plan: plan, timeZone: tz)
        #expect(await UNUserNotificationCenter.current().pendingNotificationRequests().count == pending.count)
    }

    /// Kök neden regresyonu: uygulama açılışı/ön plan/arka plan yenilemesi `apply`'ı eşzamanlı çağırınca
    /// "sil + ekle" adımları iç içe geçip iki planın karışımı kalıyordu; yedek son sırada olmuyordu.
    @Test func concurrentAppliesNeverInterleaveAndFallbackStaysLast() async throws {
        try await Self.requireAuthorized()
        let tz = try #require(TimeZone(identifier: "Europe/Istanbul"))
        let now = Date.now
        let full = try Self.makePlan(now: now)
        let later = try Self.makePlan(now: now.addingTimeInterval(5 * 86_400))

        await withTaskGroup(of: Void.self) { group in
            for plan in [full, later, full, later, full] {
                group.addTask { _ = await NotificationScheduler.shared.apply(plan: plan, timeZone: tz) }
            }
        }
        let pending = await UNUserNotificationCenter.current().pendingNotificationRequests()
        // Görevlerin sıraya giriş düzeni garanti değildir: son çağrının planı tek başına ve eksiksiz kalmalı.
        let identifiers = Set(pending.map(\.identifier))
        #expect(pending.count == identifiers.count)
        #expect(identifiers == Set(full.map(\.id)) || identifiers == Set(later.map(\.id)))
        let last = pending.compactMap { r -> (String, Date)? in
            guard let d = (r.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() else { return nil }
            return (r.identifier, d)
        }.max { $0.1 < $1.1 }
        #expect(last?.0 == "fallback")
    }

    @Test func interruptionLevelMatchesTimeSensitivityPerKind() async throws {
        try await Self.requireAuthorized()
        let plan = try Self.makePlan()
        let tz = try #require(TimeZone(identifier: "Europe/Istanbul"))
        _ = await NotificationScheduler.shared.apply(plan: plan, timeZone: tz)
        let pending = await UNUserNotificationCenter.current().pendingNotificationRequests()
        let byID = Dictionary(uniqueKeysWithValues: plan.map { ($0.id, $0) })

        var seenKinds: Set<PlannedNotification.Kind> = []
        for request in pending {
            let item = try #require(byID[request.identifier])
            seenKinds.insert(item.kind)
            let expected: UNNotificationInterruptionLevel = switch item.kind {
            case .prayer, .sahur, .reminder, .fallback: .timeSensitive
            case .kerahat, .ayet, .hadis, .religiousDay, .fasting, .hatim: .active
            }
            #expect(request.content.interruptionLevel == expected, "\(item.kind) beklenmeyen seviye")
            #expect(item.isTimeSensitive == (expected == .timeSensitive))
        }
        #expect(seenKinds.isSuperset(of: [.prayer, .reminder, .fallback]))
    }

    @Test(arguments: NotificationSound.allCases)
    func foregroundPrayerPresentationUsesScheduledSound(sound: NotificationSound) throws {
        var settings = Self.fullSettings()
        settings.prayerPreferences[.ogle]?.sound = sound
        let timeZone = try #require(settings.location?.timeZone)
        let now = try #require(ISO8601DateFormatter().date(from: "2026-12-11T01:00:00Z"))
        let plan = NotificationPlanner(horizonDays: 1).plan(now: now, settings: settings, content: nil)
        let calendar = Calendar(identifier: .gregorian)
        let prayer = try #require(plan.first { $0.kind == .prayer && $0.prayer == .ogle })
        let request = NotificationScheduler.makeRequest(for: prayer, calendar: calendar, timeZone: timeZone,
                                                        adhanSound: AdhanSoundStore.defaultName)
        let options = NotificationOpenDelegate.foregroundPresentationOptions(for: request.content)
        #expect(options.contains(.banner))
        #expect(options.contains(.sound) == (sound != .silent))
        #expect((request.content.sound == nil) == (sound == .silent))
        #expect((request.content.sound == .default) == (sound == .system))

        let unrelated = UNMutableNotificationContent()
        unrelated.threadIdentifier = "vakit.ayet"
        unrelated.sound = .default
        #expect(NotificationOpenDelegate.foregroundPresentationOptions(for: unrelated).isEmpty)
    }

    @Test func religiousDayRequestKeepsTurkeyTimeZone() throws {
        let now = try #require(ISO8601DateFormatter().date(from: "2026-12-10T05:00:00Z"))
        let data = Data("""
        {"items":[{"id":"regaip","name":"Regaip Kandili","type":"kandil","date":"2026-12-10"}]}
        """.utf8)
        let days = ReligiousDaysCalendar(days: try DaysBundle.decode(data), ramadan: nil, now: now)
        let item = try #require(NotificationPlanner().plan(now: now, settings: UserSettings(), content: nil,
                                                           religiousDays: days).first)
        let timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let request = NotificationScheduler.makeRequest(for: item, calendar: Calendar(identifier: .gregorian),
                                                        timeZone: timeZone, adhanSound: "")
        let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)
        #expect(trigger.dateComponents.timeZone == ReligiousDaysCalendar.timeZone)
        #expect(trigger.dateComponents.day == 10)
        #expect(trigger.dateComponents.hour == 9)
        #expect(request.content.threadIdentifier == "vakit.religiousDay")
        #expect(request.content.interruptionLevel == .active)
    }

    @Test func priorityOrderIsPrayerSahurReminderKerahatContentFallback() {
        typealias K = PlannedNotification.Kind
        let ordered: [K] = [.prayer, .sahur, .reminder, .kerahat, .ayet, .fallback]
        #expect(ordered.map(\.priority) == ordered.map(\.priority).sorted())
        #expect(Set(ordered.map(\.priority)).count == ordered.count)
        #expect(K.ayet.priority == K.hadis.priority)
    }

    @Test func planIsSortedByDateThenPriorityAndFallbackFollowsLast() throws {
        let plan = try Self.makePlan()
        let body = plan.dropLast()
        for (a, b) in zip(body, body.dropFirst()) {
            #expect((a.fireDate, a.kind.priority) <= (b.fireDate, b.kind.priority))
        }
        let fallback = try #require(plan.last)
        #expect(fallback.kind == .fallback)
        #expect(fallback.fireDate > (try #require(body.last)).fireDate)
        #expect(plan.count <= NotificationPlanner.systemLimit)
    }

    /// BGAppRefresh işleyicisinin çağırdığı bağımsız yenileme, silinmiş planı yeniden kurar.
    @Test func headlessRefreshRebuildsClearedPlan() async throws {
        try await Self.requireAuthorized()
        let store = SettingsStore()
        let previous = store.load()
        defer { store.save(previous) }
        store.save(Self.fullSettings())

        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        #expect(await center.pendingNotificationRequests().isEmpty)

        await BackgroundRefresh.performHeadlessRefresh()

        let pending = await center.pendingNotificationRequests()
        #expect(!pending.isEmpty)
        #expect(pending.count <= NotificationPlanner.systemLimit)
        #expect(pending.contains { $0.identifier == "fallback" })
        center.removeAllPendingNotificationRequests()
    }
}
