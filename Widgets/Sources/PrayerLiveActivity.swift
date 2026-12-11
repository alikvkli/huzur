import ActivityKit
import VakitKit
import SwiftUI
import WidgetKit

/// Kilit ekranı ve Dynamic Island için sadeleştirilmiş, ayetsiz sıradaki vakit Canlı Etkinliği. (UX-FR-011, UX-FR-035)
struct PrayerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PrayerActivityAttributes.self) { context in
            let atmosphere = Self.lockScreenAtmosphere(for: context.state)
            Group {
                if EffectiveRemoteConfig.loadShared().isReady {
                    LockScreenLiveActivityView(state: context.state, atmosphere: atmosphere)
                } else {
                    WidgetContentPlaceholder().padding()
                }
            }
            .widgetURL(AppDeepLink.nextPrayer.url)
            .activityBackgroundTint(atmosphere.top)
            .activitySystemActionForegroundColor(atmosphere.ink)
        } dynamicIsland: { context in
            guard EffectiveRemoteConfig.loadShared().isReady else {
                return DynamicIsland {
                    DynamicIslandExpandedRegion(.center) { WidgetContentPlaceholder() }
                } compactLeading: {
                    Image(systemName: "clock")
                } compactTrailing: {
                    EmptyView()
                } minimal: {
                    Image(systemName: "clock")
                }
                .widgetURL(AppDeepLink.nextPrayer.url)
            }
            let atmosphere = Self.lockScreenAtmosphere(for: context.state)
            let clock = PrayerTimeFormat.clockString(
                for: context.state.targetDate,
                timeZone: context.state.timeZone
            )

            return DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(context.state.targetName)
                                .font(.headline)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)

                            Text(context.state.locationName)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .accessibilityElement(children: .combine)

                        Spacer(minLength: 0)

                        Text(clock)
                            .font(.system(.title2, weight: .light).monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .layoutPriority(1)
                    }
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        if let start = context.state.progressStart,
                           start < context.state.targetDate {
                            WidgetRemainingText.linearIntervalProgress(from: start, to: context.state.targetDate)
                                .controlSize(.mini)
                                .tint(atmosphere.accent)
                                .accessibilityHidden(true)
                        }

                        WidgetRemainingText.view(to: context.state.targetDate)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
                }
            } compactLeading: {
                ViewThatFits(in: .horizontal) {
                    Text(context.state.targetName)
                        .lineLimit(1)
                    Text(verbatim: String(context.state.targetName.prefix(1)))
                }
                .font(.caption.weight(.semibold))
                .accessibilityLabel(Text(verbatim: context.state.targetName))
            } compactTrailing: {
                Text(clock)
                    .font(.caption.weight(.light).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            } minimal: {
                if let start = context.state.progressStart,
                   start < context.state.targetDate {
                    ProgressView(
                        timerInterval: start...context.state.targetDate,
                        countsDown: false,
                        label: { EmptyView() },
                        currentValueLabel: { EmptyView() }
                    )
                    .progressViewStyle(.circular)
                    .tint(atmosphere.accent)
                    .accessibilityLabel(Text(verbatim: context.state.targetName))
                } else {
                    Text(verbatim: String(context.state.targetName.prefix(1)))
                        .font(.system(.caption2, weight: .semibold))
                        .accessibilityLabel(Text(verbatim: context.state.targetName))
                }
            }
            .contentMargins(.horizontal, 20, for: .expanded)
            .contentMargins(.bottom, 14, for: .expanded)
            .widgetURL(AppDeepLink.nextPrayer.url)
        }
    }

    static func lockScreenAtmosphere(
        for state: PrayerActivityAttributes.ContentState
    ) -> Atmosphere {
        let activePrayer = state.currentPrayer ?? state.nextPrayer.predecessor
        return Atmosphere.forPrayer(activePrayer, colorScheme: .dark)
    }
}

struct LockScreenLiveActivityView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var clockSize: CGFloat = 34
    let state: PrayerActivityAttributes.ContentState
    let atmosphere: Atmosphere

    var body: some View {
        let clock = PrayerTimeFormat.clockString(for: state.targetDate, timeZone: state.timeZone)

        VStack(alignment: .leading, spacing: 6) {
            // RM-FR-024: kilit ekranında yer olduğu için Ramazan günü gösterilir (metin #39 onayına bağlıdır).
            Text(verbatim: [state.locationName, state.ramadan?.dayLine].compactMap { $0 }.joined(separator: " · "))
                .font(.caption)
                .foregroundStyle(atmosphere.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
            layout {
                Text(state.targetName)
                    .font(.system(.title2))
                    .foregroundStyle(atmosphere.ink)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(0.75)

                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer(minLength: 8)
                }

                Text(clock)
                    .font(.system(size: clockSize, weight: .light).monospacedDigit())
                    .foregroundStyle(atmosphere.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .layoutPriority(1)
            }

            WidgetRemainingText.view(to: state.targetDate)
                .font(.caption)
                .foregroundStyle(atmosphere.inkSecondary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            if let start = state.progressStart, start < state.targetDate {
                WidgetRemainingText.linearIntervalProgress(from: start, to: state.targetDate)
                    .controlSize(.mini)
                    .tint(atmosphere.accent)
                    .padding(.top, 2)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
        .padding(16)
    }
}
