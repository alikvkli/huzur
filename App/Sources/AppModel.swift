import Foundation
import VakitKit
import Network
import Observation
import UIKit
import WidgetKit

@MainActor
@Observable
public final class AppModel {
    public private(set) var settings: UserSettings
    var appearance: AppAppearance {
        didSet { store.appearance = appearance }
    }
    public private(set) var dhikr: DhikrState
    public private(set) var tracking: TrackingState
    public private(set) var fasting: FastingState
    public private(set) var hatim: HatimState
    public private(set) var todayTimes: DayPrayerTimes?
    public private(set) var currentPrayer: (prayer: Prayer, date: Date)?
    public private(set) var nextPrayer: (prayer: Prayer, date: Date)?
    /// Ramazan modu etkinse anlık durum; değilse `nil`. (RM-FR-004, RM-FR-020)
    public private(set) var ramadanSnapshot: RamadanSnapshot?
    /// İmsakiyesi gösterilebilecek Ramazan: süren ya da 30 gün içinde başlayan. (RM-FR-010)
    public private(set) var imsakiyePeriod: RamadanPeriod?
    public private(set) var todayVerse: DailyItem?
    public private(set) var todayHadith: DailyItem?
    public private(set) var todayDua: DailyItem?
    private(set) var dailyFavorites: [DailyItem]
    public private(set) var healthSnapshot: NotificationHealthSnapshot = .initial
    /// "Alarm olarak çal" açık vakitler (iOS 26+). (AK-FR-002)
    public private(set) var alarmPrayers: Set<Prayer> = AlarmPreferences.load()
    public private(set) var plannedNotificationsCount: Int = 0
    public private(set) var isRescheduling = false
    /// Tamamlanan yeniden planlama sayısı; UI testleri yeniden planlamayı gözlemlemek için kullanır (#25).
    public private(set) var rescheduleCount: Int = 0
    #if DEBUG
    /// Birleştirme penceresinde bekleyen ya da çalışmakta olan yeniden planlama görevlerinin sayısı.
    var activeOrPendingRescheduleCount: Int = 0
    #endif

    /// Tebrikler ekranının açacağı kategori; ekran uyguladıktan sonra `nil` yapar (TB-FR-060).
    var pendingGreetingCategory: String?

    private(set) var bootstrap: RemoteBootstrapState

    /// Etkin uzak değerler geçerli önbellekten gelir (RC-FR-023, RC-FR-025).
    public private(set) var remote: EffectiveRemoteConfig
    /// Ayarlar'daki "Anonim kullanım istatistiği" anahtarı (RC-FR-054).
    public private(set) var metricsEnabled: Bool
    /// "Uygulama iyileştirme verileri" anahtarı (spec 018).
    private(set) var sessionReplayEnabled: Bool
    /// Kapatılan duyuru kimlikleri (RC-FR-035).
    public private(set) var dismissedAnnouncementIDs: Set<String>
    /// Kapatılan güncelleme notunun sürüm eşiği (RC-FR-031).
    private var dismissedUpdateNoteVersion: String?

    public let locationService: LocationService

    @ObservationIgnored
    private let store: SettingsStore
    @ObservationIgnored
    private let dhikrStore: DhikrStore
    @ObservationIgnored
    private let trackingStore: TrackingStore
    @ObservationIgnored
    private let fastingStore: FastingStore
    private let hatimStore: HatimStore
    let hatimGroups: HatimGroupModel
    @ObservationIgnored
    private let dailyFavoritesStore: DailyFavoritesStore
    @ObservationIgnored
    private let scheduler: NotificationScheduler
    @ObservationIgnored
    private var coalescedRescheduleTask: Task<Void, Never>?
    @ObservationIgnored
    private var remoteObservationTask: Task<Void, Never>?
    @ObservationIgnored
    private var lastForegroundAt: Date?
    @ObservationIgnored
    private var bootstrapMonitor: NWPathMonitor?
    @ObservationIgnored
    private var bootstrapNetworkAvailable: Bool?
    @ObservationIgnored
    private var bootstrapDownload: Task<Void, Never>?
    @ObservationIgnored
    private var bootstrapRetry: Task<Void, Never>?

