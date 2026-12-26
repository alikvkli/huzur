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
                .background { SessionRecordingAnchor().accessibilityHidden(true) }
                .task {
                    await model.handleForeground()
                    SessionRecording.refresh()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        Task {
                            // Yerel plan önce; uzak tur her açılışta, başarısızlıkta geri çekilmeyle (RC-FR-060, 064).
                            await model.handleForeground()
                            SessionRecording.refresh()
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
    @State private var showingFasting = false
    @State private var pendingFastingOpen = false
    @State private var showingHatim = false
    @State private var pendingHatimOpen = false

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
            // Yapılandırma hazır değilken de onboarding görünür; yükleme ve hata durumu orada gösterilir.
            if model.bootstrap.phase == .ready && !model.needsOnboarding {
                MainTabsView(
                    model: model,
                    selectedTab: $selectedTab,
                    showingReligiousDays: $showingReligiousDays,
                    showingFasting: $showingFasting,
                    showingHatim: $showingHatim
                )
            } else {
                OnboardingView(model: model)
            }
        }
        .preferredColorScheme(preferredColorScheme)
        .onOpenURL { url in
            guard let link = AppDeepLink(url: url) else { return }
            selectedTab = link == .dhikr ? .dhikr : .times
        }
        .onChange(of: notificationOpen, initial: true) { _, event in
            switch event {
            case .times:
                pendingReligiousDaysOpen = false
                showingReligiousDays = false
                pendingFastingOpen = false
                showingFasting = false
                pendingHatimOpen = false
                showingHatim = false
                selectedTab = .times
            case .religiousDays:
                pendingFastingOpen = false
                showingFasting = false
                pendingHatimOpen = false
                showingHatim = false
                pendingReligiousDaysOpen = true
                openPendingReligiousDays()
            case .fasting:
                pendingHatimOpen = false
                showingHatim = false
                pendingReligiousDaysOpen = false
                showingReligiousDays = false
                pendingFastingOpen = true
                openPendingFasting()
            case .hatim:
                pendingFastingOpen = false
                showingFasting = false
                pendingReligiousDaysOpen = false
                showingReligiousDays = false
                pendingHatimOpen = true
                openPendingHatim()
            case nil:
                break
            }
        }
        .onChange(of: tabsAreReady) { _, _ in
            openPendingReligiousDays()
            openPendingFasting()
            openPendingHatim()
        }
        .onChange(of: model.remote.flags.religiousDays) { _, enabled in
            if !enabled { showingReligiousDays = false }
        }
        .onChange(of: model.isFastingAvailable) { _, available in
            if !available { showingFasting = false }
        }
        .onChange(of: model.isHatimAvailable) { _, available in
            if !available { showingHatim = false }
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

    private func openPendingFasting() {
        guard pendingFastingOpen, tabsAreReady else { return }
        pendingFastingOpen = false
        selectedTab = .times
        guard model.isFastingAvailable else { return }
        showingFasting = true
    }

    private func openPendingHatim() {
        guard pendingHatimOpen, tabsAreReady else { return }
        pendingHatimOpen = false
        selectedTab = .times
        guard model.isHatimAvailable else { return }
        showingHatim = true
    }
}
