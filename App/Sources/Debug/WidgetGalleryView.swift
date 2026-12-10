#if DEBUG
import VakitKit
import SwiftUI
import WidgetKit

/// Yalnızca geliştirme: her widget boyutunu ve her vakit paletini tek ekranda çizer (#41).
/// Açmak için uygulamayı `-widgetGallery` argümanıyla başlatın. Release derlemesine girmez.
///
/// Not: Kilit ekranı (accessory) widget'ları sistemde "vibrant" modda tek renge indirgenir;
/// burada yalnızca yerleşim ve kırpılma kontrol edilir.
struct WidgetGalleryView: View {
    @State private var scheme: ColorScheme = ProcessInfo.processInfo.arguments.contains("-light") ? .light : .dark
    @State private var selection: Prayer? = Self.initialPrayer

    private static var initialPrayer: Prayer? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-prayer"), index + 1 < args.count else { return .ogle }
        let raw = args[index + 1]
        return raw == "empty" ? nil : Prayer.allCases.first { "\($0)" == raw }
    }

    var body: some View {
        let entry = Self.entry(for: selection)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                controls

                section("Ana ekran") {
                    homeTile(width: 170) { NextPrayerWidgetView(familyOverride: .systemSmall, entry: entry) }
                    homeTile(width: 364) { DayTimesWidgetView(entry: entry) }
                    homeTile(width: 364) { DailyVerseWidgetView(familyOverride: .systemMedium, entry: entry) }
                }

                section("Kilit ekranı") {
                    HStack(alignment: .top, spacing: 12) {
                        accessoryTile(width: 76, height: 76) {
                            NextPrayerWidgetView(familyOverride: .accessoryCircular, entry: entry)
                        }
                        accessoryTile(width: 172, height: 76) {
                            NextPrayerWidgetView(familyOverride: .accessoryRectangular, entry: entry)
                        }
                    }
                    accessoryTile(width: 172, height: 76) {
                        DailyVerseWidgetView(familyOverride: .accessoryRectangular, entry: entry)
                    }
                    accessoryTile(width: 300, height: 22) {
                        NextPrayerWidgetView(familyOverride: .accessoryInline, entry: entry)
                    }
                }

                if let state = Self.liveState(for: entry) {
                    section("Canlı Etkinlik") {
                        let atmosphere = PrayerLiveActivity.lockScreenAtmosphere(for: state)
                        LockScreenLiveActivityView(state: state, atmosphere: atmosphere)
                            .frame(width: 364, alignment: .leading)
                            .background(atmosphere.top, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .environment(\.colorScheme, .dark)
                    }
                }
            }
            .padding(16)
        }
        .background(Color(white: scheme == .dark ? 0.08 : 0.86))
        .environment(\.colorScheme, scheme)
        .environment(\.widgetPreviewDate, entry.date)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    // MARK: - Controls

    private var controls: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Yalnızca Debug geliştirici aracı; metinleri String Catalog'a girmez.
            Picker(selection: $scheme) {
                Text(verbatim: "Koyu").tag(ColorScheme.dark)
                Text(verbatim: "Açık").tag(ColorScheme.light)
            } label: {
                Text(verbatim: "Görünüm")
            }
            .pickerStyle(.segmented)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    chip("Konumsuz", value: nil)
                    ForEach(Prayer.allCases, id: \.self) { prayer in
                        chip(prayer.displayName, value: prayer)
                    }
                }
            }
        }
    }

    private func chip(_ title: String, value: Prayer?) -> some View {
        Button(title) { selection = value }
            .buttonStyle(.bordered)
            .tint(selection == value ? .primary : .secondary)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline).foregroundStyle(.primary)
            content()
        }
    }

    // MARK: - Tiles

    private func homeTile<Content: View>(width: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(16)
            .frame(width: width, height: 170)
            .background(tileBackground)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func accessoryTile<Content: View>(width: CGFloat, height: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(width: width, height: height, alignment: .leading)
            .foregroundStyle(.white)
            .environment(\.colorScheme, .dark)
            .padding(6)
            .background(Color(red: 0.2, green: 0.25, blue: 0.35), in: RoundedRectangle(cornerRadius: 10))
    }

    /// Widget'ın `containerBackground` alanı uygulama içinde çizilmez; aynı paleti burada veriyoruz.
    private var tileBackground: some View {
        let entry = Self.entry(for: selection)
        let atmosphere = entry.hasLocation
            ? Atmosphere.forPrayer(entry.currentPrayer, colorScheme: scheme)
            : .onboarding
        return atmosphere.background
    }

    // MARK: - Sample data

    static func entry(for prayer: Prayer?) -> PrayerTimelineEntry {
        guard let prayer else {
            return PrayerTimelineEntry(
                date: .now, locationName: nil, timeZone: .current, dayTimes: nil,
                currentPrayer: nil, currentPrayerDate: nil, nextPrayer: nil, nextPrayerDate: nil, verse: nil
            )
        }
        let today = PrayerTimelineEntry.sample()
        guard let start = today.dayTimes?.ordered.first(where: { $0.prayer == prayer })?.date else { return today }
        return withRamadanIfRequested(PrayerTimelineEntry.sample(at: start.addingTimeInterval(10 * 60)))
    }

    /// `-ramadan` verildiyse bugünü 8. gün sayan yapay bir Ramazan ile hedef eklenir (RM-T43).
    private static func withRamadanIfRequested(_ entry: PrayerTimelineEntry) -> PrayerTimelineEntry {
        guard ProcessInfo.processInfo.arguments.contains("-ramadan") else { return entry }
        let calculator = PrayerTimeCalculator(
            coordinates: Coordinates(latitude: 41.0082, longitude: 28.9784),
            timeZone: entry.timeZone
        )
        let today = CivilDate(entry.date, timeZone: entry.timeZone)
        let period = RamadanPeriod(hijriYear: 0, start: today.adding(days: -7), end: today.adding(days: 22), source: .ummAlQura)
        var copy = entry
        copy.ramadan = RamadanDisplay(
            snapshot: RamadanState.snapshot(at: entry.date, schedule: PrayerSchedule(calculator: calculator), period: period)
        )
        return copy
    }

    static func liveState(for entry: PrayerTimelineEntry) -> PrayerActivityAttributes.ContentState? {
        guard let name = entry.locationName, let next = entry.nextPrayer, let nextDate = entry.nextPrayerDate else {
            return nil
        }
        return .init(
            locationName: name,
            nextPrayer: next,
            nextPrayerDate: nextDate,
            currentPrayer: entry.currentPrayer,
            currentPrayerDate: entry.currentPrayerDate,
            verseSnippet: "",
            verseReference: "",
            ramadan: entry.ramadan,
            timeZoneIdentifier: entry.timeZone.identifier
        )
    }
}
#endif