    init(
        store: SettingsStore = SettingsStore(),
        scheduler: NotificationScheduler = .shared,
        locationService: LocationService? = nil,
        dhikrStore: DhikrStore = DhikrStore(),
        trackingStore: TrackingStore = TrackingStore(),
        fastingStore: FastingStore = FastingStore(),
        hatimStore: HatimStore = HatimStore(),
        hatimGroups: HatimGroupModel? = nil,
        dailyFavoritesStore: DailyFavoritesStore = DailyFavoritesStore()
    ) {
        self.store = store
        self.appearance = store.appearance
        self.dhikrStore = dhikrStore
        self.trackingStore = trackingStore
        self.fastingStore = fastingStore
        self.hatimStore = hatimStore
        self.hatimGroups = hatimGroups ?? AppRemote.makeHatimGroups()
        self.dailyFavoritesStore = dailyFavoritesStore
        self.dailyFavorites = dailyFavoritesStore.load()
        self.scheduler = scheduler
        let remote = AppRemote.loadEffective()
        var loaded = store.load(calc: remote.calc)
        self.remote = remote
        self.bootstrap = RemoteBootstrapState(cacheReady: remote.isReady)
        #if DEBUG
        if let preview = UITestSupport.bootstrapPreview {
            self.bootstrap = preview.makeState()
        }
        #endif
        PanelText.update(remote.remoteCopy)
        self.metricsEnabled = AppRemote.metricsEnabled
        self.sessionReplayEnabled = SessionRecording.isEnabled
        self.dismissedAnnouncementIDs = RemoteDismissals.announcementIDs
        self.dismissedUpdateNoteVersion = RemoteDismissals.updateNoteVersion
        // Listeden seçilmiş eski şehir kaydına plaka kodu ekle; önbellekte düzeltme varsa uygula (RC-FR-036).
        if let migrated = CityCorrection.migratingPlateCode(loaded.location, cities: remote.cities?.items ?? []) {
            loaded.location = migrated
        }
        if let corrected = CityCorrection.corrected(loaded.location, remote: remote) {
            loaded.location = corrected
        }
        // İlk açılışta üretilen rastgele `contentSeed`'i kalıcılaştır ki App ve Widget aynı içeriği seçsin.
        store.save(loaded)
        self.settings = loaded

        let storedDhikr = dhikrStore.load()
        var dhikr = storedDhikr
        // Boş katalog (ör. tüm kayıtlar elendi) yerleşik zikirleri silmesin.
        if let catalog = remote.dhikr?.catalog, !catalog.entries.isEmpty {
            catalog.sync(into: &dhikr)
            if dhikr != storedDhikr { dhikrStore.save(dhikr) }
        }
        self.dhikr = dhikr
        let now = AppClock.now
        let today = DayKey(date: now, timeZone: loaded.location?.timeZone ?? .current)
        self.tracking = trackingStore.load(today: today)

        let storedFasting = fastingStore.load()
        var initialFasting = storedFasting
        initialFasting.prune(today: today, calendar: remote.ramadanMode(settings: loaded).calendar)
        if initialFasting != storedFasting {
            fastingStore.save(initialFasting)
        }
        self.fasting = initialFasting
        self.hatim = hatimStore.load()

        let locService = locationService ?? LocationService()
        locService.cities = remote.cities?.items ?? []
        locService.isLocationEnabled = remote.isReady
        locService.setBaseline(loaded.location?.coordinates)
        self.locationService = locService

        refreshDerivedState(now: now)
        self.hatimGroups.didChange = { [weak self] in self?.scheduleCoalescedReschedule() }

        locService.onLocationEmitted = { [weak self] newLocation in
            guard let self else { return }
            self.updateSettings { settings in
                settings.location = newLocation
            }
        }
    }

