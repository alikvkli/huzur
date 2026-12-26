import VakitKit
import SwiftUI

enum MainTab: String {
    case times, greetings, dhikr, settings
}

struct MainTabsView: View {
    let model: AppModel
    @Binding var selectedTab: MainTab
    @Binding var showingReligiousDays: Bool
    @Binding var showingFasting: Bool
    @Binding var showingHatim: Bool

    @State private var tour = FeatureTour()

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
            guard selectedTab == .times, !showingReligiousDays, !showingFasting, !showingHatim else { return }
            tour.start(model: model)
        }
        .onChange(of: selectedTab) { _, tab in
            if let step = tour.current, tab != step.tab { tour.advance(skip: true) }
        }
        .onChange(of: showingReligiousDays) { _, showing in
            if showing { tour.advance(skip: true) }
        }
        .onChange(of: showingFasting) { _, showing in
            if showing { tour.advance(skip: true) }
        }
        .onChange(of: showingHatim) { _, showing in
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
                    showingReligiousDays: $showingReligiousDays,
                    showingFasting: $showingFasting,
                    showingHatim: $showingHatim
                ) { category in
                    model.pendingGreetingCategory = category
                    selectedTab = .greetings
                }
            }
            .accessibilityIdentifier("tab.times")

            if visibleTabs.contains(.greetings) {
                Tab(PanelText.string("Keşfet"), systemImage: "rectangle.stack", value: .greetings) {
                    GreetingsView(model: model)
                }
                .accessibilityIdentifier("tab.greetings")
            }

            if visibleTabs.contains(.dhikr) {
                Tab(PanelText.string("Zikirmatik"), image: "tesbih", value: .dhikr) {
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
