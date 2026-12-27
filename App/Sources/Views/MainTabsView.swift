import VakitKit
import SwiftUI

enum MainTab: String {
    case times
    /// Ham değer, Zikirmatik sekmesinde kalmış kayıtlı seçimi İbadet'e taşır (IB-FR-003).
    case worship = "dhikr"
    case greetings, settings
}

struct MainTabsView: View {
    let model: AppModel
    @Binding var selectedTab: MainTab
    @Binding var showingReligiousDays: Bool
    @Binding var worshipPath: [WorshipRoute]

    @State private var tour = FeatureTour()

    private var visibleTabs: [MainTab] {
        var tabs: [MainTab] = [.times]
        if !model.worshipSections.isEmpty { tabs.append(.worship) }
        if model.remote.flags.greetings { tabs.append(.greetings) }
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
        .environment(tour)
        .allowsHitTesting(tour.current == nil)
        .accessibilityHidden(tour.current != nil)
        .overlay {
            if let step = tour.current {
                FeatureTourOverlay(tour: tour, step: step) { skip in
                    tour.advance(skip: skip)
                    selectedTab = tour.current?.tab ?? .times
                }
            }
        }
        .onAppear {
            guard model.showFeatureTour else { return }
            model.showFeatureTour = false
            guard selectedTab == .times, !showingReligiousDays, worshipPath.isEmpty else { return }
            tour.start(model: model)
        }
        .onChange(of: selectedTab) { _, tab in
            if let step = tour.current, tab != step.tab { tour.advance(skip: true) }
        }
        .onChange(of: showingReligiousDays) { _, showing in
            if showing { tour.advance(skip: true) }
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

            if visibleTabs.contains(.worship) {
                Tab(PanelText.string("İbadet"), systemImage: "checkmark.circle", value: .worship) {
                    WorshipView(model: model, path: $worshipPath)
                }
                .accessibilityIdentifier("tab.worship")
            }

            if visibleTabs.contains(.greetings) {
                Tab(PanelText.string("Keşfet"), systemImage: "rectangle.stack", value: .greetings) {
                    GreetingsView(model: model)
                }
                .accessibilityIdentifier("tab.greetings")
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