    public var cityItems: [TurkishCity] {
        remote.cities?.items ?? []
    }

    public var activeTimeZone: TimeZone {
        settings.location?.timeZone ?? .current
    }

    public var needsOnboarding: Bool {
        !settings.onboardingCompleted || settings.location == nil
    }

    /// Birleşik Ramazan dönemleriyle mod; ayarlar ekranı bayraktan bağımsız kullanır.
    public var ramadanMode: RamadanMode { remote.ramadanMode(settings: settings) }

    /// Uzak onaylarla açılmış Ramazan metinleri (RC-FR-034).
    public var ramadanCopy: RamadanCopy { remote.ramadanCopy }

    /// Ramazan özelliği uzaktan kapatılmadıysa `true` (RC-FR-030).
    public var isRamadanFeatureAvailable: Bool { remote.flags.ramadanMode }

    /// Oruç takibi özelliği uzaktan ve kullanıcı ayarında açıksa `true` (KO-FR-001, 003).
    public var isFastingAvailable: Bool { remote.flags.tracking && fasting.enabled }
    public var isHatimAvailable: Bool { remote.flags.tracking && hatim.enabled }

    /// HG-NFR-010, 011: Bayrak eksikse ya da hatim takibi kapalıysa gruplar görünmez ve istek atılmaz.
    /// Onaylı Kur'an metni; bayrak kapalıysa ya da onaylı metin yoksa `nil` (sözleşme §13.3).
    var quranEdition: QuranBundle.Edition? { remote.flags.quranReader ? remote.quran?.edition : nil }

    var isHatimGroupAvailable: Bool { isHatimAvailable && remote.flags.hatimGroups && hatimGroups.isConfigured }

    public func refreshDerivedState(now: Date = AppClock.now) {
        let timeZone = activeTimeZone
        let selector = DailyContentSelector(seed: settings.contentSeed, timeZone: timeZone, remote: remote)
        todayVerse = remote.flags.dailyContent ? selector.item(.ayet, on: now) : nil
        todayHadith = remote.flags.dailyContent ? selector.item(.hadis, on: now) : nil
        todayDua = remote.flags.dailyContent ? selector.item(.dua, on: now) : nil

        if let schedule = settings.safeSchedule() {
            todayTimes = schedule.day(now)
            currentPrayer = schedule.current(at: now)
            nextPrayer = schedule.next(after: now)
            let mode = remote.activeRamadanMode(settings: settings)
            ramadanSnapshot = mode?.snapshot(at: now, schedule: schedule)
            imsakiyePeriod = mode?.imsakiyePeriod(at: now, timeZone: timeZone)
        } else {
            todayTimes = nil
            currentPrayer = nil
            nextPrayer = nil
            ramadanSnapshot = nil
            imsakiyePeriod = nil
        }
    }

    public func updateSettings(_ mutate: (inout UserSettings) -> Void) {
        var copy = settings
        mutate(&copy)
        guard copy != settings else { return }
        settings = copy
        store.save(copy)
        locationService.setBaseline(copy.location?.coordinates)
        refreshDerivedState(now: AppClock.now)
        scheduleCoalescedReschedule()
    }

    @discardableResult
    public func updateDhikr<Result>(reloadWidget: Bool = true, _ mutate: (inout DhikrState) -> Result) -> Result {
        // Widget, modeldeki kopyadan sonra sayımı değiştirmiş olabilir (ZK-FR-032).
        let stored = dhikrStore.load()
        var updated = stored
        let result = mutate(&updated)
        if updated != stored {
            dhikrStore.save(updated)
            if reloadWidget { reloadDhikrWidget() }
        }
        if updated != dhikr { dhikr = updated }
        return result
    }

    var dhikrHistoryStore: DhikrHistoryStore { dhikrStore.historyStore }

