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
    @State private var externalOpenCount = 0
    @State private var pendingReligiousDaysOpen = false
    @State private var worshipPath: [WorshipRoute] = []
    /// Bildirim ya da widget'tan gelen, sekmeler hazır olunca açılacak ekran (IB-FR-021).
    @State private var pendingWorshipRoute: WorshipRoute?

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
                    worshipPath: $worshipPath
                )
            } else {
                OnboardingView(model: model)
            }
        }
        .preferredColorScheme(preferredColorScheme)
        .environment(\.externalOpenCount, externalOpenCount)
        .onOpenURL { url in
            guard let link = AppDeepLink(url: url) else { return }
            externalOpenCount += 1
            if link == .dhikr {
                openWorship(.dhikr)
            } else {
                pendingWorshipRoute = nil
                selectedTab = .times
            }
        }
        .onChange(of: notificationOpen, initial: true) { _, event in
            if event != nil { externalOpenCount += 1 }
            switch event {
            case .times:
                pendingWorshipRoute = nil
                pendingReligiousDaysOpen = false
                showingReligiousDays = false
                selectedTab = .times
            case .religiousDays:
                pendingWorshipRoute = nil
                pendingReligiousDaysOpen = true
                openPendingReligiousDays()
            case .fasting:
                openWorship(.fasting)
            case .hatim:
                openWorship(.hatim)
            case nil:
                break
            }
        }
        .onChange(of: tabsAreReady) { _, _ in
            openPendingReligiousDays()
            openPendingWorship()
        }
        .onChange(of: model.remote.flags.religiousDays) { _, enabled in
            if !enabled { showingReligiousDays = false }
        }
        .onChange(of: model.worshipSections) { _, available in
            worshipPath.removeAll { !available.contains($0) }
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

    private func openWorship(_ route: WorshipRoute) {
        pendingReligiousDaysOpen = false
        showingReligiousDays = false
        pendingWorshipRoute = route
        openPendingWorship()
    }

    /// Özellik kapalıysa İbadet kökü, sekme de yoksa Vakitler açılır (AC-7).
    private func openPendingWorship() {
        guard let route = pendingWorshipRoute, tabsAreReady else { return }
        pendingWorshipRoute = nil
        let available = model.worshipSections
        selectedTab = available.isEmpty ? .times : .worship
        worshipPath = available.contains(route) ? [route] : []
    }
}
