import AppIntents
import VakitKit
import WidgetKit

struct IncrementDhikrIntent: AppIntent {
    static let title: LocalizedStringResource = "Say"
    static let openAppWhenRun = false
    static let isDiscoverable = false
    static let widgetKind = "DhikrWidget"

    @MainActor
    func perform() async throws -> some IntentResult {
        let remote = EffectiveRemoteConfig.loadShared()
        guard remote.isReady, remote.flags.widgets, remote.flags.dhikr else { return .result() }

        let event = DhikrStore().mutate { $0.updateSelected { $0.increment() } }
        if event != nil {
            WidgetCenter.shared.reloadTimelines(ofKind: Self.widgetKind)
        }
        return .result()
    }
}