    func incrementDhikr() -> DhikrEvent? {
        let event = dhikrStore.incrementSelected(at: AppClock.now)
        reloadDhikr()
        return event
    }

    func reloadDhikrWidget() {
        WidgetCenter.shared.reloadTimelines(ofKind: IncrementDhikrIntent.widgetKind)
    }

    func reloadDhikr() {
        let stored = dhikrStore.load()
        if stored != dhikr { dhikr = stored }
    }

    func setFavorite(_ item: DailyItem, isFavorite: Bool) {
        dailyFavorites = dailyFavoritesStore.setFavorite(item, isFavorite: isFavorite)
    }

    public func updateTracking(_ mutate: (inout TrackingState) -> Void) {
        var updated = tracking
        mutate(&updated)
        guard updated != tracking else { return }
        trackingStore.save(updated)
        tracking = updated
    }

    func toggleTrackedPrayer(_ prayer: ObligatoryPrayer, on day: DayKey) {
        guard remote.flags.tracking, tracking.enabled, let schedule = settings.safeSchedule(),
              PrayerLog.canMark(prayer, on: day, now: AppClock.now, schedule: schedule) else { return }
        updateTracking { $0.log.toggle(prayer, on: day) }
    }

    func deleteTrackingData() {
        let today = DayKey(date: AppClock.now, timeZone: activeTimeZone)
        tracking = trackingStore.deleteAll(today: today)
    }

    private struct FastingReminderTrigger: Equatable {
        let enabled: Bool
        let reminderEnabled: Bool
        let hasDebt: Bool

        init(_ state: FastingState) {
            enabled = state.enabled
            reminderEnabled = state.reminderEnabled
            hasDebt = state.ledger.remaining > 0
        }
    }

    public func updateHatim(_ mutate: (inout HatimState) -> Void) {
        var updated = hatim
        mutate(&updated)
        guard updated != hatim else { return }
        hatimStore.save(updated)
        hatim = updated
        scheduleCoalescedReschedule()
    }

    public func deleteHatimData() {
        hatim = hatimStore.deleteAll()
        QuranReaderStore().deletePositions()
        scheduleCoalescedReschedule()
    }

    public func updateFasting(_ mutate: (inout FastingState) -> Void) {
        let previousTrigger = FastingReminderTrigger(fasting)
        var updated = fasting
        mutate(&updated)
        guard updated != fasting else { return }
        fastingStore.save(updated)
        fasting = updated
        if FastingReminderTrigger(updated) != previousTrigger {
            scheduleCoalescedReschedule()
        }
    }

    @discardableResult
    func markFast(_ mark: FastMark, on day: DayKey, now: Date = AppClock.now) -> Bool {
        let timeZone = activeTimeZone
        let maghrib = settings.safeSchedule()?.day(now)[.aksam]
        guard remote.flags.tracking,
              fasting.enabled,
              FastingLog.canMark(mark, on: day, now: now, maghrib: maghrib, timeZone: timeZone)
        else { return false }
        updateFasting { $0.mark(mark, on: day) }
        return true
    }

    func clearFastMark(on day: DayKey) {
        guard remote.flags.tracking, fasting.enabled else { return }
        updateFasting { $0.clearMark(on: day) }
    }

    @discardableResult
    func addFastToDebt(_ day: DayKey) -> Bool {
        guard remote.flags.tracking, fasting.enabled else { return false }
        var added = false
        updateFasting { added = $0.addToDebt(day) }
        return added
    }

    public func deleteFastingData() {
        fasting = fastingStore.deleteAll()
        scheduleCoalescedReschedule()
    }

    public func selectCity(_ city: TurkishCity) {
        let location = city.savedLocation
        updateSettings { settings in
            settings.location = CityCorrection.corrected(location, remote: remote) ?? location
        }
    }

    // Yalnızca ilk kurulumun tamamlandığı oturumda gösterilir.
    var showFeatureTour = false

