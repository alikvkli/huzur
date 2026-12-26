import VakitKit
import SwiftUI

/// Namaz, oruç, hatim ve zikirmatiği tek ekranda toplayan sekme (spec 021).
struct WorshipView: View {
    let model: AppModel
    @Binding var path: [WorshipRoute]

    @Environment(\.colorScheme) private var systemColorScheme

    private var hasLocation: Bool {
        model.settings.location != nil && model.todayTimes != nil && model.nextPrayer != nil
    }

    private var atmosphere: Atmosphere {
        guard hasLocation else { return .onboarding }
        return .forPrayer(model.currentPrayer?.prayer, colorScheme: systemColorScheme)
    }

    /// Vakitler ile aynı kural: gece vakitlerinde ekran açık temada da koyudur.
    private var effectiveColorScheme: ColorScheme {
        guard hasLocation, systemColorScheme == .light else { return .dark }
        switch model.currentPrayer?.prayer ?? .yatsi {
        case .imsak, .aksam, .yatsi: return .dark
        case .gunes, .ogle, .ikindi: return .light
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            WorshipRootView(model: model, atmosphere: atmosphere)
                .toolbarColorScheme(effectiveColorScheme, for: .navigationBar, .tabBar)
                .navigationDestination(for: WorshipRoute.self) { route in
                    destination(route)
                        .toolbarColorScheme(effectiveColorScheme, for: .tabBar)
                }
        }
        .environment(\.colorScheme, effectiveColorScheme)
    }

    @ViewBuilder
    private func destination(_ route: WorshipRoute) -> some View {
        switch route {
        case .prayer: PrayerTrackingView(model: model)
        case .fasting: FastingView(model: model)
        case .hatim: HatimView(model: model)
        case .dhikr: DhikrCounterView(model: model)
        }
    }
}

private struct WorshipRootView: View {
    /// Yalnızca son eylem geri alınır; ekrandan ayrılınca kalkar (IB-FR-016).
    private enum LastAction: Equatable {
        case fast(FastingActions.Completion)
        case juz(Int, hatim: UUID)
    }

    let model: AppModel
    let atmosphere: Atmosphere

    @Environment(FeatureTour.self) private var tour: FeatureTour?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lastAction: LastAction?
    @State private var isEnteringDebt = false
    @State private var isStartingHatim = false

    private var isLarge: Bool { dynamicTypeSize.isAccessibilitySize }
    private var title: String { PanelText.string("İbadet") }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let now = AppClock.adjust(context.date)
            let today = CivilDate(now, timeZone: model.activeTimeZone)
            let ramadanDay = model.isRamadanFeatureAvailable
                ? model.ramadanMode.calendar.period(containing: today)?.dayNumber(of: today)
                : nil
            let sections = model.worshipSections

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if isLarge {
                            Text(title)
                                .font(.largeTitle.bold())
                                .foregroundStyle(atmosphere.ink)
                                .accessibilityAddTraits(.isHeader)
                        }
                        Text(verbatim: dateLine(today: today, ramadanDay: ramadanDay))
                            .font(.subheadline)
                            .foregroundStyle(atmosphere.inkSecondary)
                            .padding(.bottom, 12)

