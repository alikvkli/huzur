#if DEBUG
import Foundation
import VakitKit
import SwiftUI
import UserNotifications

/// UI testleri için yalnızca Debug derlemelerinde bulunan yardımcılar (#25).
enum UITestSupport {
    static let resetArgument = "-uiTestReset"
    /// `SettingsStore` içindeki kalıcı ayar anahtarı.
    private static let settingsKey = "vakit.settings.v1"

    static var isActive: Bool {
        ProcessInfo.processInfo.arguments.contains(resetArgument)
    }

    static var isRemoteOffline: Bool {
        ProcessInfo.processInfo.arguments.contains("-uiTestRemoteOffline")
    }

    static var stubsRemoteConfig: Bool {
        isRemoteOffline || bootstrapPreview != nil || ProcessInfo.processInfo.environment["VAKIT_UI_TEST_REMOTE_FIXTURE"] != nil
    }

    enum BootstrapPreview: String {
        case loading, offline, error

        func makeState() -> RemoteBootstrapState {
            var state = RemoteBootstrapState(cacheReady: false)
            switch self {
            case .loading:
                state.updateProgress(.init(completed: 5, total: 8))
            case .offline:
                state.finish(cacheReady: false, isOffline: true)
            case .error:
                for _ in 0..<5 { state.finish(cacheReady: false, isOffline: false) }
            }
            return state
        }
    }

    static let bootstrapPreview: BootstrapPreview? = {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-uiTestBootstrapState"), args.indices.contains(index + 1) else { return nil }
        return BootstrapPreview(rawValue: args[index + 1])
    }()

    static let remoteFixture: EffectiveRemoteConfig? = {
        guard !isRemoteOffline,
              let fixture = ProcessInfo.processInfo.environment["VAKIT_UI_TEST_REMOTE_FIXTURE"],
              var bundles = try? JSONDecoder().decode([String: Data].self, from: Data(fixture.utf8))
        else { return nil }
        if GreetingsFixture.isEnabled {
            bundles[BundleKind.greetings.rawValue] = GreetingsFixture.seedBundle()
        }

        let values = Dictionary(uniqueKeysWithValues: BundleKind.allCases.compactMap { kind in
            bundles[kind.rawValue].map { (kind, RemoteValues.Value(data: $0, source: .fixture)) }
        })
        return EffectiveRemoteConfig(values: RemoteValues(values: values))
    }()

    /// `-uiTestNow 2027-02-15T12:00:00+03:00` verildiyse gerçek saatle enjekte edilen an arasındaki fark (RM-T41).
    /// Saat akmaya devam eder; yalnızca başlangıç noktası kaydırılır.
    static let clockOffset: TimeInterval? = {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-uiTestNow"), args.indices.contains(index + 1),
              let injected = ISO8601DateFormatter().date(from: args[index + 1])
        else { return nil }
        return injected.timeIntervalSinceNow
    }()

    /// `-uiTestCity <ad>` verildiyse onboarding atlanır ve bu şehir seçilir (RM-T41).
    static var injectedCityName: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-uiTestCity"), args.indices.contains(index + 1) else { return nil }
        return args[index + 1]
    }

    /// `-uiTestReset` verildiyse UserDefaults ve app group ayarlarını temizler; testler her açılışta sıfırdan başlar.
    static func resetIfRequested() {
        guard isActive else { return }
        if let bundleID = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: bundleID)
        }
        if let groupDefaults = UserDefaults(suiteName: SettingsStore.appGroup) {
            groupDefaults.removePersistentDomain(forName: SettingsStore.appGroup)
            // Ad hoc imzalı simülatör derlemelerinde alan silme her zaman yansımayabilir; ayar anahtarını ayrıca sil.
            groupDefaults.removeObject(forKey: settingsKey)
            groupDefaults.removeObject(forKey: SettingsStore.appearanceKey)
            groupDefaults.removeObject(forKey: TrackingStore.key)
            groupDefaults.removeObject(forKey: FastingStore.key)
            groupDefaults.removeObject(forKey: HatimStore.key)
            groupDefaults.removeObject(forKey: HatimGroupStore.key)
            groupDefaults.synchronize()
        }
        UserDefaults.standard.removeObject(forKey: settingsKey)
        UserDefaults.standard.removeObject(forKey: SettingsStore.appearanceKey)
        UserDefaults.standard.removeObject(forKey: TrackingStore.key)
        UserDefaults.standard.removeObject(forKey: FastingStore.key)
        UserDefaults.standard.removeObject(forKey: HatimStore.key)
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()

        if let cityName = injectedCityName, let city = remoteFixture?.cities?.items.first(where: { $0.name == cityName }) {
            let store = SettingsStore()
            var settings = store.load()
            settings.location = city.savedLocation
            settings.onboardingCompleted = true
            store.save(settings)
        }
    }

    /// Görünmez erişilebilirlik öğesi: yeniden planlama sayısını, planlanan bildirim adedini ve boşta/meşgul durumunu UI testlerine açar.
    struct RescheduleProbe: View {
        let model: AppModel

        var body: some View {
            let state = model.activeOrPendingRescheduleCount == 0 ? "idle" : "busy"
            Color.clear
                .frame(width: 1, height: 1)
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel(Text(verbatim: "reschedule-probe"))
                .accessibilityValue(Text(verbatim: "\(model.rescheduleCount)|\(model.plannedNotificationsCount)|\(state)"))
                .accessibilityIdentifier("uitest.rescheduleProbe")
        }
    }
}
#endif