    public func completeOnboarding() {
        showFeatureTour = !settings.onboardingCompleted
        if showFeatureTour { SessionRecording.track("onboarding_completed") }
        updateSettings { settings in
            settings.onboardingCompleted = true
        }
    }

    @discardableResult
    public func requestNotificationPermission() async -> Bool {
        let granted = await scheduler.requestAuthorization()
        await reschedule()
        return granted
    }

    /// Vakit için alarmı açar/kapatır. Açarken izin ister; izin yoksa `false` döner ve tercih değişmez. (AK-FR-003)
    @discardableResult
    public func setAlarm(_ enabled: Bool, for prayer: Prayer) async -> Bool {
        if enabled {
            #if canImport(AlarmKit)
            guard #available(iOS 26.0, *), await PrayerAlarmScheduler.requestAuthorization() else { return false }
            #else
            return false
            #endif
        }
        var updated = alarmPrayers
        if enabled { updated.insert(prayer) } else { updated.remove(prayer) }
        guard updated != alarmPrayers else { return true }
        alarmPrayers = updated
        AlarmPreferences.save(updated)
        scheduleCoalescedReschedule()
        return true
    }

    public func refreshHealthOnly() async {
        healthSnapshot = await scheduler.fetchHealthSnapshot()
    }

    private func scheduleCoalescedReschedule() {
        coalescedRescheduleTask?.cancel()
        #if DEBUG
        activeOrPendingRescheduleCount += 1
        #endif
        coalescedRescheduleTask = Task { [weak self] in
            #if DEBUG
            defer { self?.activeOrPendingRescheduleCount -= 1 }
            #endif
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled, let self else { return }
            await self.reschedule()
        }
    }

    /// Bildirimleri yeniden planlar, widget zaman çizelgelerini ve Live Activity durumunu günceller. (FR-024)
    public func reschedule(now: Date = AppClock.now) async {
        coalescedRescheduleTask?.cancel()
        #if DEBUG
        activeOrPendingRescheduleCount += 1
        defer { activeOrPendingRescheduleCount -= 1 }
        #endif
        isRescheduling = true
        defer { isRescheduling = false }

        refreshDerivedState(now: now)
        locationService.resumeMonitoringIfAuthorized()

        let currentSettings = settings
        let currentRemote = remote
        let timeZone = activeTimeZone
        let planned = plannedNotifications(now: now)
        plannedNotificationsCount = planned.count

        healthSnapshot = await scheduler.apply(plan: planned, timeZone: timeZone, alarmPrayers: alarmPrayers)
        WidgetCenter.shared.reloadAllTimelines()
        await LiveActivityController.shared.sync(settings: currentSettings, now: now, verse: todayVerse, remote: currentRemote)
        BackgroundRefresh.scheduleNext(now: now)
        rescheduleCount += 1
    }

    /// Mevcut ayar, uzak yapılandırma ve kişisel hatırlatmalarla bildirim planını üretir.
    func plannedNotifications(now: Date = AppClock.now) -> [PlannedNotification] {
        let currentSettings = settings
        let currentRemote = remote
        let timeZone = activeTimeZone
        let selector = DailyContentSelector(seed: currentSettings.contentSeed, timeZone: timeZone, remote: currentRemote)
        return NotificationPlanner().plan(
            now: now,
            settings: currentSettings,
            content: currentRemote.flags.dailyContent ? selector : nil,
            ramadanPeriods: currentRemote.ramadanPeriods,
            ramadanEnabled: currentRemote.flags.ramadanMode,
            copy: currentRemote.ramadanCopy,
            kerahat: currentRemote.flags.kerahat ? currentRemote.kerahatCalculator : nil,
            religiousDays: currentRemote.religiousDaysCalendar(at: now),
            religiousDaysCopy: currentRemote.religiousDaysCopy,
            personalReminders: currentRemote.personalReminders(
                fasting: fasting,
                hatim: hatim,
                groups: hatimGroups.groups,
                settings: currentSettings,
                now: now,
                timeZone: timeZone
            )
        )
    }

