import VakitKit
import SwiftUI

enum MainTab: String {
    case times, greetings, dhikr, settings
}

struct MainTabsView: View {
    let model: AppModel
    @Binding var selectedTab: MainTab
    @Binding var showingReligiousDays: Bool

    private var visibleTabs: [MainTab] {
        var tabs: [MainTab] = [.times]
        if model.remote.flags.greetings { tabs.append(.greetings) }
        if model.remote.flags.dhikr { tabs.append(.dhikr) }
        tabs.append(.settings)
        return tabs
    }

    private var visibleSelection: MainTab {
        visibleTabs.contains(selectedTab) ? selectedTab : .times
    }

    var body: some View {
        Group {
            if #available(iOS 26, *) {
                tabs.tabBarMinimizeBehavior(.never)
            } else {
                tabs
            }
        }
        .onChange(of: selectedTab != visibleSelection, initial: true) { _, selectionIsHidden in
            if selectionIsHidden {
                selectedTab = .times
            }
        }
    }

    private var tabs: some View {
        TabView(selection: Binding(get: { visibleSelection }, set: { selectedTab = $0 })) {
            Tab(PanelText.string("Vakitler"), systemImage: "clock", value: .times) {
                HomeView(
                    model: model,
                    isSelected: visibleSelection == .times,
                    showingReligiousDays: $showingReligiousDays
                ) { category in
                    model.pendingGreetingCategory = category
                    selectedTab = .greetings
                }
            }
            .accessibilityIdentifier("tab.times")

            if visibleTabs.contains(.greetings) {
                Tab(PanelText.string("Keşfet"), systemImage: "safari", value: .greetings) {
                    GreetingsView(model: model)
                }
                .accessibilityIdentifier("tab.greetings")
            }

            if visibleTabs.contains(.dhikr) {
                Tab(PanelText.string("Zikirmatik"), systemImage: "circle.dotted", value: .dhikr) {
                    NavigationStack {
                        DhikrCounterView(model: model)
                    }
                }
                .accessibilityIdentifier("tab.dhikr")
            }

            Tab(PanelText.string("Ayarlar"), systemImage: "gearshape", value: .settings) {
                NavigationStack {
                    SettingsView(model: model)
                }
                .toggleStyle(SettingsToggleStyle())
            }
            .accessibilityIdentifier("tab.settings")
        }
        // Sekme çubuğu her ekranın koyu/açık atmosferini izler (toolbarColorScheme .tabBar);
        // seçili öğe o görünümde çözülen birincil renkle her zaman okunur kalır.
        .tint(Color.primary)
    }
}
