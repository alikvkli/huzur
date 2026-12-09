import HuzurKit
import SwiftUI

struct HomeView: View {
    let model: AppModel

    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var heroClockSize: CGFloat = HuzurFont.heroClockSize

    @State private var showingSettings = false
    @State private var showingCityPicker = false
    @State private var showingQibla = QiblaDebug.openOnLaunch
    @State private var showingDhikr = false

    private var hasLocation: Bool {
        model.settings.location != nil && model.todayTimes != nil && model.nextPrayer != nil
    }

    private var currentPrayer: Prayer? {
        model.currentPrayer?.prayer
    }

    private var atmosphere: Atmosphere {
        guard hasLocation else { return .onboarding }
        return Atmosphere.forPrayer(currentPrayer, colorScheme: systemColorScheme)
    }

    private var effectiveColorScheme: ColorScheme {
        guard hasLocation else { return .dark }
        if systemColorScheme == .dark { return .dark }
        switch currentPrayer ?? .yatsi {
        case .imsak, .aksam, .yatsi:
            return .dark
        case .gunes, .ogle, .ikindi:
            return .light
        }
    }

    private var atmosphereTransitionKey: String {
        guard hasLocation else { return "empty" }
        let prayerKey = currentPrayer?.rawValue ?? "none"
        let ramadanKey: String = if let ramadan = model.ramadanSnapshot {
            ramadan.target?.kind.rawValue ?? "active"
        } else {
            "off"
        }
        return "\(prayerKey)-\(ramadanKey)"
    }

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { context in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        topBar

                        if hasLocation {
                            populatedContent(now: AppClock.adjust(context.date))
                        } else {
                            emptyStateContent
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
                    .padding(.bottom, 40)
                }
                .onChange(of: context.date) { _, newDate in
                    model.refreshDerivedState(now: AppClock.adjust(newDate))
                }
            }
            .atmosphereBackground(atmosphere)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: atmosphereTransitionKey)
            .toolbar(.hidden, for: .navigationBar)
            .toolbarColorScheme(effectiveColorScheme, for: .navigationBar)
        }
        .environment(\.colorScheme, effectiveColorScheme)
        .sheet(isPresented: $showingSettings) {
            NavigationStack {
                SettingsView(model: model)
            }
            .environment(\.colorScheme, systemColorScheme)
        }
        .sheet(isPresented: $showingCityPicker) {
            CityPickerView(selectedLocationName: model.settings.location?.name) { city in
                model.selectCity(city)
            }
            .environment(\.colorScheme, systemColorScheme)
        }
        .sheet(isPresented: Binding(
            get: { showingQibla && model.remote.flags.qibla },
            set: { showingQibla = $0 }
        )) {
            QiblaView(model: model)
                .presentationDetents([.large])
                .environment(\.colorScheme, systemColorScheme)
        }
        .fullScreenCover(isPresented: Binding(
            get: { showingDhikr && model.remote.flags.dhikr },
            set: { showingDhikr = $0 }
        )) {
            DhikrCounterView(model: model)
                .environment(\.colorScheme, systemColorScheme)
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(20))
                guard !Task.isCancelled else { break }
                model.refreshDerivedState(now: AppClock.now)
            }
        }
    }

    private var topBar: some View {
        HStack(alignment: .center, spacing: 12) {
            if let cityName = model.settings.location?.name {
                Button {
                    showingCityPicker = true
                } label: {
                    HStack(spacing: 5) {
                        Text(cityName)
                            .font(.subheadline.weight(.medium))
                            // Erişilebilirlik boyutlarında uzun şehir adı kesilmek yerine ikinci satıra geçer.
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        Image(systemName: "chevron.down")
                            .font(.caption2.weight(.semibold))
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(atmosphere.ink)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Şehir: \(cityName)")
                .accessibilityHint("Şehri değiştirmek için dokunun")
            }

            Spacer(minLength: 8)

            if model.remote.flags.dhikr {
                Button {
                    showingDhikr = true
                } label: {
                    Image(systemName: "circle.dotted")
                        .font(.body)
                        .foregroundStyle(atmosphere.ink)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Zikirmatik")
                .accessibilityIdentifier("home.dhikr")
            }

            // RC-FR-030: kıble uzaktan kapatılabilir; bayrak yalnızca düğmeyi gizler.
            if model.remote.flags.qibla {
                Button {
                    showingQibla = true
                } label: {
                    Image(systemName: "location.north.line")
                        .font(.body)
                        .foregroundStyle(atmosphere.ink)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Kıble")
                .accessibilityIdentifier("home.qibla")
            }

            Button {
                showingSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.body)
                    .foregroundStyle(atmosphere.ink)
                    .frame(width: 44, height: 44, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ayarlar")
        }
    }

    /// Güncelleme notu ve duyuru: tek satır, kapatılabilir; ikisi birden varsa önce güncelleme notu (RC-FR-031, 035).
    @ViewBuilder
    private func noticeRows(now: Date) -> some View {
        let notice = model.updateNotice
        let announcement = model.announcement(at: now)
        if notice != nil || announcement != nil {
            VStack(alignment: .leading, spacing: 0) {
                if let notice {
                    UpdateNoteRow(notice: notice, atmosphere: atmosphere) {
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                            model.dismissUpdateNotice()
                        }
                    }
                }
                if let announcement {
                    AnnouncementRow(announcement: announcement, atmosphere: atmosphere) {
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                            model.dismissAnnouncement(announcement.id)
                        }
                    }
                }
            }
            .padding(.top, 16)
        }
    }

    @ViewBuilder
    private func populatedContent(now: Date) -> some View {
        noticeRows(now: now)

        // RM-FR-020: Ramazan modu etkinse kahraman alanı Ramazan hedefini gösterir.
        if let ramadan = model.ramadanSnapshot {
            RamadanHomeSection(model: model, snapshot: ramadan, atmosphere: atmosphere, now: now)
                .padding(.top, 32)
        }

        if model.ramadanSnapshot?.target == nil, let next = model.nextPrayer {
            heroSection(next: next, now: now)
                .padding(.top, 32)
        }

        if let today = model.todayTimes {
            prayerListSection(today: today, now: now)
                .padding(.top, 36)
        }

        if let verse = model.todayVerse {
            DailyTextSection(item: verse, atmosphere: atmosphere)
                .padding(.top, 40)
        }

        if let hadith = model.todayHadith {
            if model.todayVerse != nil {
                Rectangle()
                    .fill(atmosphere.separator)
                    .frame(height: 0.5)
                    .padding(.top, 32)
                    .accessibilityHidden(true)
            }

            DailyTextSection(item: hadith, atmosphere: atmosphere)
                .padding(.top, model.todayVerse != nil ? 32 : 40)
        }
    }

    private func heroSection(next: (prayer: Prayer, date: Date), now: Date) -> some View {
        let clockText = PrayerTimeFormat.clockString(for: next.date, timeZone: model.activeTimeZone)
        let remainingText = RemainingTimeFormatter.string(from: now, to: next.date)

        return VStack(alignment: .leading, spacing: 6) {
            Text("Sıradaki vakit")
                .font(HuzurFont.heroLabel)
                .foregroundStyle(atmosphere.inkSecondary)

            Text(next.prayer.displayName)
                .font(HuzurFont.heroName)
                .foregroundStyle(atmosphere.ink)

            Text(clockText)
                .font(HuzurFont.heroClock(size: heroClockSize))
                .foregroundStyle(atmosphere.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            Text(remainingText)
                .font(HuzurFont.remaining)
                .foregroundStyle(atmosphere.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Sıradaki vakit \(next.prayer.displayName), saat \(clockText), \(remainingText)")
        .accessibilityIdentifier("home.nextPrayer")
    }

    private func prayerListSection(today: DayPrayerTimes, now: Date) -> some View {
        let current = currentPrayer
        let day = DayKey(date: now, timeZone: model.activeTimeZone)

        return VStack(alignment: .leading, spacing: 0) {
            Text(formattedDateLine(for: now))
                .font(.footnote)
                .foregroundStyle(atmosphere.inkSecondary)
                .padding(.bottom, 10)

            Rectangle()
                .fill(atmosphere.separator)
                .frame(height: 0.5)
                .accessibilityHidden(true)

            ForEach(today.ordered, id: \.prayer) { entry in
                let isCurrent = (current == entry.prayer)
                let isPast = (entry.date < now) && !isCurrent
                let timeString = PrayerTimeFormat.clockString(for: entry.date, timeZone: model.activeTimeZone)

                prayerRow(
                    prayer: entry.prayer,
                    timeString: timeString,
                    isCurrent: isCurrent,
                    isPast: isPast,
                    day: day,
                    canMark: entry.date <= now
                )

                Rectangle()
                    .fill(atmosphere.separator)
                    .frame(height: 0.5)
                    .accessibilityHidden(true)
            }

            if model.tracking.enabled {
                NavigationLink {
                    PrayerTrackingView(model: model)
                } label: {
                    PrayerTrackingLinkLabel(title: "Namaz takibi", atmosphere: atmosphere)
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
        }
    }

    private func prayerRow(
        prayer: Prayer,
        timeString: String,
        isCurrent: Bool,
        isPast: Bool,
        day: DayKey,
        canMark: Bool
    ) -> some View {
        HStack(spacing: 10) {
            prayerRowDetails(prayer: prayer, timeString: timeString, isCurrent: isCurrent, isPast: isPast)

            if model.tracking.enabled {
                if let trackedPrayer = ObligatoryPrayer(prayer) {
                    PrayerMarkButton(
                        prayer: trackedPrayer,
                        isMarked: model.tracking.log.isPerformed(trackedPrayer, on: day),
                        canMark: canMark,
                        atmosphere: atmosphere
                    ) {
                        model.toggleTrackedPrayer(trackedPrayer, on: day)
                    }
                    .accessibilityIdentifier("home.prayerRow.\(prayer.rawValue).check")
                } else {
                    Color.clear
                        .frame(width: PrayerMarkButton.hitSize, height: PrayerMarkButton.hitSize)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    private func prayerRowDetails(
        prayer: Prayer,
        timeString: String,
        isCurrent: Bool,
        isPast: Bool
    ) -> some View {
        HStack(spacing: 10) {
            if isCurrent {
                Rectangle()
                    .fill(atmosphere.accent)
                    .frame(width: 3)
                    .padding(.vertical, 8)
                    .accessibilityHidden(true)
            }

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    Text(prayer.displayName)
                        .font(HuzurFont.rowName)
                        .fontWeight(isCurrent ? .semibold : .regular)
                        .foregroundStyle(atmosphere.ink)

                    Spacer(minLength: 16)

                    Text(timeString)
                        .font(HuzurFont.rowTime)
                        .fontWeight(isCurrent ? .semibold : .regular)
                        .foregroundStyle(atmosphere.ink)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(prayer.displayName)
                        .font(HuzurFont.rowName)
                        .fontWeight(isCurrent ? .semibold : .regular)
                        .foregroundStyle(atmosphere.ink)

                    Text(timeString)
                        .font(HuzurFont.rowTime)
                        .fontWeight(isCurrent ? .semibold : .regular)
                        .foregroundStyle(atmosphere.ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 10)
        }
        .frame(minHeight: 44)
        .opacity(isPast ? 0.5 : 1.0)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(rowAccessibilityLabel(prayer: prayer, timeString: timeString, isCurrent: isCurrent, isPast: isPast))
        .accessibilityIdentifier("home.prayerRow.\(prayer.rawValue)")
    }

    private func rowAccessibilityLabel(prayer: Prayer, timeString: String, isCurrent: Bool, isPast: Bool) -> String {
        if isCurrent {
            return String(localized: "\(prayer.displayName), saat \(timeString), şu anki vakit")
        }
        if isPast {
            return String(localized: "\(prayer.displayName), saat \(timeString), geçti")
        }
        return String(localized: "\(prayer.displayName), saat \(timeString)")
    }

    private var emptyStateContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Şehrinizi seçin")
                .font(HuzurFont.heroName)
                .foregroundStyle(atmosphere.ink)
                .fixedSize(horizontal: false, vertical: true)

            Text("Vakitleri hesaplamak için bulunduğunuz yeri ya da bir şehri seçin.")
                .font(.body)
                .foregroundStyle(atmosphere.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                showingCityPicker = true
            } label: {
                Text("Şehir seçin")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(atmosphere.onAccent)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .padding(.horizontal, 16)
                    .background(
                        atmosphere.accent,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .padding(.top, 8)
        }
        .padding(.top, 48)
    }

    private func formattedDateLine(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.timeZone = model.activeTimeZone
        formatter.dateFormat = "d MMMM EEEE"
        return formatter.string(from: date)
    }
}

private struct DailyTextSection: View {
    let item: DailyItem
    let atmosphere: Atmosphere

    private var sectionLabel: String {
        item.kind == .ayet ? String(localized: "Günün ayeti") : String(localized: "Günün hadisi")
    }

    private var sharePayload: String {
        "“\(item.text)”\n\(item.reference)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(sectionLabel)
                .font(HuzurFont.sectionLabel)
                .foregroundStyle(atmosphere.inkSecondary)
                .accessibilityAddTraits(.isHeader)

            Text(item.text)
                .font(HuzurFont.verse)
                .foregroundStyle(atmosphere.ink)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    referenceText
                    Spacer(minLength: 12)
                    shareButton
                }

                VStack(alignment: .leading, spacing: 8) {
                    referenceText
                    shareButton
                }
            }
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    private var referenceText: some View {
        Text(item.reference)
            .font(HuzurFont.reference)
            .foregroundStyle(atmosphere.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var shareButton: some View {
        ShareLink(item: sharePayload) {
            Text("Paylaş")
                .font(.footnote.weight(.medium))
                .foregroundStyle(atmosphere.ink)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(sectionLabel) metnini paylaş")
    }
}