    func retryBootstrap() {
        guard bootstrap.phase != .ready, bootstrapDownload == nil else { return }

        #if DEBUG
        if let preview = UITestSupport.bootstrapPreview {
            bootstrap = preview.makeState()
            return
        }
        #endif

        if bootstrapMonitor == nil {
            #if DEBUG
            if UITestSupport.isRemoteOffline {
                bootstrapNetworkAvailable = false
                bootstrap.finish(cacheReady: false, isOffline: true)
                return
            }
            #endif
            let monitor = NWPathMonitor()
            monitor.pathUpdateHandler = { [weak self] path in
                let available = path.status == .satisfied
                Task { @MainActor [weak self] in
                    guard let self, self.bootstrap.phase != .ready else { return }
                    let wasAvailable = self.bootstrapNetworkAvailable
                    self.bootstrapNetworkAvailable = available
                    if available, wasAvailable != true {
                        self.retryBootstrap()
                    } else if !available {
                        self.bootstrapRetry?.cancel()
                        self.bootstrap.finish(cacheReady: false, isOffline: true)
                    }
                }
            }
            bootstrapMonitor = monitor
            monitor.start(queue: DispatchQueue(label: "com.cloudkit.vakit.app.bootstrap"))
        }

        bootstrapRetry?.cancel()
        let cached = AppRemote.loadEffective()
        if cached.isReady {
            finishBootstrap(with: cached)
            Task { await handleForeground() }
            return
        }
        guard bootstrapNetworkAvailable != false else {
            bootstrap.finish(cacheReady: false, isOffline: true)
            return
        }
        bootstrap.begin()
        bootstrapDownload = Task { [weak self] in
            let (updates, continuation) = AsyncStream.makeStream(of: RemoteConfigClient.BundleProgress.self)
            async let download = {
                let outcome = await AppRemote.bootstrap { continuation.yield($0) }
                continuation.finish()
                return outcome
            }()
            for await progress in updates {
                self?.bootstrap.updateProgress(progress)
            }
            let outcome = await download
            guard let self else { return }
            self.bootstrapDownload = nil
            let cached = AppRemote.loadEffective()
            if cached.isReady {
                self.finishBootstrap(with: cached)
                await self.handleForeground()
            } else {
                let offline = self.bootstrapNetworkAvailable == false || outcome.isOffline
                self.bootstrap.finish(cacheReady: false, isOffline: offline)
                if self.bootstrapNetworkAvailable != false {
                    let retryAt = self.bootstrap.nextRetryDate ?? Date.now.addingTimeInterval(2)
                    self.bootstrapRetry = Task { [weak self] in
                        do {
                            try await Task.sleep(for: .seconds(max(0, retryAt.timeIntervalSinceNow)))
                            self?.retryBootstrap()
                        } catch { return }
                    }
                }
            }
        }
    }

    private func finishBootstrap(with cached: EffectiveRemoteConfig) {
        installRemote(cached)
        bootstrap.finish(cacheReady: true, isOffline: false)
        locationService.isLocationEnabled = true
        bootstrapMonitor?.cancel()
        bootstrapMonitor = nil
        bootstrapRetry?.cancel()
        bootstrapRetry = nil
    }

    // MARK: - Uzak yapılandırma (RC-T32, RC-FR-025, RC-FR-036)

    /// Etkin değer değişikliklerini dinlemeye başlar. Uzak yapılandırma kapalıysa (taban adres boş) bir şey yapmaz.
    public func startRemoteObservation() {
        guard remoteObservationTask == nil, AppRemote.sync.isConfigEnabled else { return }
        remoteObservationTask = Task { [weak self] in
            guard let stream = await AppRemote.sync.changes() else { return }
            for await change in stream {
                guard let self else { return }
                let config = EffectiveRemoteConfig(values: change.values)
                if config.isReady { await self.applyRemote(config) }
            }
        }
    }

