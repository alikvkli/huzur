import HuzurKit
import SwiftUI
import UIKit

struct DhikrCounterView: View {
    let model: AppModel

    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.scenePhase) private var scenePhase
    @ScaledMetric(relativeTo: .largeTitle) private var countSize: CGFloat = 112
    @State private var showingList = false
    @State private var showingEditor = false
    @State private var needsWidgetReload = false
    @State private var confirmingReset = false
    @State private var isOnScreen = false
    @State private var previousIdleTimerSetting: Bool?

    private var currentPrayer: Prayer? { model.currentPrayer?.prayer }

    private var hasLocation: Bool {
        model.settings.location != nil && model.todayTimes != nil && model.nextPrayer != nil
    }

    private var atmosphere: Atmosphere {
        guard hasLocation else { return .onboarding }
        return .forPrayer(currentPrayer, colorScheme: systemColorScheme)
    }

    private var effectiveColorScheme: ColorScheme {
        guard hasLocation, systemColorScheme == .light else { return .dark }
        switch currentPrayer ?? .yatsi {
        case .imsak, .aksam, .yatsi: return .dark
        case .gunes, .ogle, .ikindi: return .light
        }
    }

    private var isCounterVisible: Bool {
        isOnScreen && scenePhase == .active && !showingList && !showingEditor
    }

    var body: some View {
        Group {
            if isPresented {
                // The existing Home entry presents the counter directly as a full-screen cover.
                NavigationStack { counter }
            } else {
                counter
            }
        }
        .environment(\.colorScheme, effectiveColorScheme)
    }

    private var counter: some View {
        Group {
            if let dhikr = model.dhikr.selected {
                ViewThatFits(in: .vertical) {
                    counterLayout(dhikr)
                    ScrollView { counterLayout(dhikr) }
                }
            } else {
                Button(PanelText.string("Yeni zikir ekle")) { showingEditor = true }
                    .font(HuzurFont.rowName)
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .foregroundStyle(atmosphere.ink)
        .tint(atmosphere.ink)
        .atmosphereBackground(atmosphere)
        .navigationTitle(isPresented ? PanelText.string("Zikirmatik") : "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(effectiveColorScheme, for: .navigationBar)
        .toolbar {
            if isPresented {
                ToolbarItem(placement: .cancellationAction) {
                    Button(PanelText.string("Kapat")) { dismiss() }
                }
            } else if #available(iOS 26.0, *) {
                titleItem.sharedBackgroundVisibility(.hidden)
            } else {
                titleItem
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingList = true
                } label: {
                    Label(PanelText.string("Zikirlerim"), systemImage: "list.bullet")
                        .labelStyle(.iconOnly)
                }
            }
        }
        .sheet(isPresented: $showingList) {
            NavigationStack { DhikrListView(model: model, atmosphere: atmosphere) }
                .environment(\.colorScheme, effectiveColorScheme)
        }
        .sheet(isPresented: $showingEditor) {
            NavigationStack { DhikrEditView(model: model, atmosphere: atmosphere) }
                .environment(\.colorScheme, effectiveColorScheme)
        }
        .alert(PanelText.string("Zikir sıfırlansın mı?"), isPresented: $confirmingReset) {
            Button(PanelText.string("Sıfırla"), role: .destructive) {
                model.updateDhikr(reloadWidget: false) { $0.updateSelected { $0.reset() } }
                needsWidgetReload = true
            }
            Button(PanelText.string("Vazgeç"), role: .cancel) {}
        }
        .onAppear { isOnScreen = true }
        .onChange(of: isCounterVisible, initial: true) { _, visible in
            if visible {
                if previousIdleTimerSetting == nil {
                    previousIdleTimerSetting = UIApplication.shared.isIdleTimerDisabled
                    UIApplication.shared.isIdleTimerDisabled = true
                }
            } else {
                counterDidHide()
            }
        }
        .onDisappear {
            isOnScreen = false
            counterDidHide()
        }
        .task(id: isOnScreen && scenePhase == .active) {
            guard isOnScreen, scenePhase == .active else { return }
            while !Task.isCancelled {
                model.refreshDerivedState()
                try? await Task.sleep(for: .seconds(20))
            }
        }
    }

    private var titleItem: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Text(PanelText.string("Zikirmatik"))
                .font(HuzurFont.heroName)
                .foregroundStyle(atmosphere.ink)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private func counterLayout(_ dhikr: Dhikr) -> some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text(PanelText.string("Zikir"))
                    .font(HuzurFont.sectionLabel)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .accessibilityHidden(true)

                Button {
                    showingList = true
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(dhikr.name)
                            .font(HuzurFont.heroName)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Image(systemName: "chevron.down")
                            .font(HuzurFont.heroLabel)
                            .foregroundStyle(atmosphere.inkSecondary)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isHeader)
                .accessibilityHint(PanelText.string("Zikri değiştir"))

                Text(dhikr.count, format: .number)
                    .font(HuzurFont.heroClock(size: countSize))
                    .lineLimit(1)
                    .minimumScaleFactor(0.1)
                    .accessibilityHidden(true)

                progress(for: dhikr)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 12)

            Rectangle()
                .fill(atmosphere.separator)
                .frame(height: 1)
                .accessibilityHidden(true)

            Button(action: increment) {
                Text(PanelText.string("Saymak için dokunun"))
                    .font(HuzurFont.rowName)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .padding(.horizontal, 24)
                    .frame(maxWidth: .infinity, minHeight: 120, maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(PanelText.string("Say"))
            .accessibilityValue(countAccessibilityValue(dhikr))
            .accessibilityIdentifier("dhikr.count")

            Rectangle()
                .fill(atmosphere.separator)
                .frame(height: 1)
                .accessibilityHidden(true)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { controls(for: dhikr, singleLine: true) }
                    .frame(maxWidth: .infinity)
                VStack(spacing: 0) { controls(for: dhikr, singleLine: false) }
            }
            .font(HuzurFont.rowName)
            .foregroundStyle(atmosphere.inkSecondary)
            .buttonStyle(.plain)
            .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func progress(for dhikr: Dhikr) -> some View {
        if let target = dhikr.target, target > 0 {
            let completedRound = dhikr.count == 0 && dhikr.rounds > 0
            let progress = completedRound ? 1 : min(1, Double(dhikr.count) / Double(target))
            let remaining = max(0, target - dhikr.count)
            let status = completedRound
                ? PanelText.string("Hedefe ulaşıldı")
                : PanelText.string("Hedef \(target) · \(remaining) kaldı", arguments: [.integer(target), .integer(remaining)])

            ProgressView(value: progress)
                .tint(atmosphere.accent)
            Text(dhikr.rounds > 0
                ? PanelText.string("\(status) · \(dhikr.rounds) tur tamamlandı", arguments: [.text(status), .integer(dhikr.rounds)])
                : status)
                .font(HuzurFont.rowTime)
                .foregroundStyle(atmosphere.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Text(PanelText.string("Hedefsiz sayım"))
                .font(HuzurFont.rowTime)
                .foregroundStyle(atmosphere.inkSecondary)
        }
    }

    @ViewBuilder
    private func controls(for dhikr: Dhikr, singleLine: Bool) -> some View {
        Button {
            model.updateDhikr(reloadWidget: false) { $0.updateSelected { $0.decrement() } }
            needsWidgetReload = true
        } label: {
            Text(PanelText.string("Bir azalt"))
                .fixedSize(horizontal: singleLine, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 48)
                .contentShape(Rectangle())
        }
        .disabled(dhikr.count == 0)
        .opacity(dhikr.count == 0 ? 0.5 : 1)

        let hapticsEnabled = model.dhikr.hapticsEnabled
        let hapticsStatus = hapticsEnabled ? PanelText.string("Açık") : PanelText.string("Kapalı")
        Button {
            model.updateDhikr(reloadWidget: false) { $0.hapticsEnabled.toggle() }
        } label: {
            Text(PanelText.string("Titreşim: \(hapticsStatus)", arguments: [.text(hapticsStatus)]))
                .fixedSize(horizontal: singleLine, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 48)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(PanelText.string("Titreşim"))
        .accessibilityValue(hapticsStatus)

        Button {
            confirmingReset = true
        } label: {
            Text(PanelText.string("Sıfırla"))
                .fixedSize(horizontal: singleLine, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 48)
                .contentShape(Rectangle())
        }
        .disabled(dhikr.count == 0 && dhikr.rounds == 0)
        .opacity(dhikr.count == 0 && dhikr.rounds == 0 ? 0.5 : 1)
    }

    private func increment() {
        let event = model.updateDhikr(reloadWidget: false) { $0.updateSelected { $0.increment() } }
        guard let event else { return }
        needsWidgetReload = true
        if model.dhikr.hapticsEnabled {
            switch event {
            case .counted: UIImpactFeedbackGenerator(style: .light).impactOccurred()
            case .targetReached: UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        }
        if event == .targetReached, UIAccessibility.isVoiceOverRunning {
            AccessibilityNotification.Announcement(PanelText.string("Hedefe ulaşıldı")).post()
        }
    }

    private func countAccessibilityValue(_ dhikr: Dhikr) -> Text {
        if let target = dhikr.target {
            Text(PanelText.string("Sayım \(dhikr.count), hedef \(target), tamamlanan tur \(dhikr.rounds)", arguments: [.integer(dhikr.count), .integer(target), .integer(dhikr.rounds)]))
        } else {
            Text(PanelText.string("Sayım \(dhikr.count)", arguments: [.integer(dhikr.count)]))
        }
    }

    private func counterDidHide() {
        if let previousIdleTimerSetting {
            UIApplication.shared.isIdleTimerDisabled = previousIdleTimerSetting
            self.previousIdleTimerSetting = nil
        }
        if needsWidgetReload {
            model.reloadDhikrWidget()
            needsWidgetReload = false
        }
    }
}
