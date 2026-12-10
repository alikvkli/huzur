import Foundation
import VakitKit

/// Vakit başına "Alarm olarak çal" tercihi. Uygulama grubunda saklanır; arka plan yenilemesi de okur. (AK-FR-002)
enum AlarmPreferences {
    private static let key = "vakit.alarmPrayers"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: "group.com.cloudkit.vakit.app") ?? .standard
    }

    static func load() -> Set<Prayer> {
        let raw = defaults.stringArray(forKey: key) ?? []
        return Set(raw.compactMap(Prayer.init(rawValue:)))
    }

    static func save(_ prayers: Set<Prayer>) {
        defaults.set(prayers.map(\.rawValue).sorted(), forKey: key)
    }
}