    /// Yeni etkin değerleri uygular: şehir düzeltmesi seçili şehri etkiliyorsa konum güncellenir; bildirim planı,
    /// widget zaman çizelgeleri ve Live Activity yenilenir.
    public func applyRemote(_ newRemote: EffectiveRemoteConfig) async {
        guard newRemote != remote else { return }
        installRemote(newRemote)
        await reschedule()
    }

    private func installRemote(_ newRemote: EffectiveRemoteConfig) {
        remote = newRemote
        PanelText.update(newRemote.remoteCopy)
        settings.calc = newRemote.calc
        locationService.cities = cityItems
        if let catalog = newRemote.dhikr?.catalog, !catalog.entries.isEmpty {
            updateDhikr { catalog.sync(into: &$0) }
        }
        let location = settings.location
        let migrated = CityCorrection.migratingPlateCode(location, cities: cityItems) ?? location
        let corrected = CityCorrection.corrected(migrated, remote: newRemote) ?? migrated
        if corrected != location {
            settings.location = corrected
            store.save(settings)
            locationService.setBaseline(corrected?.coordinates)
        }
        refreshDerivedState(now: AppClock.now)
    }

    /// Ön plana geliş: yerel yeniden plan, sayaçlar, sonra (eşik dolduysa) uzak tur ve metrik (RC-FR-060, RC-T35).
    public func handleForeground(now: Date = AppClock.now) async {
        #if DEBUG
        if UITestSupport.bootstrapPreview != nil { return }
        #endif
        // Soğuk açılış (#202): `.task` ilk kareden önce çalışır; planlama ve uzak eşitleme kurulumu ana iş
        // parçacığında sürdüğü için ekran o sürede boş (açılış ekranı) kalır. Önce ilk kare çizilsin.
        if lastForegroundAt == nil {
            try? await Task.sleep(for: .milliseconds(50))
        }
        guard bootstrap.phase == .ready else {
            retryBootstrap()
            return
        }
        startRemoteObservation()
        reloadDhikr()

        // Soğuk açılışta `.task` ve `scenePhase` aynı anda tetiklenebilir; tek açılış sayılır.
        if let last = lastForegroundAt, now.timeIntervalSince(last) < 2 { return }
        lastForegroundAt = now

        await reschedule(now: now)
        if isHatimGroupAvailable { Task { await hatimGroups.refreshAll() } }
        await recordMetric(.appOpen)
        await refreshStateMetrics()
        let result = await AppRemote.sync.run(
            trigger: .foreground,
            metricsEnabled: metricsEnabled,
            isResourceConstrained: AppRemote.isResourceConstrained
        )
        // Yeniden planı yalnız bu turu çalıştıran çağıran tetikler (başka turun sonucu `.alreadyRunning` döner).
        if case .ran(let outcome) = result, outcome.adhanChanged { await reschedule() }
    }

    /// Davet geldiğinde önbellekteki ayar özelliği kapalı gösteriyorsa ayarı süre beklemeden yeniler (HG-FR-004).
    func refreshRemoteForInvite() async {
        for _ in 0..<20 where !remote.flags.hatimGroups {
            let result = await AppRemote.sync.refreshIfDue(trigger: .background)
            // Yeni ayar `remote`a gözlem akışıyla ulaşır; süren başka tur varsa o beklenir.
            try? await Task.sleep(for: .milliseconds(500))
            if result != .alreadyRunning { return }
        }
    }

    // MARK: - Ana ekran satırları (RC-FR-031, RC-FR-035)

    /// Uygulama eskiyse kapatılabilir güncelleme notu. Uygulama hiçbir koşulda kilitlenmez.
    public var updateNotice: UpdateNotice? {
        guard let notice = remote.updateNotice(for: AppRemote.appVersion),
              dismissedUpdateNoteVersion != remote.config?.minSupportedAppVersion.description
        else { return nil }
        return notice
    }

