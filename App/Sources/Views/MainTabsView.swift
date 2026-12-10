import HuzurKit
import SwiftUI

enum MainTab: String {
    case times, greetings, dhikr
}

struct MainTabsView: View {
    let model: AppModel
    @Binding var selectedTab: MainTab

    private var visibleTabs: [MainTab] {
        var tabs: [MainTab] = [.times]
        if model.remote.flags.greetings { tabs.append(.greetings) }
        if model.remote.flags.dhikr { tabs.append(.dhikr) }
        return tabs
    }

    private var visibleSelection: MainTab {
        visibleTabs.contains(selectedTab) ? selectedTab : .times
    }

    var body: some View {
        Group {
            if #available(iOS 26, *) {
                tabs.tabBarMinimizeBehavior(visibleSelection == .greetings ? .never : .onScrollDown)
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
                HomeView(model: model) { category in
                    model.pendingGreetingCategory = category
                    selectedTab = .greetings
                }
                    .toolbarVisibility(visibleTabs.count == 1 ? .hidden : .automatic, for: .tabBar)
            }
            .accessibilityIdentifier("tab.times")

            if visibleTabs.contains(.greetings) {
                Tab(PanelText.string("Tebrikler"), systemImage: "photo.stack", value: .greetings) {
                    NavigationStack {
                        Text(PanelText.string("Tebrikler yakında"))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .navigationTitle(PanelText.string("Tebrikler"))
                            .navigationBarTitleDisplayMode(.inline)
                    }
                }
                .accessibilityIdentifier("tab.greetings")
            }

            if visibleTabs.contains(.dhikr) {
                Tab(PanelText.string("Zikirmatik"), systemImage: "circle.dotted", value: .dhikr) {
                    // Mevcut sayacın Geri eylemi bu sekmenin gezinme yığınını kapatır.
                    NavigationStack(path: Binding(
                        get: { visibleSelection == .dhikr ? [MainTab.dhikr] : [] },
                        set: { path in
                            if path.isEmpty && visibleSelection == .dhikr {
                                selectedTab = .times
                            }
                        }
                    )) {
                        Color.clear
                            .navigationDestination(for: MainTab.self) { _ in
                                DhikrCounterView(model: model)
                                    .toolbar(.hidden, for: .navigationBar)
                            }
                    }
                }
                .accessibilityIdentifier("tab.dhikr")
            }
        }
    }
}
