import VakitKit
import SwiftUI

struct HomeView: View {
    let model: AppModel
    /// Vakitler sekmesi seçili mi; değilse gökyüzü animasyonu durur.
    let isSelected: Bool
    @Binding var showingReligiousDays: Bool
    @Binding var showingFasting: Bool
    @Binding var showingHatim: Bool
    let openGreetings: (String) -> Void

    @Environment(FeatureTour.self) private var tour: FeatureTour?
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var heroClockSize: CGFloat = VakitFont.heroClockSize

    @State private var showingCityPicker = false
    @State private var showingQibla = QiblaDebug.openOnLaunch
    @State private var showingFavorites = false
    @State private var isOnScreen = true

    private var hasLocation: Bool {
        model.settings.location != nil && model.todayTimes != nil && model.nextPrayer != nil
    }

    private var currentPrayer: Prayer? {
        SkyDebug.forcedPhase?.representativePrayer ?? model.currentPrayer?.prayer
    }

    private var isSkyVisible: Bool {
        isSelected && isOnScreen && !showingCityPicker && !showingQibla && !showingFavorites && !showingReligiousDays && !showingFasting && !showingHatim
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
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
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
                    .onChange(of: tour?.current) { _, step in
                        if step == .tracking {
                            withAnimation { proxy.scrollTo(FeatureTour.Step.tracking, anchor: .center) }
                        }
                    }
                }
                .onChange(of: context.date) { _, newDate in
                    model.refreshDerivedState(now: AppClock.adjust(newDate))
                }
            }
            .background {
                if hasLocation {
                    SkyLayer(
                        phase: SkyPhase(currentPrayer: currentPrayer),
                        appearance: systemColorScheme == .dark ? .dark : .light,
                        isVisible: isSkyVisible
                    )
                    .ignoresSafeArea()
                }
            }
            .atmosphereBackground(atmosphere)
            .replayScreen("/home")
            .onAppear { isOnScreen = true }
            .onDisappear { isOnScreen = false }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: atmosphereTransitionKey)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    cityButton
                        .tourTarget(.city)
                }
                .standaloneGlassToolbarItem()

                if model.remote.flags.qibla {
                    ToolbarItem(placement: .topBarTrailing) {
                        toolbarButton("Kıble", systemImage: "safari", id: "home.qibla") {
                            showingQibla = true
                        }
                        .tourTarget(.qibla)
                    }
                }
            }
            .toolbarColorScheme(effectiveColorScheme, for: .navigationBar)
            .toolbarColorScheme(effectiveColorScheme, for: .tabBar)
            .navigationDestination(isPresented: $showingReligiousDays) {
                ReligiousDaysView(model: model, atmosphere: atmosphere, openGreetings: openGreetings)
            }
            .navigationDestination(isPresented: $showingFasting) {
                FastingView(model: model)
            }
            .navigationDestination(isPresented: $showingHatim) {
                HatimView(model: model)
            }
        }
        .environment(\.colorScheme, effectiveColorScheme)
        .sheet(isPresented: Binding(
            get: { showingFavorites && model.remote.flags.favorites },
            set: { showingFavorites = $0 }
        )) {
            DailyFavoritesView(model: model, atmosphere: atmosphere)
        }
        .sheet(isPresented: $showingCityPicker) {
            CityPickerView(cities: model.cityItems, selectedLocationName: model.settings.location?.name) { city in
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
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(20))
                guard !Task.isCancelled else { break }
                model.refreshDerivedState(now: AppClock.now)
            }
        }
    }

    @ViewBuilder
    private var cityButton: some View {
        if let cityName = model.settings.location?.name {
            Button {
                showingCityPicker = true
            } label: {
                HStack(spacing: 5) {
                    Text(cityName)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 0.65 : 1)
                        .frame(maxWidth: 132)
                        .replayMasked()
                    Image(systemName: "chevron.down")
                        .font(.caption2.weight(.semibold))
                        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(atmosphere.ink)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .fixedSize(horizontal: true, vertical: false)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .glassCapsule()
            .accessibilityIdentifier("home.city")
            .accessibilityLabel(PanelText.string("Şehir: \(cityName)", arguments: [.text("\(cityName)")]))
            .accessibilityHint(PanelText.string("Şehri değiştirmek için dokunun"))
        }
    }

    private func toolbarButton(
        _ title: LocalizedStringResource,
        systemImage: String,
        id: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .foregroundStyle(atmosphere.ink)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .toolbarGlassIconButton()
        .accessibilityLabel(PanelText.string(title))
        .accessibilityIdentifier(id)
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

        if model.remote.flags.kerahat,
           let schedule = model.settings.schedule(),
           let minutes = model.remote.kerahatCalculator.status(at: now, schedule: schedule).remainingMinutes(at: now) {
            Text(PanelText.string("Kerahat vakti · bitişe \(minutes) dk", arguments: [.integer(minutes)]))
                .font(VakitFont.sectionLabel)
                .foregroundStyle(atmosphere.inkSecondary)
                .accessibilityIdentifier("home.kerahat")
                .padding(.top, 12)
        }

        greetingSuggestion(now: now)

        if let verse = model.todayVerse {
            DailyTextSection(
                PanelText.string("Günün ayeti"),
                item: verse,
                model: model,
                atmosphere: atmosphere,
                openFavorites: { showingFavorites = true }
            )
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

            DailyTextSection(
                PanelText.string("Günün hadisi"),
                item: hadith,
                model: model,
                atmosphere: atmosphere,
                openFavorites: model.todayVerse == nil ? { showingFavorites = true } : nil
            )
            .padding(.top, model.todayVerse != nil ? 32 : 40)
        }

        if let dua = model.todayDua {
            DailyTextSection(dua.title, item: dua, model: model, atmosphere: atmosphere)
                .padding(.top, 40)
        }
    }

    /// Cuma ya da tarihli tebrik günlerinde tek satır; bildirim yok (sözleşme §9.3).
    @ViewBuilder
    private func greetingSuggestion(now: Date) -> some View {
        if model.remote.flags.greetings, model.remote.flags.greetingSuggestions,
           let (category, name) = suggestedGreeting(now: now) {
            GreetingSuggestionRow(categoryName: name, atmosphere: atmosphere) {
                openGreetings(category)
            }
            .padding(.top, 20)
        }
    }

    private func suggestedGreeting(now: Date) -> (key: String, name: String)? {
        let feed = GreetingFeed(bundle: model.remote.greetings, now: now)
        guard let key = feed.suggestedCategory,
              let name = feed.categories.first(where: { $0.key == key })?.name else { return nil }
        return (key, name)
    }

    private func heroSection(next: (prayer: Prayer, date: Date), now: Date) -> some View {
        let clockText = PrayerTimeFormat.clockString(for: next.date, timeZone: model.activeTimeZone)
        let remainingText = RemainingTimeFormatter.string(from: now, to: next.date)
        let spokenRemaining = RemainingTimeFormatter.accessibilityString(from: now, to: next.date)

        return VStack(alignment: .leading, spacing: 6) {
            Text(PanelText.string("Sıradaki vakit"))
                .font(VakitFont.heroLabel)
                .foregroundStyle(atmosphere.inkSecondary)

            Text(next.prayer.displayName)
                .font(VakitFont.heroName)
                .foregroundStyle(atmosphere.ink)

            Text(clockText)
                .font(VakitFont.heroClock(size: heroClockSize))
                .foregroundStyle(atmosphere.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            Text(remainingText)
                .font(VakitFont.remaining)
                .foregroundStyle(atmosphere.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(PanelText.string("Sıradaki vakit \(next.prayer.displayName), saat \(clockText), \(spokenRemaining)", arguments: [.text("\(next.prayer.displayName)"), .text("\(clockText)"), .text("\(spokenRemaining)")]))
        .accessibilityIdentifier("home.nextPrayer")
    }

    private func prayerListSection(today: DayPrayerTimes, now: Date) -> some View {
        let current = currentPrayer
        let day = DayKey(date: now, timeZone: model.activeTimeZone)

        return VStack(alignment: .leading, spacing: 0) {
            prayerDateLine(now: now)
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

            let showsPrayerTracking = model.remote.flags.tracking && model.tracking.enabled
            if showsPrayerTracking {
                NavigationLink {
                    PrayerTrackingView(model: model)
                } label: {
                    PrayerTrackingLinkLabel(title: PanelText.string("Namaz takibi"), atmosphere: atmosphere)
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }

            if model.isFastingAvailable {
                Button {
                    showingFasting = true
                } label: {
                    PrayerTrackingLinkLabel(title: PanelText.string("Oruç takibi"), atmosphere: atmosphere)
                }
                .buttonStyle(.plain)
                .padding(.top, showsPrayerTracking ? 0 : 4)
                .accessibilityIdentifier("home.fasting")
            }

            if model.isHatimAvailable {
                Button {
                    showingHatim = true
                } label: {
                    PrayerTrackingLinkLabel(title: PanelText.string("Hatim"), atmosphere: atmosphere)
                }
                .buttonStyle(.plain)
                .padding(.top, showsPrayerTracking || model.isFastingAvailable ? 0 : 4)
                .accessibilityIdentifier("home.hatim")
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

            if model.remote.flags.tracking && model.tracking.enabled {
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
                    .tourTarget(prayer == .imsak ? .tracking : nil)
                    .id(prayer == .imsak ? FeatureTour.Step.tracking : nil)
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
                        .font(VakitFont.rowName)
                        .fontWeight(isCurrent ? .semibold : .regular)
                        .foregroundStyle(atmosphere.ink)

                    Spacer(minLength: 16)

                    Text(timeString)
                        .font(VakitFont.rowTime)
                        .fontWeight(isCurrent ? .semibold : .regular)
                        .foregroundStyle(atmosphere.ink)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(prayer.displayName)
                        .font(VakitFont.rowName)
                        .fontWeight(isCurrent ? .semibold : .regular)
                        .foregroundStyle(atmosphere.ink)

                    Text(timeString)
                        .font(VakitFont.rowTime)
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
            return PanelText.string("\(prayer.displayName), saat \(timeString), şu anki vakit", arguments: [.text("\(prayer.displayName)"), .text("\(timeString)")])
        }
        if isPast {
            return PanelText.string("\(prayer.displayName), saat \(timeString), geçti", arguments: [.text("\(prayer.displayName)"), .text("\(timeString)")])
        }
        return PanelText.string("\(prayer.displayName), saat \(timeString)", arguments: [.text("\(prayer.displayName)"), .text("\(timeString)")])
    }

    private var emptyStateContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(PanelText.string("Şehrinizi seçin"))
                .font(VakitFont.heroName)
                .foregroundStyle(atmosphere.ink)
                .fixedSize(horizontal: false, vertical: true)

            Text(PanelText.string("Vakitleri hesaplamak için bulunduğunuz yeri ya da bir şehri seçin."))
                .font(.body)
                .foregroundStyle(atmosphere.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                showingCityPicker = true
            } label: {
                Text(PanelText.string("Şehir seçin"))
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

    @ViewBuilder
    private func prayerDateLine(now: Date) -> some View {
        if let calendar = model.remote.religiousDaysCalendar(at: now) {
            let gregorian = formattedDateLine(for: now, timeZone: ReligiousDaysCalendar.timeZone)
            let hijri = calendar.hijriDate(for: calendar.today)
            Button {
                showingReligiousDays = true
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(PanelText.string("\(gregorian) · \(hijri)", arguments: [.text(gregorian), .text(hijri)]))
                            .font(VakitFont.reference)
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(atmosphere.inkSecondary)

                    if let nearest = calendar.nearest, nearest.daysUntil <= 14 {
                        Label(nearest.upcomingText(copy: model.remote.remoteCopy), systemImage: "moon")
                            .font(VakitFont.remaining.weight(.medium))
                            .foregroundStyle(atmosphere.ink)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(PanelText.string("Dini günleri aç"))
            .accessibilityIdentifier("home.religiousDays")
        } else {
            Text(formattedDateLine(for: now, timeZone: model.activeTimeZone))
                .font(VakitFont.reference)
                .foregroundStyle(atmosphere.inkSecondary)
                .accessibilityIdentifier("home.prayerDate")
        }
    }

    private func formattedDateLine(for date: Date, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.timeZone = timeZone
        formatter.dateFormat = "d MMMM EEEE"
        return formatter.string(from: date)
    }
}
