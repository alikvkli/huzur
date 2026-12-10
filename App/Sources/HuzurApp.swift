import SwiftUI
import UIKit

@main
struct HuzurApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @UIApplicationDelegateAdaptor(NotificationOpenDelegate.self) private var notificationDelegate
    @State private var model: AppModel

    init() {
        #if DEBUG
        UITestSupport.resetIfRequested()
        // #27: yalnızca izin vermek için başlatılır (HuzurUITests/NotificationPermissionGrantTests).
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
            RootContentView(model: model, prayerNotificationOpen: notificationDelegate.prayerNotificationOpen)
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
    let prayerNotificationOpen: UUID?
    @SceneStorage("main.selectedTab") private var selectedTab: MainTab = .times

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
                if model.needsOnboarding {
                    OnboardingView(model: model)
                } else {
                    MainTabsView(model: model, selectedTab: $selectedTab)
                }
            case .loading, .waitingForNetwork, .serverError:
                RemoteBootstrapView(state: model.bootstrap, retry: model.retryBootstrap)
            }
        }
        .onOpenURL { url in
            guard let link = AppDeepLink(url: url) else { return }
            selectedTab = link == .dhikr ? .dhikr : .times
        }
        .onChange(of: prayerNotificationOpen, initial: true) { _, event in
            if event != nil {
                selectedTab = .times
            }
        }
        #if DEBUG
        .overlay(alignment: .topLeading) {
            if UITestSupport.isActive {
                UITestSupport.RescheduleProbe(model: model)
            }
        }
        #endif
    }
}
