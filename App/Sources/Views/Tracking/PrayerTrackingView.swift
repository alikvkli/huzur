import VakitKit
import SwiftUI

struct PrayerTrackingView: View {
    let model: AppModel

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var selectedDay: DayKey?
    @State private var showsThirtyDays = true

    private let locale = Locale(identifier: "tr_TR")

    private var atmosphere: Atmosphere {
        .forPrayer(model.currentPrayer?.prayer, colorScheme: colorScheme)
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let now = AppClock.adjust(context.date)
            let today = DayKey(date: now, timeZone: model.activeTimeZone)
            let oldest = today.adding(days: 1 - PrayerLog.editableDays)
            let day = min(max(selectedDay ?? today, oldest), today)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if dynamicTypeSize.isAccessibilitySize {
                        Text(PanelText.string("Namaz takibi"))
                            .font(.largeTitle.bold())
                            .foregroundStyle(atmosphere.ink)
                            .accessibilityAddTraits(.isHeader)
                    }
                    dayStepper(day: day, today: today, oldest: oldest)
                    marks(on: day, now: now)
                    statistics(today: today)

                    NavigationLink {
                        QadaView(model: model)
                    } label: {
                        PrayerTrackingLinkLabel(title: PanelText.string("Kaza namazları"), atmosphere: atmosphere)
                    }
                    .buttonStyle(.plain)
                }
                .padding(24)
            }
        }
        .atmosphereBackground(atmosphere)
        .tint(atmosphere.accent)
        .navigationTitle(dynamicTypeSize.isAccessibilitySize ? "" : PanelText.string("Namaz takibi"))
        .navigationBarTitleDisplayMode(dynamicTypeSize.isAccessibilitySize ? .inline : .large)
        .toolbar(.visible, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .replayScreen("/tracking")
    }

    private func dayStepper(day: DayKey, today: DayKey, oldest: DayKey) -> some View {
        HStack(spacing: 8) {
            Button {
                selectedDay = day.adding(days: -1)
            } label: {
                dayArrow("chevron.backward")
            }
            .disabled(day == oldest)
            .opacity(day == oldest ? 0.3 : 1)
            .accessibilityLabel(PanelText.string("Önceki gün"))

            Text(dayTitle(day, today: today))
                .font(VakitFont.rowName)
                .foregroundStyle(atmosphere.ink)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)

            Button {
                let next = day.adding(days: 1)
                selectedDay = next == today ? nil : next
            } label: {
                dayArrow("chevron.forward")
            }
            .disabled(day == today)
            .opacity(day == today ? 0.3 : 1)
            .accessibilityLabel(PanelText.string("Sonraki gün"))
        }
        .buttonStyle(.plain)
    }

    private func dayArrow(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.body.weight(.semibold))
            .foregroundStyle(atmosphere.accent)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }

    private func dayTitle(_ day: DayKey, today: DayKey) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let date = calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day))
        var format = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: .gmt).day().month(.wide)
        if day.year != today.year {
            format = format.year()
        }
        let title = date?.formatted(format) ?? day.description
        if day == today { return PanelText.string("Bugün, \(title)", arguments: [.text("\(title)")]) }
        if day == today.adding(days: -1) { return PanelText.string("Dün, \(title)", arguments: [.text("\(title)")]) }
        return title
    }

    private func marks(on day: DayKey, now: Date) -> some View {
        let schedule = model.settings.safeSchedule()
        return VStack(spacing: 0) {
            divider
            ForEach(ObligatoryPrayer.allCases) { prayer in
                HStack {
                    Text(prayer.trackingName)
                        .font(VakitFont.rowName)
                        .foregroundStyle(atmosphere.ink)
                        .accessibilityHidden(true)
                    Spacer()
                    PrayerMarkButton(
                        prayer: prayer,
                        isMarked: model.tracking.log.isPerformed(prayer, on: day),
                        canMark: schedule.map { PrayerLog.canMark(prayer, on: day, now: now, schedule: $0) } ?? false,
                        atmosphere: atmosphere
                    ) {
                        model.toggleTrackedPrayer(prayer, on: day)
                    }
                }
                divider
            }
        }
    }

    private func statistics(today: DayKey) -> some View {
        let stats = PrayerStats(log: model.tracking.log, lastDays: showsThirtyDays ? 30 : 7, today: today)
        return VStack(alignment: .leading, spacing: 0) {
            let headerLayout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(spacing: 6))
            headerLayout {
                Text(PanelText.string(showsThirtyDays ? "Son 30 gün" : "Son 7 gün"))
                    .foregroundStyle(atmosphere.inkSecondary)
                    .accessibilityAddTraits(.isHeader)
                if !dynamicTypeSize.isAccessibilitySize {
                    Text(verbatim: "·")
                        .foregroundStyle(atmosphere.inkSecondary)
                        .accessibilityHidden(true)
                }
                Button {
                    showsThirtyDays.toggle()
                } label: {
                    Text(PanelText.string(showsThirtyDays ? "7 gün" : "30 gün"))
                        .foregroundStyle(atmosphere.accent)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .font(.footnote)

            divider
            ForEach(ObligatoryPrayer.allCases) { prayer in
                if let count = stats.perPrayer[prayer] {
                    statisticRow(prayer.trackingName, value: Text(PanelText.string("\(count.performed) / \(count.total)", arguments: [.integer(count.performed), .integer(count.total)])))
                    divider
                }
            }
            statisticRow(PanelText.string("Toplam"), value: Text(
                (stats.ratio ?? 0).formatted(.percent.precision(.fractionLength(0)).locale(locale))
            ))
            .fontWeight(.semibold)
            divider
        }
    }

    private func statisticRow(_ title: String, value: Text) -> some View {
        HStack {
            Text(title)
            Spacer()
            value.monospacedDigit()
                .replayMasked()
        }
        .font(.footnote)
        .foregroundStyle(atmosphere.ink)
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }

    private var divider: some View {
        Rectangle()
            .fill(atmosphere.separator)
            .frame(height: 0.5)
            .accessibilityHidden(true)
    }
}
