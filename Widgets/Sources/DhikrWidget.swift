import HuzurKit
import SwiftUI
import WidgetKit

struct DhikrWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: IncrementDhikrIntent.widgetKind, provider: DhikrTimelineProvider()) { entry in
            DhikrWidgetView(entry: entry)
        }
        .configurationDisplayName(PanelText.string("Zikirmatik"))
        .description(PanelText.string("Seçili zikri gösterir. Saymak için dokunun."))
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular])
        .contentMarginsDisabled()
    }
}

private struct DhikrTimelineEntry: TimelineEntry {
    let date: Date
    let isEnabled: Bool
    let dhikr: Dhikr?
    var isContentReady = true
}

private struct DhikrTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> DhikrTimelineEntry {
        DhikrTimelineEntry(date: .now, isEnabled: false, dhikr: nil, isContentReady: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (DhikrTimelineEntry) -> Void) {
        completion(currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DhikrTimelineEntry>) -> Void) {
        completion(Timeline(entries: [currentEntry()], policy: .never))
    }

    private func currentEntry() -> DhikrTimelineEntry {
        let remote = EffectiveRemoteConfig.loadShared()
        let isEnabled = remote.isReady && remote.flags.widgets && remote.flags.dhikr
        return DhikrTimelineEntry(
            date: .now,
            isEnabled: isEnabled,
            dhikr: isEnabled ? DhikrStore().load().selected : nil,
            isContentReady: remote.isReady
        )
    }
}

private struct DhikrWidgetView: View {
    let entry: DhikrTimelineEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme

    private var atmosphere: Atmosphere { .forPrayer(.ogle, colorScheme: colorScheme) }

    var body: some View {
        Group {
            if !entry.isContentReady {
                WidgetContentPlaceholder()
            } else if let dhikr = entry.dhikr {
                Button(intent: IncrementDhikrIntent()) {
                    display(dhikr)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(PanelText.string("Say"))
                .accessibilityValue(accessibilityValue(dhikr))
            } else if entry.isEnabled {
                Text(PanelText.string("Zikirmatik"))
                    .font(HuzurFont.heroLabel)
                    .foregroundStyle(family == .systemSmall ? atmosphere.inkSecondary : .secondary)
            } else {
                Color.clear.accessibilityHidden(true)
            }
        }
        .widgetURL(entry.isEnabled ? AppDeepLink.dhikr.url : nil)
        .containerBackground(for: .widget) {
            if family == .systemSmall && entry.isEnabled {
                atmosphere.top
            } else {
                Color.clear
            }
        }
    }

    @ViewBuilder
    private func display(_ dhikr: Dhikr) -> some View {
        switch family {
        case .accessoryCircular:
            VStack(spacing: 0) {
                Text(dhikr.count, format: .number)
                    .font(HuzurFont.rowTime.weight(.semibold))
                if let target = dhikr.target {
                    Text(PanelText.string("/\(target)", arguments: [.integer(target)]))
                        .font(.caption2.monospacedDigit())
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.25)
            .padding(4)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(dhikr.name)
                    .font(HuzurFont.rowName.bold())
                rectangularCount(dhikr)
                    .font(HuzurFont.rowTime)
                    .minimumScaleFactor(0.25)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            VStack(alignment: .leading, spacing: 0) {
                Text(dhikr.name)
                    .font(HuzurFont.heroLabel.weight(.semibold))
                    .lineLimit(2)
                Spacer(minLength: 2)
                Text(dhikr.count, format: .number)
                    .font(HuzurFont.heroClock(size: 48))
                    .lineLimit(1)
                    .minimumScaleFactor(0.25)
                    .layoutPriority(1)
                if let target = dhikr.target {
                    Text(PanelText.string("/ \(target)", arguments: [.integer(target)]))
                        .font(HuzurFont.heroLabel.monospacedDigit())
                        .foregroundStyle(atmosphere.inkSecondary)
                }
            }
            .foregroundStyle(atmosphere.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
    }

    private func rectangularCount(_ dhikr: Dhikr) -> Text {
        if let target = dhikr.target {
            if dhikr.rounds > 0 {
                Text(PanelText.string("\(dhikr.count) / \(target) · \(dhikr.rounds). tur", arguments: [.integer(dhikr.count), .integer(target), .integer(dhikr.rounds)]))
            } else {
                Text(PanelText.string("\(dhikr.count) / \(target)", arguments: [.integer(dhikr.count), .integer(target)]))
            }
        } else {
            Text(dhikr.count, format: .number)
        }
    }

    private func accessibilityValue(_ dhikr: Dhikr) -> Text {
        if let target = dhikr.target {
            Text(PanelText.string("\(dhikr.name), sayım \(dhikr.count), hedef \(target), tamamlanan tur \(dhikr.rounds)", arguments: [.text("\(dhikr.name)"), .integer(dhikr.count), .integer(target), .integer(dhikr.rounds)]))
        } else {
            Text(PanelText.string("\(dhikr.name), sayım \(dhikr.count)", arguments: [.text("\(dhikr.name)"), .integer(dhikr.count)]))
        }
    }
}
