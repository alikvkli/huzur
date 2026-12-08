#if DEBUG
import Foundation
import HuzurKit
import SwiftUI
import UserNotifications

/// UI testleri için yalnızca Debug derlemelerinde bulunan yardımcılar (#25).
enum UITestSupport {
    static let resetArgument = "-uiTestReset"
    /// `SettingsStore` içindeki kalıcı ayar anahtarı.
    private static let settingsKey = "huzur.settings.v1"

    static var isActive: Bool {
        ProcessInfo.processInfo.arguments.contains(resetArgument)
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
            groupDefaults.synchronize()
        }
        UserDefaults.standard.removeObject(forKey: settingsKey)
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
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
