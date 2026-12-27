import SwiftUI
import VakitKit

/// "Vakitleriniz hazır": güneş günün başından şu ana yol alır, geçtiği vakitler aşağıda belirir
/// ve yolculuk sıradaki vakitte durur.
struct PrayerReadyView: View {
    let model: AppModel
    let changeCity: () -> Void
    let next: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Yolculuğun başladığı an; ekran görünene kadar `nil`.
    @State private var startedAt: Date?
    @State private var arrived = false
    /// Güneşin o ana kadar geçtiği vakit sayısı.
    @State private var passed = 0

    /// Şehir listesi kapandıktan sonra başlar.
    private let delay: TimeInterval = 0.8
    private let duration: TimeInterval = 3.2

    private var entries: [(prayer: Prayer, date: Date)] {
        model.todayTimes?.ordered.map { (prayer: $0.prayer, date: $0.date) } ?? []
    }

    var body: some View {
        let entries = entries
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    if let day = SkyDay(entries.map(\.date)) {
                        sky(
                            day,
                            topInset: proxy.safeAreaInsets.top,
                            canvasHeight: min(max(proxy.size.height * 0.29, 150), 210)
                        )
                    }
                    VStack(spacing: 4) {
                        Text(PanelText.string("Vakitleriniz hazır"))
                            .font(.largeTitle.bold())
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        if let location = model.settings.location {
                            cityButton(location.name)
                        }
                    }
                    .padding(.horizontal, 24)

                    timesCard(entries)
                        .padding(.horizontal, 24)
                        .padding(.top, 12)
                        .padding(.bottom, 16)

                    if let error = model.locationService.lastErrorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                }
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .ignoresSafeArea(edges: .top)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingPrimaryButton(title: PanelText.string("Devam et"), action: next)
                .accessibilityIdentifier("onboarding_continue")
                .padding(.horizontal, 24)
                .padding(.vertical, 8)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
                .background(Color(.systemBackground))
        }
        .background(Color(.systemBackground))
        .sensoryFeedback(.selection, trigger: passed) { old, new in new > old && !arrived }
        .sensoryFeedback(.impact(weight: .light), trigger: arrived) { _, new in new && !reduceMotion }
        .task {
            if reduceMotion {
                passed = passedCount(at: AppClock.now)
                arrived = true
                return
            }
            guard !arrived else { return }
            startedAt = .now
            do {
                try await Task.sleep(for: .seconds(delay + duration))
            } catch { return }
            passed = passedCount(at: AppClock.now)
            withAnimation(.easeOut(duration: 0.5)) { arrived = true }
        }
    }

    // MARK: - Gök

    private func sky(_ day: SkyDay, topInset: CGFloat, canvasHeight: CGFloat) -> some View {
        TimelineView(.animation(paused: arrived)) { context in
            let time = journeyTime(day, at: context.date)
            SkyScene(
                day: day,
                time: time,
                topInset: topInset,
                canvasHeight: canvasHeight,
                highlight: arrived ? model.nextPrayer?.date : nil,
                caption: arrived ? nextCaption : currentName(at: time),
                clock: PrayerTimeFormat.clockString(
                    for: arrived ? (model.nextPrayer?.date ?? time) : time,
                    timeZone: model.activeTimeZone
                ),
                detail: arrived ? remaining : ""
            )
            .animation(reduceMotion ? nil : .snappy(duration: 0.5), value: arrived)
            .onChange(of: passedCount(at: time)) { _, count in
                passed = count
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenNext)
    }

    /// Günün başından (en az iki saat öncesinden) şu ana, yumuşak hızlanıp yavaşlayarak.
    private func journeyTime(_ day: SkyDay, at date: Date) -> Date {
        let target = day.clamped(AppClock.now)
        guard !arrived else { return target }
        // Gece yarısından sonra da hareket olsun: hilal ekranın dışından süzülerek yerine gelir.
        let origin = min(day.start, target.addingTimeInterval(-2 * 60 * 60))
        guard let startedAt else { return origin }
        let linear = min(max((date.timeIntervalSince(startedAt) - delay) / duration, 0), 1)
        let eased = linear < 0.5 ? 4 * linear * linear * linear : 1 - pow(-2 * linear + 2, 3) / 2
        return origin.addingTimeInterval(target.timeIntervalSince(origin) * eased)
    }

    private func passedCount(at date: Date) -> Int {
        entries.count { $0.date <= date }
    }

    private func currentName(at date: Date) -> String {
        entries.last { $0.date <= date }?.prayer.displayName ?? PanelText.string("Gece")
    }

    private var nextCaption: String {
        guard let upcoming = model.nextPrayer else { return "" }
        return PanelText.string("Sıradaki: \(upcoming.prayer.displayName)", arguments: [.text("\(upcoming.prayer.displayName)")])
    }

    private var remaining: String {
        model.nextPrayer.map { RemainingTimeFormatter.string(from: AppClock.now, to: $0.date) } ?? ""
    }

    private var spokenNext: String {
        guard let upcoming = model.nextPrayer else { return "" }
        let clock = PrayerTimeFormat.clockString(for: upcoming.date, timeZone: model.activeTimeZone)
        let left = RemainingTimeFormatter.accessibilityString(from: AppClock.now, to: upcoming.date)
        return PanelText.string("Sıradaki vakit \(upcoming.prayer.displayName), saat \(clock), \(left)",
                                arguments: [.text("\(upcoming.prayer.displayName)"), .text(clock), .text(left)])
    }

    // MARK: - Şehir

    private func cityButton(_ name: String) -> some View {
        Button(action: changeCity) {
            // Erişilebilirlik boyutlarında yan yana sığmazsa alt alta dizilir.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    cityName(name)
                    changeLabel
                }
                .fixedSize()
                VStack(spacing: 4) {
                    cityName(name)
                    changeLabel
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(PanelText.string("Şehir: \(name)", arguments: [.text(name)]))
        .accessibilityHint(PanelText.string("Şehri değiştir"))
    }

    private func cityName(_ name: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "location.fill")
                .font(.footnote)
            Text(name)
                .font(.headline)
                .replayMasked()
        }
    }

    private var changeLabel: some View {
        HStack(spacing: 3) {
            Text(PanelText.string("Değiştir"))
                .font(.subheadline)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
        }
        .foregroundStyle(.secondary)
    }

    // MARK: - Vakitler

    private func timesCard(_ entries: [(prayer: Prayer, date: Date)]) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: dynamicTypeSize.isAccessibilitySize ? 1 : 3)
        return LazyVGrid(columns: columns, spacing: 4) {
            ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                let isNext = arrived && entry.prayer == model.nextPrayer?.prayer && entry.date == model.nextPrayer?.date
                timeCell(entry, isNext: isNext)
                    .opacity(arrived || index < passed ? 1 : 0.3)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: passed)
            }
        }
        .padding(8)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func timeCell(_ entry: (prayer: Prayer, date: Date), isNext: Bool) -> some View {
        let clock = PrayerTimeFormat.clockString(for: entry.date, timeZone: model.activeTimeZone)
        return VStack(spacing: 2) {
            Text(entry.prayer.displayName)
                .font(.footnote.weight(isNext ? .semibold : .regular))
                .foregroundStyle(isNext ? .primary : .secondary)
            Text(clock)
                .font(.title3.weight(isNext ? .bold : .regular).monospacedDigit())
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background {
            if isNext {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(.tertiarySystemFill))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PanelText.string("\(entry.prayer.displayName) \(clock)", arguments: [.text("\(entry.prayer.displayName)"), .text(clock)]))
        .accessibilityValue(isNext ? PanelText.string("Sıradaki vakit") : "")
    }
}