    public func dismissUpdateNotice() {
        let version = remote.config?.minSupportedAppVersion.description
        dismissedUpdateNoteVersion = version
        RemoteDismissals.updateNoteVersion = version
    }

    public func announcement(at now: Date) -> Announcement? {
        remote.announcement(at: now, appVersion: AppRemote.appVersion, dismissed: dismissedAnnouncementIDs)
    }

    public func dismissAnnouncement(_ id: String) {
        dismissedAnnouncementIDs.insert(id)
        RemoteDismissals.announcementIDs = dismissedAnnouncementIDs
    }

    // MARK: - Anonim kullanım istatistiği (RC-T34, RC-T35)

    public func setMetricsEnabled(_ enabled: Bool) {
        guard enabled != metricsEnabled else { return }
        metricsEnabled = enabled
        AppRemote.metricsEnabled = enabled
        // Kayıt için ayrı seçim yapılmadıysa bu ayarı izler.
        sessionReplayEnabled = SessionRecording.isEnabled
        SessionRecording.refresh()
        Task {
            if enabled {
                await refreshStateMetrics()
            } else {
                // Kapatılınca bekleyen tüm sayaçlar silinir ve sayım durur (RC-FR-054).
                await AppRemote.sync.clearMetrics()
            }
        }
    }

    func setSessionReplayEnabled(_ enabled: Bool) {
        sessionReplayEnabled = enabled
        SessionRecording.isEnabled = enabled
    }

    /// Olay sayacı. `API_BASE_URL` boşsa, ayar ya da `flags.metrics` kapalıysa sayılmaz.
    public func recordMetric(_ counter: MetricsCounter) async {
        await AppRemote.sync.record(counter, enabled: metricsEnabled)
    }

    /// Durum sayaçları: bildirim izni, Ramazan modu, kurulu widget (RC-FR-051).
    public func refreshStateMetrics(now: Date = AppClock.now) async {
        guard metricsEnabled, AppRemote.sync.isMetricsEnabled else { return }
        let enabled = metricsEnabled
        await AppRemote.sync.setState(.notifPermissionOn, healthSnapshot.isAuthorized, enabled: enabled)

        let ramadanActive = isRamadanFeatureAvailable && ramadanMode.activePeriod(at: now, timeZone: activeTimeZone) != nil
        await AppRemote.sync.setState(.ramadanModeOn, ramadanActive, enabled: enabled)

        let widgets = (try? await WidgetCenter.shared.currentConfigurations()) ?? []
        await AppRemote.sync.setState(.widgetInstalled, !widgets.isEmpty, enabled: enabled)
    }
}

extension EffectiveRemoteConfig {
    /// Ön plan ve arka plan yeniden planlamalarının paylaştığı kişisel hatırlatma üreticisi (KO-FR-003, 030).
    func personalReminders(
        fasting: FastingState,
        hatim: HatimState,
        groups: [HatimGroup],
        settings: UserSettings,
        now: Date,
        timeZone: TimeZone
    ) -> [PersonalReminder] {
        guard flags.tracking else { return [] }
        var reminders: [PersonalReminder] = []
        if let fastingReminder = FastingReminder.make(
            state: fasting,
            now: now,
            calendar: ramadanMode(settings: settings).calendar,
            timeZone: timeZone
        ) {
            reminders.append(fastingReminder)
        }
        var visible = hatim
        if !flags.ramadanMode {
            for item in hatim.active where item.isRamadan {
                visible.deleteActive(id: item.id)
            }
        }
        reminders += HatimReminders.make(state: visible, now: now,
                                         calendar: ramadanMode(settings: settings).calendar, timeZone: timeZone,
                                         groups: flags.hatimGroups ? groups : [])
        return reminders
    }
}