                        ForEach(sections, id: \.self) { route in
                            section(route, now: now, today: today, ramadanDay: ramadanDay)
                                .tourTarget(tourStep(route, in: sections))
                                .id(route)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: lastAction)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: model.fasting)
                }
                .onChange(of: tour?.current, initial: true) { _, step in
                    if step == .dhikr { proxy.scrollTo(WorshipRoute.dhikr, anchor: .bottom) }
                }
            }
        }
        .atmosphereBackground(atmosphere)
        .tint(atmosphere.accent)
        .navigationTitle(isLarge ? "" : title)
        .navigationBarTitleDisplayMode(isLarge ? .inline : .large)
        .sensoryFeedback(.selection, trigger: model.tracking.log)
        .sensoryFeedback(.selection, trigger: model.fasting)
        .sensoryFeedback(.selection, trigger: model.hatim)
        .sheet(isPresented: $isEnteringDebt) {
            FastingDebtEditor(remaining: model.fasting.ledger.remaining, atmosphere: atmosphere) { count in
                model.updateFasting { $0.ledger.set(to: count) }
                lastAction = nil
            }
            .replaySuspended()
        }
        .sheet(isPresented: $isStartingHatim) {
            NavigationStack { HatimStartView(model: model) { _ in } }
                .replaySuspended()
        }
        .onDisappear { lastAction = nil }
        // Oruç ve hatim burada da işaretlenir; dokunma konumu işareti ele verir (IB-NFR-001).
        .replaySuspended()
    }

    private func dateLine(today: CivilDate, ramadanDay: Int?) -> String {
        let date = DayKey(today).hatimDate(model.activeTimeZone)
        guard let ramadanDay else { return date }
        return "\(date), " + PanelText.string("Ramazan'ın \(ramadanDay). günü", arguments: [.integer(ramadanDay)])
    }

    private func tourStep(_ route: WorshipRoute, in sections: [WorshipRoute]) -> FeatureTour.Step? {
        if route == .dhikr { return .dhikr }
        return route == sections.first ? .worship : nil
    }

    // MARK: - Bölümler

    @ViewBuilder
    private func section(_ route: WorshipRoute, now: Date, today: CivilDate, ramadanDay: Int?) -> some View {
        switch route {
        case .prayer: prayerSection(now: now, today: DayKey(today))
        case .fasting: fastingSection(now: now, today: today, isRamadan: ramadanDay != nil)
        case .hatim: hatimSection(today: DayKey(today), isRamadan: ramadanDay != nil)
        case .dhikr: dhikrSection
        }
    }

    private func prayerSection(now: Date, today: DayKey) -> some View {
        let qada = model.tracking.qada.total
        let schedule = model.settings.safeSchedule()
        let layout = isLarge ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return WorshipSection(
            route: .prayer,
            title: PanelText.string("Namaz"),
            detail: qada > 0 ? PanelText.string("\(qada) kaza", arguments: [.integer(qada)]) : nil,
            atmosphere: atmosphere
        ) {
            layout {
                ForEach(ObligatoryPrayer.allCases) { prayer in
                    WorshipPrayerMark(
                        prayer: prayer,
                        isMarked: model.tracking.log.isPerformed(prayer, on: today),
                        canMark: schedule.map { PrayerLog.canMark(prayer, on: today, now: now, schedule: $0) } ?? false,
                        atmosphere: atmosphere
                    ) {
                        model.toggleTrackedPrayer(prayer, on: today)
                    }
                }
            }
            // Dairelerin dış kenarı metin hizasına otursun.
            .padding(.horizontal, isLarge ? 0 : -10)
        }
    }

    private func fastingSection(now: Date, today: CivilDate, isRamadan: Bool) -> some View {
        let ledger = model.fasting.ledger
        let debt = PanelText.string("\(ledger.remaining) gün kaza", arguments: [.integer(ledger.remaining)])
        return WorshipSection(
            route: .fasting,
            title: PanelText.string("Oruç"),
            detail: isRamadan && ledger.remaining > 0 ? debt : nil,
            atmosphere: atmosphere
        ) {
            if isRamadan {
                VStack(alignment: .leading, spacing: 8) {
                    Text(PanelText.string("Bugün oruç tuttunuz mu?"))
                        .font(VakitFont.rowName)
                        .foregroundStyle(atmosphere.ink)
                    FastingTodayView(model: model, today: today, now: now, atmosphere: atmosphere)
                }
            } else if case .fast(let completion) = lastAction {
                WorshipRow(title: debt, button: PanelText.string("Geri al"), identifier: "worship.fasting.undo", atmosphere: atmosphere) {
                    FastingActions(model: model).undo([completion])
                    lastAction = nil
                }
            } else if ledger.remaining > 0 {
                WorshipRow(title: debt, button: PanelText.string("1 gün tuttum"), identifier: "worship.fasting.perform", atmosphere: atmosphere) {
                    lastAction = FastingActions(model: model).performOne().map(LastAction.fast)
                }
            } else if ledger.performedByYear.values.contains(where: { $0 > 0 }) {
                WorshipRow(title: PanelText.string("Kaza orucu borcunuz yok."), atmosphere: atmosphere)
            } else {
                WorshipRow(
                    title: PanelText.string("Kaza orucunuzu ekleyin"),
                    button: PanelText.string("Ekle"),
                    identifier: "worship.fasting.add",
                    atmosphere: atmosphere
                ) { isEnteringDebt = true }
            }
        }
    }

    @ViewBuilder
    private func hatimSection(today: DayKey, isRamadan: Bool) -> some View {
        if let item = model.featuredHatim(isRamadan: isRamadan) {
            let count = item.completed.count
            WorshipSection(
                route: .hatim,
                title: item.isRamadan ? PanelText.string("Mukabele") : PanelText.string("Hatim"),
                detail: PanelText.string("\(count) / 30", arguments: [.integer(count)]),
                atmosphere: atmosphere
            ) {
                VStack(spacing: 6) {
                    hatimRow(item, today: today)
                    WorshipProgressLine(fraction: Double(count) / Double(Hatim.juzCount), atmosphere: atmosphere)
                }
            }
        } else {
            WorshipSection(route: .hatim, title: PanelText.string("Hatim"), atmosphere: atmosphere) {
                WorshipRow(
                    title: PanelText.string("Kendi hızınızda bir hatim okuyun"),
                    button: PanelText.string("Başlat"),
                    identifier: "worship.hatim.start",
                    atmosphere: atmosphere
                ) { isStartingHatim = true }
            }
        }
    }

    @ViewBuilder
    private func hatimRow(_ item: Hatim, today: DayKey) -> some View {
        let calendar = model.ramadanMode.calendar
        let status = HatimPlan.status(for: item, today: today, calendar: calendar)
        let headline = status.headline(for: item, zone: model.activeTimeZone)
        if case .juz(let juz, hatim: item.id) = lastAction, item.completed.contains(juz) {
            WorshipRow(
                title: PanelText.string("\(juz). cüz okundu", arguments: [.integer(juz)]),
                button: PanelText.string("Geri al"),
                identifier: "worship.hatim.undo",
                atmosphere: atmosphere
            ) {
                model.updateHatim { $0.update(id: item.id) { $0.unmark([juz]) } }
                lastAction = nil
            }
        } else if item.isComplete {
            WorshipRow(title: headline, atmosphere: atmosphere) {
                NavigationLink(value: WorshipRoute.hatim) {
                    WorshipPill(title: PanelText.string("Hatmi bitir"), atmosphere: atmosphere)
                }
                .buttonStyle(.plain)
            }
        } else if let juz = HatimPlan.primaryJuz(for: item, today: today, calendar: calendar), !status.isGoalMet {
            // Kişisel hedef yalnızca sayıdır; düğmenin hangi cüzü işaretleyeceği yazılı olmalı.
            let next = PanelText.string("Sıradaki: \(juz). cüz", arguments: [.integer(juz)])
            WorshipRow(
                title: item.isRamadan ? headline : next,
                caption: item.isRamadan || headline == next ? nil : headline,
                button: PanelText.string("Okudum"),
                buttonLabel: PanelText.string("\(juz). cüzü okudum", arguments: [.integer(juz)]),
                identifier: "worship.hatim.read",
                atmosphere: atmosphere
            ) {
                model.updateHatim { $0.update(id: item.id) { $0.markRead(juz) } }
                lastAction = .juz(juz, hatim: item.id)
                if UIAccessibility.isVoiceOverRunning {
                    AccessibilityNotification.Announcement(
                        PanelText.string("\(juz). cüz okundu", arguments: [.integer(juz)])
                    ).post()
                }
            }
        } else {
            WorshipRow(title: headline, atmosphere: atmosphere)
        }
    }

    private var dhikrSection: some View {
        WorshipSection(route: .dhikr, title: PanelText.string("Zikirmatik"), atmosphere: atmosphere) {
            let dhikr = model.dhikr.selected
            WorshipRow(title: dhikr?.name ?? PanelText.string("Yeni zikir ekle"), caption: dhikr.map(dhikrCount), atmosphere: atmosphere) {
                NavigationLink(value: WorshipRoute.dhikr) {
                    WorshipPill(
                        title: dhikr == nil
                            ? PanelText.string("Ekle")
                            : (dhikr?.count == 0 ? PanelText.string("Başla") : PanelText.string("Devam et")),
                        atmosphere: atmosphere
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("worship.dhikr.open")
            }
        }
    }

    private func dhikrCount(_ dhikr: Dhikr) -> String {
        guard let target = dhikr.target, target > 0 else { return dhikr.count.formatted() }
        return "\(dhikr.count.formatted()) / \(target.formatted())"
    }
}

private extension HatimStatus {
    var isGoalMet: Bool {
        if case .active(let day) = self { return day.todayRemaining == 0 }
        return false
    }
}
