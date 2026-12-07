import ActivityKit
import HuzurKit
import SwiftUI
import WidgetKit

/// Kilit ekranı ve Dynamic Island için sonraki vakit + günün ayeti Canlı Etkinliği. (T-032, FR-043)
struct PrayerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PrayerActivityAttributes.self) { context in
            LockScreenLiveActivityView(state: context.state)
                .activityBackgroundTint(Color(.secondarySystemBackground))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Image(systemName: context.state.nextPrayer.symbolName)
                                .foregroundStyle(Color.accentColor)
                            Text(context.state.nextPrayer.displayName)
                                .font(.headline)
                        }
                        Text(context.state.locationName)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(context.state.nextPrayerDate, style: .timer)
                            .font(.system(.headline, design: .rounded).monospacedDigit().bold())
                            .foregroundStyle(Color.accentColor)
                            .multilineTextAlignment(.trailing)
                        Text(PrayerTimeFormat.clockString(for: context.state.nextPrayerDate, timeZone: .current))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }

                DynamicIslandExpandedRegion(.bottom) {
                    if !context.state.verseSnippet.isEmpty {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(context.state.verseSnippet)
                                .font(.caption2)
                                .lineLimit(2)
                            if !context.state.verseReference.isEmpty {
                                Text("— \(context.state.verseReference)")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 4)
                    }
                }
            } compactLeading: {
                HStack(spacing: 4) {
                    Image(systemName: context.state.nextPrayer.symbolName)
                        .foregroundStyle(Color.accentColor)
                    Text(context.state.nextPrayer.displayName)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }
            } compactTrailing: {
                Text(context.state.nextPrayerDate, style: .timer)
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .frame(maxWidth: 56)
                    .multilineTextAlignment(.trailing)
            } minimal: {
                Image(systemName: context.state.nextPrayer.symbolName)
                    .foregroundStyle(Color.accentColor)
            }
        }
    }
}

private struct LockScreenLiveActivityView: View {
    let state: PrayerActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(state.locationName, systemImage: "location.fill")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("Saat \(PrayerTimeFormat.clockString(for: state.nextPrayerDate, timeZone: .current))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: 8) {
                    Image(systemName: state.nextPrayer.symbolName)
                        .font(.title3)
                        .foregroundStyle(Color.accentColor)
                    Text(state.nextPrayer.displayName)
                        .font(.title3.bold())
                }

                Spacer()

                Text(state.nextPrayerDate, style: .timer)
                    .font(.system(.title2, design: .rounded).monospacedDigit().bold())
                    .foregroundStyle(Color.accentColor)
                    .multilineTextAlignment(.trailing)
            }

            if let start = state.currentPrayerDate, start < state.nextPrayerDate {
                ProgressView(
                    timerInterval: start...state.nextPrayerDate,
                    countsDown: false,
                    label: { EmptyView() },
                    currentValueLabel: { EmptyView() }
                )
                .tint(Color.accentColor)
            }

            if !state.verseSnippet.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.verseSnippet)
                        .font(.caption)
                        .lineLimit(2)
                    if !state.verseReference.isEmpty {
                        Text("— \(state.verseReference)")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(16)
    }
}
