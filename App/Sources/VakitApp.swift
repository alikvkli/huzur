import SwiftUI
import UIKit

@main
struct VakitApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @UIApplicationDelegateAdaptor(NotificationOpenDelegate.self) private var notificationDelegate
    @State private var model: AppModel

    init() {
        #if DEBUG
        UITestSupport.resetIfRequested()
        // #27: yalnızca izin vermek için başlatılır (VakitUITests/NotificationPermissionGrantTests).
        if ProcessInfo.processInfo.arguments.contains("-uiTestRequestNotifications") {
            Task { _ = await NotificationScheduler.shared.requestAuthorization() }
        }
        #endif
        _model = State(initialValue: AppModel())
        BackgroundRefresh.register {
            await BackgroundRefresh.performHeadlessRefresh()
        }
    }

    var body: some Scene {
        WindowGroup {
            RootContentView(model: model, notificationOpen: notificationDelegate.notificationOpen)
                .task {
                    await model.handleForeground()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        Task {
                            // Yerel plan önce; uzak tur her açılışta, başarısızlıkta geri çekilmeyle (RC-FR-060, 064).
                            await model.handleForeground()
                        }
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
                    Task {
                        await model.reschedule()
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                    Task {
                        await model.reschedule()
                    }
                }
        }
    }
}

private struct RootContentView: View {
    let model: AppModel
    let notificationOpen: NotificationOpenDelegate.Destination?
    @SceneStorage("main.selectedTab") private var selectedTab: MainTab = .times
    @State private var showingReligiousDays = false
    @State private var pendingReligiousDaysOpen = false

    private var tabsAreReady: Bool {
        model.bootstrap.phase == .ready && !model.needsOnboarding
    }

    private var preferredColorScheme: ColorScheme? {
        switch model.appearance {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var body: some View {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-widgetGallery") {
            WidgetGalleryView()
        } else {
            content
        }
        #else
        content
        #endif
    }

    @ViewBuilder
    private var content: some View {
        Group {
            switch model.bootstrap.phase {
            case .ready:
                Group {
                    if model.needsOnboarding {
                        OnboardingView(model: model)
                    } else {
                        MainTabsView(model: model, selectedTab: $selectedTab, showingReligiousDays: $showingReligiousDays)
                    }
                }
                .preferredColorScheme(preferredColorScheme)
            case .loading, .waitingForNetwork, .serverError:
                RemoteBootstrapView(state: model.bootstrap, retry: model.retryBootstrap)
            }
        }
        .onOpenURL { url in
            guard let link = AppDeepLink(url: url) else { return }
            selectedTab = link == .dhikr ? .dhikr : .times
        }
        .onChange(of: notificationOpen, initial: true) { _, event in
            switch event {
            case .times:
                pendingReligiousDaysOpen = false
                showingReligiousDays = false
                selectedTab = .times
            case .religiousDays:
                pendingReligiousDaysOpen = true
                openPendingReligiousDays()
            case nil:
                break
            }
        }
        .onChange(of: tabsAreReady) { _, _ in openPendingReligiousDays() }
        .onChange(of: model.remote.flags.religiousDays) { _, enabled in
            if !enabled { showingReligiousDays = false }
        }
        #if DEBUG
        .overlay(alignment: .topLeading) {
            if UITestSupport.isActive {
                UITestSupport.RescheduleProbe(model: model)
            }
        }
        #endif
    }

    private func openPendingReligiousDays() {
        guard pendingReligiousDaysOpen, tabsAreReady else { return }
        pendingReligiousDaysOpen = false
        guard model.remote.flags.religiousDays else { return }
        selectedTab = .times
        showingReligiousDays = true
    }
}
