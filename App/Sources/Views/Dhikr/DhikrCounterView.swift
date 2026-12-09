import HuzurKit
import SwiftUI
import UIKit

struct DhikrCounterView: View {
    let model: AppModel

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @ScaledMetric(relativeTo: .largeTitle) private var countSize: CGFloat = 96
    @State private var showingList = false
    @State private var showingEditor = false
    @State private var needsWidgetReload = false
    @State private var confirmingReset = false
    @State private var previousIdleTimerSetting: Bool?

    private var atmosphere: Atmosphere {
        let palette = Atmosphere.forPrayer(.ogle, colorScheme: colorScheme)
        return Atmosphere(
            top: palette.top, bottom: palette.top,
            ink: palette.ink, accent: palette.accent, onAccent: palette.onAccent
        )
    }

    private var isCounterVisible: Bool {
        scenePhase == .active && !showingList && !showingEditor
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: { dismiss() }) {
                    Label(PanelText.string("Geri"), systemImage: "chevron.left")
                        .frame(minHeight: 44)
                }
                Spacer()
                Button {
                    showingList = true
                } label: {
                    Text(PanelText.string("Zikirler")).frame(minHeight: 44)
                }
            }
            .font(HuzurFont.rowName)
            .foregroundStyle(atmosphere.accent)
            .padding(.bottom, 8)

            if let dhikr = model.dhikr.selected {
                Text(dhikr.name)
                    .font(HuzurFont.verse.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .accessibilityAddTraits(.isHeader)

                Button(action: increment) {
                    VStack(spacing: 4) {
                        Text(dhikr.count, format: .number)
                            .font(HuzurFont.heroClock(size: countSize))
                            .foregroundStyle(atmosphere.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.1)

                        if let target = dhikr.target {
                            if dhikr.rounds > 0 {
                                Text(PanelText.string("/ \(target) · \(dhikr.rounds). tur", arguments: [.integer(target), .integer(dhikr.rounds)]))
                            } else {
                                Text(PanelText.string("/ \(target)", arguments: [.integer(target)]))
                            }
                        }
                    }
                    .font(HuzurFont.rowTime)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .foregroundStyle(atmosphere.ink)
                .accessibilityLabel(PanelText.string("Say"))
                .accessibilityValue(countAccessibilityValue(dhikr))
                .accessibilityIdentifier("dhikr.count")

                let controls = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                    : AnyLayout(HStackLayout())
                controls {
                    Button {
                        model.updateDhikr(reloadWidget: false) { $0.updateSelected { $0.decrement() } }
                        needsWidgetReload = true
                    } label: {
                        Text(PanelText.string("Bir azalt")).frame(minHeight: 44)
                    }
                    .disabled(dhikr.count == 0)
                    .opacity(dhikr.count == 0 ? 0.5 : 1)

                    if !dynamicTypeSize.isAccessibilitySize {
                        Spacer()
                    }

                    Button {
                        confirmingReset = true
                    } label: {
                        Text(PanelText.string("Sıfırla")).frame(minHeight: 44)
                    }
                    .disabled(dhikr.count == 0 && dhikr.rounds == 0)
                    .opacity(dhikr.count == 0 && dhikr.rounds == 0 ? 0.5 : 1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .font(HuzurFont.rowName)
                .foregroundStyle(atmosphere.accent)
            } else {
                Button(PanelText.string("Yeni zikir ekle")) { showingEditor = true }
                    .font(HuzurFont.rowName)
                    .foregroundStyle(atmosphere.accent)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .foregroundStyle(atmosphere.ink)
        .padding(.horizontal, 24)
        .buttonStyle(.plain)
        .atmosphereBackground(atmosphere)
        .sheet(isPresented: $showingList) {
            DhikrListView(model: model, atmosphere: atmosphere)
        }
        .sheet(isPresented: $showingEditor) {
            DhikrEditView(model: model, atmosphere: atmosphere)
        }
        .confirmationDialog(PanelText.string("Zikir sıfırlansın mı?"), isPresented: $confirmingReset, titleVisibility: .visible) {
            Button(PanelText.string("Sıfırla"), role: .destructive) {
                model.updateDhikr(reloadWidget: false) { $0.updateSelected { $0.reset() } }
                needsWidgetReload = true
            }
            Button(PanelText.string("Vazgeç"), role: .cancel) {}
        }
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
        .onDisappear(perform: counterDidHide)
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
