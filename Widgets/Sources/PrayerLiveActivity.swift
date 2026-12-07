import ActivityKit
import HuzurKit
import SwiftUI
import WidgetKit

/// Kilit ekranı ve Dynamic Island için sadeleştirilmiş, ayetsiz sıradaki vakit Canlı Etkinliği. (UX-FR-011, UX-FR-035)
struct PrayerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PrayerActivityAttributes.self) { context in
            let atmosphere = Self.lockScreenAtmosphere(for: context.state)
            LockScreenLiveActivityView(state: context.state, atmosphere: atmosphere)
                .activityBackgroundTint(atmosphere.top)
                .activitySystemActionForegroundColor(atmosphere.ink)
        } dynamicIsland: { context in
            let atmosphere = Self.lockScreenAtmosphere(for: context.state)
            let clock = PrayerTimeFormat.clockString(
                for: context.state.nextPrayerDate,
                timeZone: .current
            )

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.state.nextPrayer.displayName)
                            .font(.system(.headline))
                            .lineLimit(1)

                        Text(context.state.locationName)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .accessibilityElement(children: .combine)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    Text(clock)
                        .font(.system(.title2, weight: .light).monospacedDigit())
                        .lineLimit(1)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        if let start = context.state.currentPrayerDate,
                           start < context.state.nextPrayerDate {
                            ProgressView(
                                timerInterval: start...context.state.nextPrayerDate,
                                countsDown: false,
                                label: { EmptyView() },
                                currentValueLabel: { EmptyView() }
                            )
                            .progressViewStyle(.linear)
                            .controlSize(.mini)
                            .tint(atmosphere.accent)
                        }

                        WidgetRemainingText.view(to: context.state.nextPrayerDate)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
                }
            } compactLeading: {
                Text(context.state.nextPrayer.displayName)
                    .font(.system(.caption, weight: .semibold))
                    .lineLimit(1)
            } compactTrailing: {
                Text(clock)
                    .font(.caption.weight(.light).monospacedDigit())
                    .lineLimit(1)
            } minimal: {
                if let start = context.state.currentPrayerDate,
                   start < context.state.nextPrayerDate {
                    ProgressView(
                        timerInterval: start...context.state.nextPrayerDate,
                        countsDown: false,
                        label: { EmptyView() },
                        currentValueLabel: { EmptyView() }
                    )
                    .progressViewStyle(.circular)
                    .tint(atmosphere.accent)
                    .accessibilityLabel(Text(verbatim: context.state.nextPrayer.displayName))
                } else {
                    Text(verbatim: String(context.state.nextPrayer.displayName.prefix(1)))
                        .font(.system(.caption2, weight: .semibold))
                        .accessibilityLabel(Text(verbatim: context.state.nextPrayer.displayName))
                }
            }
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
    let state: PrayerActivityAttributes.ContentState
    let atmosphere: Atmosphere

    var body: some View {
        let clock = PrayerTimeFormat.clockString(for: state.nextPrayerDate, timeZone: .current)

        VStack(alignment: .leading, spacing: 6) {
            Text(state.locationName)
                .font(.caption)
                .foregroundStyle(atmosphere.inkSecondary)
                .lineLimit(1)

            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(state.nextPrayer.displayName)
                    .font(.system(.title2))
                    .foregroundStyle(atmosphere.ink)
                    .lineLimit(1)

                Spacer(minLength: 8)

                Text(clock)
                    .font(.system(size: 34, weight: .light).monospacedDigit())
                    .foregroundStyle(atmosphere.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            WidgetRemainingText.view(to: state.nextPrayerDate)
                .font(.caption)
                .foregroundStyle(atmosphere.inkSecondary)
                .lineLimit(1)

            if let start = state.currentPrayerDate, start < state.nextPrayerDate {
                ProgressView(
                    timerInterval: start...state.nextPrayerDate,
                    countsDown: false,
                    label: { EmptyView() },
                    currentValueLabel: { EmptyView() }
                )
                .progressViewStyle(.linear)
                .controlSize(.mini)
                .tint(atmosphere.accent)
                .padding(.top, 2)
            }
        }
        .accessibilityElement(children: .combine)
        .padding(16)
    }
}
