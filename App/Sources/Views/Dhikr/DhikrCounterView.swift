import VakitKit
import SwiftUI
import UIKit

struct DhikrCounterView: View {
    let model: AppModel

    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.scenePhase) private var scenePhase
    @ScaledMetric(relativeTo: .largeTitle) private var countSize: CGFloat = 112
    private let tapSize: CGFloat = 168
    @State private var showingHistory = false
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
        isOnScreen && scenePhase == .active && !showingHistory && !showingList && !showingEditor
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
        .replayScreen("/dhikr")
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
                    .font(VakitFont.rowName)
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
        .toolbarColorScheme(effectiveColorScheme, for: .tabBar)
        .toolbar {
            if isPresented {
                ToolbarItem(placement: .cancellationAction) {
                    Button(PanelText.string("Kapat")) { dismiss() }
                }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Geçmiş") { showingHistory = true }
                Button {
                    showingList = true
                } label: {
                    Label(PanelText.string("Zikirlerim"), systemImage: "list.bullet")
                        .labelStyle(.iconOnly)
                }
            }
        }
        .sheet(isPresented: $showingHistory) {
            NavigationStack { DhikrHistoryView(store: model.dhikrHistoryStore) }
                .environment(\.colorScheme, systemColorScheme)
                .tint(Color.accentColor)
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

    private func counterLayout(_ dhikr: Dhikr) -> some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text(PanelText.string("Zikir"))
                    .font(VakitFont.sectionLabel)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .accessibilityHidden(true)

                Button {
                    showingList = true
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(dhikr.name)
                            .font(VakitFont.heroName)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .replayMasked()
                        Image(systemName: "chevron.down")
                            .font(VakitFont.heroLabel)
                            .foregroundStyle(atmosphere.inkSecondary)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .tourTarget(.dhikrPicker)
                .accessibilityAddTraits(.isHeader)
                .accessibilityHint(PanelText.string("Zikri değiştir"))

                Text(dhikr.count, format: .number)
                    .font(VakitFont.heroClock(size: countSize))
                    .lineLimit(1)
                    .minimumScaleFactor(0.1)
                    .accessibilityHidden(true)
                    .replayMasked()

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
                VStack(spacing: 14) {
                    ZStack {
                        Circle().fill(atmosphere.accent.opacity(0.16))
                        Circle().strokeBorder(atmosphere.accent.opacity(0.6), lineWidth: 2)
                        Image(systemName: "hand.tap.fill")
                            .font(.system(size: tapSize * 0.22))
                            .foregroundStyle(atmosphere.accent)
                    }
                    .frame(width: tapSize, height: tapSize)
                    .tourTarget(.dhikr)
                    Text(PanelText.string("Saymak için dokunun"))
                        .font(VakitFont.rowTime)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(atmosphere.inkSecondary)
                }
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, minHeight: 120, maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(DhikrTapButtonStyle())
            .accessibilityLabel(PanelText.string("Say"))
            .accessibilityValue(countAccessibilityValue(dhikr))
            .accessibilityIdentifier("dhikr.count")

            Rectangle()
                .fill(atmosphere.separator)
                .frame(height: 1)
                .accessibilityHidden(true)

            HStack(spacing: 28) { controls(for: dhikr) }
                .font(.title3)
                .foregroundStyle(atmosphere.ink)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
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
                .replayMasked()
                .tint(atmosphere.accent)
            Text(dhikr.rounds > 0
                ? PanelText.string("\(status) · \(dhikr.rounds) tur tamamlandı", arguments: [.text(status), .integer(dhikr.rounds)])
                : status)
                .font(VakitFont.rowTime)
                .foregroundStyle(atmosphere.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .replayMasked()
        } else {
            Text(PanelText.string("Hedefsiz sayım"))
                .font(VakitFont.rowTime)
                .foregroundStyle(atmosphere.inkSecondary)
        }
    }

    @ViewBuilder
    private func controls(for dhikr: Dhikr) -> some View {
        controlButton("minus", label: PanelText.string("Bir azalt")) {
            model.updateDhikr(reloadWidget: false) { $0.updateSelected { $0.decrement() } }
            needsWidgetReload = true
        }
        .disabled(dhikr.count == 0)
        .opacity(dhikr.count == 0 ? 0.4 : 1)

        let hapticsEnabled = model.dhikr.hapticsEnabled
        controlButton(hapticsEnabled ? "iphone.radiowaves.left.and.right" : "iphone.slash",
                      label: PanelText.string("Titreşim")) {
            model.updateDhikr(reloadWidget: false) { $0.hapticsEnabled.toggle() }
        }
        .accessibilityValue(hapticsEnabled ? PanelText.string("Açık") : PanelText.string("Kapalı"))

        controlButton("arrow.counterclockwise", label: PanelText.string("Sıfırla")) {
            confirmingReset = true
        }
        .disabled(dhikr.count == 0 && dhikr.rounds == 0)
        .opacity(dhikr.count == 0 && dhikr.rounds == 0 ? 0.4 : 1)
    }

    private func controlButton(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 52, height: 52)
                .contentShape(Circle())
        }
        .glassIconButton()
        .accessibilityLabel(label)
    }

    private func increment() {
        let event = model.incrementDhikr()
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

/// Sayma dairesi basılınca hafifçe içe çöker; dokunulacak yeri hissettirir.
private struct DhikrTapButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(reduceMotion ? nil : .spring(duration: 0.18), value: configuration.isPressed)
    }
}
