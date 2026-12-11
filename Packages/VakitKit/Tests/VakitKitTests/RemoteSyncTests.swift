import Foundation
@testable import VakitKit
import Synchronization
import Testing

/// Test için bellek içi tur durumu.
final class InMemoryRemoteSyncStateStore: RemoteSyncStateStore {
    private let stored: Mutex<RemoteSyncSchedule>
    init(_ schedule: RemoteSyncSchedule = RemoteSyncSchedule()) { stored = Mutex(schedule) }
    func load() -> RemoteSyncSchedule { stored.withLock { $0 } }
    func save(_ schedule: RemoteSyncSchedule) { stored.withLock { $0 = schedule } }
}

/// İleri alınabilen sahte saat.
final class TestClock: Sendable {
    private let current: Mutex<Date>
    init(_ date: Date) { current = Mutex(date) }
    var now: Date { current.withLock { $0 } }
    func advance(hours: Double) { current.withLock { $0 = $0.addingTimeInterval(hours * 3600) } }
    func advance(minutes: Double) { advance(hours: minutes / 60) }
}

@Suite("RemoteSync: eşik ve geri çekilme (RC-T30, RC-FR-060, 064)")
struct RemoteSyncScheduleTests {
    let t0 = Date(timeIntervalSince1970: 1_796_720_400)

    @Test("İlk açılışta tur hemen yapılır")
    func firstRunIsDue() {
        #expect(RemoteSyncSchedule().isDue(at: t0))
        #expect(RemoteSyncSchedule().nextEligibleDate == nil)
    }

    @Test("Başarıdan sonra her ön plana gelişte tur yapılır")
    func noThresholdAfterSuccess() {
        var s = RemoteSyncSchedule()
        s.recordSuccess(at: t0)
        #expect(s.isDue(at: t0))
        #expect(s.isDue(at: t0.addingTimeInterval(1)))
    }

    @Test("Ardışık başarısızlıkta 15 dk → 30 dk → 1 sa, üst sınır 6 sa")
    func exponentialBackoff() {
        var s = RemoteSyncSchedule()
        s.recordFailure(at: t0)
        #expect(s.waitInterval == 15 * 60)
        s.recordFailure(at: t0)
        #expect(s.waitInterval == 30 * 60)
        s.recordFailure(at: t0)
        #expect(s.waitInterval == 3600)
        for _ in 0..<10 { s.recordFailure(at: t0) }
        #expect(s.waitInterval == 6 * 3600)
        #expect(!s.isDue(at: t0.addingTimeInterval(6 * 3600 - 1)))
        #expect(s.isDue(at: t0.addingTimeInterval(6 * 3600)))
    }

    @Test("Başarı geri çekilmeyi sıfırlar")
    func successResetsBackoff() {
        var s = RemoteSyncSchedule()
        s.recordFailure(at: t0)
        s.recordFailure(at: t0)
        s.recordSuccess(at: t0)
        #expect(s.consecutiveFailures == 0)
        #expect(s.waitInterval == 0)
    }

    @Test("Saat geriye alınırsa tur beklenmez")
    func clockMovedBackwards() {
        var s = RemoteSyncSchedule()
        s.recordSuccess(at: t0)
        #expect(s.isDue(at: t0.addingTimeInterval(-3600)))
    }

    @Test("UserDefaults deposu gidiş-dönüş")
    func persistenceRoundTrip() throws {
        let defaults = try #require(UserDefaults(suiteName: "RemoteSyncTests.\(UUID().uuidString)"))
        let store = UserDefaultsRemoteSyncStateStore(defaults: defaults)
        #expect(store.load() == RemoteSyncSchedule())
        var s = RemoteSyncSchedule()
        s.recordFailure(at: t0)
        store.save(s)
        #expect(store.load() == s)
    }
}

@Suite("RemoteSync: akışlar (RC-T30, RC-T31)", .serialized)
struct RemoteSyncFlowTests {
    struct Fixture {
        let server = StubServer()
        let cache = makeTemporaryCache()
        let state = InMemoryRemoteSyncStateStore()
        let metrics = InMemoryMetricsPersistence()
        let clock = TestClock(Date(timeIntervalSince1970: 1_796_720_400))

        func sync(configBaseURL: String? = nil, metricsBaseURL: String? = nil) -> RemoteSync {
            RemoteSync(
                endpoints: RemoteEndpoints(configBaseURL: configBaseURL ?? server.baseURL.absoluteString, metricsBaseURL: metricsBaseURL),
                cache: cache,
                appVersion: AppVersion("1.0.0")!,
                verifier: TestKeys.verifier,
                stateStore: state,
                metricsPersistence: metrics,
                configSession: server.makeSession(),
                metricsSession: server.makeSession(),
                now: { [clock] in clock.now }
            )
        }

        func publish(_ bundles: [BundleKind: (data: Data, version: Int)], etag: String = "\"m1\"") {
            var entries: [BundleKind: BundleEntry] = [:]
            for (kind, bundle) in bundles {
                entries[kind] = TestBundles.entry(for: bundle.data, version: bundle.version)
                server.respond(to: TestBundles.path(kind, bundle.version), with: .ok(bundle.data))
            }
            let manifest = TestKeys.signedManifest(bundles: entries)
            server.respond(to: TestBundles.manifestPath) { request in
                if request.value(forHTTPHeaderField: "If-None-Match") == etag {
                    return .status(304, headers: ["ETag": etag])
                }
                return .ok(manifest, headers: ["ETag": etag])
            }
        }

        var manifestRequests: Int { server.requests(to: TestBundles.manifestPath).count }
    }

    @Test("Taban adresler boşsa hiçbir istek yapılmaz ve etkin değer yoktur")
    func emptyBaseURLMakesNoRequests() async {
        let f = Fixture()
        f.publish([.config: (TestBundles.config(qibla: false), 2)])
        let sync = f.sync(configBaseURL: "", metricsBaseURL: "  ")

        #expect(!sync.isConfigEnabled)
        #expect(!sync.isMetricsEnabled)
        let result = await sync.run(trigger: .foreground, metricsEnabled: true)
        await sync.record(.appOpen, enabled: true)
        let flush = await sync.flushMetrics(enabled: true, isConstrained: false)

        #expect(result == .disabled)
        #expect(flush == nil)
        #expect(f.server.requests.isEmpty)
        #expect(f.metrics.load() == MetricsStore())
        #expect(EffectiveRemoteConfig.load(cache: f.cache, verifier: TestKeys.verifier) == .empty)
        #expect(await sync.changes() == nil)
    }

    @Test("http ya da host'suz adres kapalı sayılır")
    func endpointParsing() {
        #expect(RemoteEndpoints(configBaseURL: "http://example.com", metricsBaseURL: nil).configBaseURL == nil)
        #expect(RemoteEndpoints(configBaseURL: "https://", metricsBaseURL: nil).configBaseURL == nil)
        #expect(RemoteEndpoints(configBaseURL: "$(VAKIT_REMOTE_BASE_URL)", metricsBaseURL: nil).configBaseURL == nil)
        #expect(RemoteEndpoints(infoDictionary: ["VakitRemoteBaseURL": "", "API_BASE_URL": ""]) == .disabled)
        #expect(RemoteEndpoints(configBaseURL: " https://cdn.example.com ", metricsBaseURL: nil).configBaseURL?.host == "cdn.example.com")
    }

    @Test("İlk indirme ön plan bekleme aralığına bağlı değildir")
    func bootstrapBypassesForegroundSchedule() async {
        let f = Fixture()
        let sync = f.sync()
        f.server.respond(to: TestBundles.manifestPath, with: .failure(.notConnectedToInternet))
        _ = await sync.run(trigger: .foreground, metricsEnabled: false)

        f.publish([.config: (TestBundles.config(), 1)])
        let result = await sync.bootstrap()
        #expect(result.updated == [.config])
        #expect(f.manifestRequests == 2)
    }

    @Test func bootstrapDefersDaysUntilFirstRegularRefresh() async throws {
        let f = Fixture()
        let sync = f.sync()
        let days = try RemoteFixture.data(.days)
        f.publish([.config: (try RemoteFixture.data(.config), 1), .days: (days, 1)])

        let bootstrap = await sync.bootstrap()
        #expect(bootstrap.updated == [.config])
        #expect(bootstrap.deferred == [.days])
        #expect(f.server.requests(to: TestBundles.path(.days, 1)).isEmpty)

        let result = await sync.run(trigger: .foreground, metricsEnabled: false)
        guard case .ran(let outcome) = result else {
            Issue.record("Olağan eşitleme çalışmadı")
            return
        }
        #expect(outcome.updated == [.days])
        #expect(EffectiveRemoteConfig.load(cache: f.cache, verifier: TestKeys.verifier).days?.items.count == 3)
    }

    @Test func bootstrapProgressCountsOnlyBundlesThatNeedDownloading() async throws {
        let f = Fixture()
        let sync = f.sync()
        let config = try RemoteFixture.data(.config)
        f.publish([.config: (config, 1)])
        #expect(await sync.bootstrap().updated == [.config])

        f.publish([
            .config: (config, 1),
            .cities: (try RemoteFixture.data(.cities), 1),
            .content: (try RemoteFixture.data(.content), 1),
        ], etag: "\"m2\"")
        let progress = Mutex<[RemoteConfigClient.BundleProgress]>([])
        let outcome = await sync.bootstrap { update in progress.withLock { $0.append(update) } }
        #expect(outcome.updated == [.cities, .content])
        #expect(progress.withLock { $0 } == [
            .init(completed: 0, total: 2), .init(completed: 1, total: 2), .init(completed: 2, total: 2),
        ])

        progress.withLock { $0.removeAll() }
        let cached = await sync.bootstrap { update in progress.withLock { $0.append(update) } }
        #expect(cached.status == .notModified)
        #expect(progress.withLock { $0 } == [.init(completed: 0, total: 0)])
    }

    @Test func bootstrapProgressDoesNotCountRejectedBundlesAsCompleted() async throws {
        let f = Fixture()
        f.publish([
            .cities: (try RemoteFixture.data(.cities), 1),
            .content: (try RemoteFixture.data(.content), 1),
        ])
        f.server.respond(to: TestBundles.path(.content, 1), with: .ok(Data()))

        let progress = Mutex<[RemoteConfigClient.BundleProgress]>([])
        let outcome = await f.sync().bootstrap { update in progress.withLock { $0.append(update) } }
        #expect(outcome.updated == [.cities])
        #expect(outcome.rejected == [.content: .hashMismatch])
        #expect(progress.withLock { $0 } == [.init(completed: 0, total: 2), .init(completed: 1, total: 2)])
    }

    @Test("Ön plan: her açılışta manifest koşullu istekle denetlenir")
    func foregroundThreshold() async {
        let f = Fixture()
        f.publish([.config: (TestBundles.config(qibla: false), 2)])
        let sync = f.sync()

        let first = await sync.run(trigger: .foreground, metricsEnabled: false)
        guard case .ran(let outcome) = first else { Issue.record("Tur çalışmadı: \(first)"); return }
        #expect(outcome.updated == [.config])
        #expect(f.manifestRequests == 1)
        #expect(EffectiveRemoteConfig.load(cache: f.cache, verifier: TestKeys.verifier).flags.qibla == false)

        f.clock.advance(minutes: 1)
        let third = await sync.run(trigger: .foreground, metricsEnabled: false)
        guard case .ran(let notModified) = third else { Issue.record("Tur çalışmadı: \(third)"); return }
        #expect(notModified.status == .notModified)
        #expect(f.manifestRequests == 2)
    }

    @Test("Ön plan: ardışık başarısızlıkta 15 → 30 dk geri çekilme")
    func foregroundBackoff() async {
        let f = Fixture()
        f.server.respond(to: TestBundles.manifestPath, with: .failure(.notConnectedToInternet))
        let sync = f.sync()

        _ = await sync.run(trigger: .foreground, metricsEnabled: false)
        #expect(f.manifestRequests == 1)
        #expect(await sync.currentSchedule.consecutiveFailures == 1)

        f.clock.advance(minutes: 14)
        #expect(await sync.run(trigger: .foreground, metricsEnabled: false) != .disabled)
        #expect(f.manifestRequests == 1)

        f.clock.advance(minutes: 1)
        _ = await sync.run(trigger: .foreground, metricsEnabled: false)
        #expect(f.manifestRequests == 2)
        #expect(await sync.currentSchedule.consecutiveFailures == 2)

        f.clock.advance(minutes: 29)
        _ = await sync.run(trigger: .foreground, metricsEnabled: false)
        #expect(f.manifestRequests == 2)

        f.clock.advance(minutes: 1)
        _ = await sync.run(trigger: .foreground, metricsEnabled: false)
        #expect(f.manifestRequests == 3)
        #expect(f.state.load().consecutiveFailures == 3)
    }

    @Test("Kısıtlı ağda yeni ezan sesi kurulur ve yeniden planlama tetiklenir; 304 yeniden indirmez")
    func adhanChangedInOutcome() async throws {
        let f = Fixture()
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("adhan-sync-\(UUID().uuidString)")
        let defaults = try #require(UserDefaults(suiteName: dir.lastPathComponent))
        defer {
            defaults.removePersistentDomain(forName: dir.lastPathComponent)
            try? FileManager.default.removeItem(at: dir)
        }
        let store = AdhanSoundStore(directory: dir, defaults: defaults)
        let sync = RemoteSync(
            endpoints: RemoteEndpoints(configBaseURL: f.server.baseURL.absoluteString, metricsBaseURL: nil),
            cache: f.cache, appVersion: AppVersion("1.0.0")!, verifier: TestKeys.verifier,
            stateStore: f.state, metricsPersistence: f.metrics,
            adhanStore: store, adhanConvert: { d, u in try d.write(to: u) },
            configSession: f.server.makeSession(), metricsSession: f.server.makeSession(),
            now: { [clock = f.clock] in clock.now }
        )
        var expectedNames: [String] = []
        for version in 1...3 {
            let bytes = Data("m4a-\(version)".utf8)
            let sha = AdhanSoundStore.sha256Hex(bytes)
            let path = "v1/audio/\(sha).m4a"
            let expectedName = "adhan-\(sha.prefix(12)).caf"
            expectedNames.append(expectedName)
            let config = TestBundles.data(#"{"flags":{"metrics":false},"minSupportedAppVersion":"1.0.0","audio":{"adhan":{"path":"\#(path)","sha256":"\#(sha)","durationMs":20000}}}"#)
            f.publish([.config: (config, version)], etag: "\"m\(version)\"")
            f.server.respond(to: "/\(path)", with: .ok(bytes))
            let previousName = store.currentName
            let trigger: RemoteSync.Trigger = version == 1 ? .foreground : .background
            if version == 2 {
                // Config yeni sesi gösterebilirken ses dosyası henüz cihaza inmemiş olabilir.
                #expect(await sync.bootstrap().updated == [.config])
                #expect(store.currentName == previousName)
            }

            guard case .ran(let updated) = await sync.run(trigger: trigger, metricsEnabled: false, isResourceConstrained: true) else {
                Issue.record("Tur çalışmadı")
                return
            }
            #expect(updated.adhanChanged)
            #expect(updated.status == (version == 2 ? .notModified : .checked))
            #expect(store.currentName == expectedName)
            #expect(store.currentName != previousName)
            let previewURL = try #require(store.currentURL())
            #expect(try Data(contentsOf: previewURL) == bytes)

            guard case .ran(let cached) = await sync.run(trigger: trigger, metricsEnabled: false, isResourceConstrained: true) else {
                Issue.record("Önbellek turu çalışmadı")
                return
            }
            #expect(cached.status == .notModified)
            #expect(!cached.adhanChanged)
            #expect(f.server.requests(to: "/\(path)").map(\.allowsConstrainedNetworkAccess) == [true])
        }
        let names = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        #expect(Set(names) == Set(expectedNames.suffix(2)))
    }

    @Test("Arka plan tetiği eşiği beklemez")
    func backgroundIgnoresThreshold() async {
        let f = Fixture()
        f.publish([.config: (TestBundles.config(), 1)])
        let sync = f.sync()

        _ = await sync.run(trigger: .foreground, metricsEnabled: false)
        f.clock.advance(hours: 1)
        let result = await sync.run(trigger: .background, metricsEnabled: false)

        guard case .ran = result else { Issue.record("Arka plan turu çalışmadı: \(result)"); return }
        #expect(f.manifestRequests == 2)
    }

    @Test("İptal edilmiş görevde tur başlamaz ve geri çekilme sayılmaz (RC-FR-061)")
    func cancelledBeforeStart() async {
        let f = Fixture()
        f.publish([.config: (TestBundles.config(), 1)])
        let sync = f.sync()

        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return await sync.run(trigger: .background, metricsEnabled: false)
        }
        let result = await task.value

        #expect(result == .cancelled)
        #expect(f.manifestRequests == 0)
        #expect(await sync.currentSchedule == RemoteSyncSchedule())
    }

    @Test("Süren tur, çağıranın iptaliyle iptal edilir; önbellek değişmez (RC-FR-061)")
    func cancelDuringRound() async throws {
        let f = Fixture()
        let config = TestBundles.config(qibla: false)
        let entry = TestBundles.entry(for: config, version: 1)
        f.server.respond(to: TestBundles.manifestPath, with: .ok(TestKeys.signedManifest(bundles: [.config: entry]), delay: .seconds(2)))
        f.server.respond(to: TestBundles.path(.config, 1), with: .ok(config))
        let sync = f.sync()

        let task = Task { await sync.run(trigger: .background, metricsEnabled: false) }
        try await Task.sleep(for: .milliseconds(300))
        task.cancel()
        let result = await task.value

        #expect(result == .ran(.failed(.cancelled)))
        #expect(f.cache.bundleData(for: .config) == nil)
        #expect(await sync.currentSchedule.consecutiveFailures == 0)
    }
}

@Suite("Etkin uzak değerler (RC-T32, RC-T33)")
struct EffectiveRemoteConfigTests {
    @Test("Boş önbellek ilk indirmeyi gerektirir ve metrik kapalıdır")
    func emptyConfigIsNotReady() {
        let e = EffectiveRemoteConfig.empty
        #expect(e.flags == FeatureFlags(ramadanMode: true, liveActivity: true, qibla: true, metrics: false))
        #expect(e.updateNotice(for: AppVersion("1.0.0")!) == nil)
        #expect(!e.isReady)
        #expect(e.cities == nil)
    }

    @Test("Eksik bayrak mevcut özellik davranışını korur; tipli doğrulayıcı bozuk paketi reddeder")
    func typedValidation() throws {
        let partial = TestBundles.data(#"{"flags":{"qibla":false},"minSupportedAppVersion":"2.0.0"}"#)
        #expect(RemoteBundleValidation.typed(.config, partial))
        #expect(!RemoteBundleValidation.typed(.config, TestBundles.data(#"{"flags":{}}"#)))
        #expect(!RemoteBundleValidation.typed(.cities, TestBundles.data(#"{"items":[]}"#)))
        #expect(!RemoteBundleValidation.typed(.cities, TestBundles.cities()))
        #expect(RemoteBundleValidation.typed(.cities, try RemoteFixture.data(.cities)))

        let e = EffectiveRemoteConfig(values: RemoteValues(values: [.config: .init(data: partial, source: .cache(version: 3))]))
        #expect(e.flags == FeatureFlags(ramadanMode: true, liveActivity: true, qibla: false, metrics: false))
        #expect(e.updateNotice(for: AppVersion("1.0.0")!) != nil)
        #expect(e.updateNotice(for: AppVersion("2.0")!) == nil)
    }

    @Test("Çözülemeyen paket etkin değer sağlamaz")
    func undecodableCacheIsEmpty() {
        let broken = RemoteValues(values: [.config: .init(data: Data("{}".utf8), source: .cache(version: 9))])
        #expect(EffectiveRemoteConfig(values: broken).flags == EffectiveRemoteConfig.empty.flags)
    }
}

@Suite("SavedLocation plaka kodu ve şehir düzeltmesi (RC-T32, RC-FR-036)")
struct SavedLocationRemoteTests {
    static let istanbul = Coordinates(latitude: 41.0082, longitude: 28.9784, elevation: 0)

    @Test("Plaka kodu olmayan eski kayıt çözülür")
    func legacyRecordDecodes() throws {
        let legacy = #"{"name":"İstanbul","coordinates":{"latitude":41.0082,"longitude":28.9784,"elevation":0},"timeZoneIdentifier":"Europe/Istanbul"}"#
        let location = try JSONDecoder().decode(SavedLocation.self, from: Data(legacy.utf8))
        #expect(location.plateCode == nil)
        #expect(location.name == "İstanbul")

        let settingsJSON = #"{"location":\#(legacy),"onboardingCompleted":true}"#
        let settings = try JSONDecoder().decode(UserSettings.self, from: Data(settingsJSON.utf8))
        #expect(settings.location == location)
        #expect(settings.onboardingCompleted)
    }

    @Test("Plaka kodu gidiş-dönüş; bozuk plaka konumu düşürmez")
    func roundTrip() throws {
        let location = SavedLocation(name: "İstanbul", coordinates: Self.istanbul, timeZoneIdentifier: "Europe/Istanbul", plateCode: 34)
        let decoded = try JSONDecoder().decode(SavedLocation.self, from: JSONEncoder().encode(location))
        #expect(decoded == location)

        let odd = #"{"name":"X","coordinates":{"latitude":1,"longitude":2,"elevation":0},"timeZoneIdentifier":"UTC","plateCode":"34"}"#
        #expect(try JSONDecoder().decode(SavedLocation.self, from: Data(odd.utf8)).plateCode == nil)
    }

    @Test("Düzeltme yalnızca listeden seçilen şehre uygulanır; kalkarsa gömülüye dönülür")
    func applyOverride() throws {
        let overrides = CityOverrides(bundle: try CitiesBundle.decode(TestBundles.cities(latitude: 41.02)))
        let city = SavedLocation(name: "İstanbul", coordinates: Self.istanbul, timeZoneIdentifier: "Europe/Istanbul", plateCode: 34)

        let corrected = try #require(city.applyingCityOverrides(overrides, base: Self.istanbul))
        #expect(corrected.coordinates == Coordinates(latitude: 41.02, longitude: 28.9784, elevation: 39))
        #expect(corrected.applyingCityOverrides(overrides, base: Self.istanbul) == nil)
        #expect(corrected.applyingCityOverrides(.none, base: Self.istanbul)?.coordinates == Self.istanbul)

        var device = city
        device.plateCode = nil
        #expect(device.applyingCityOverrides(overrides, base: Self.istanbul) == nil)

        var ankara = city
        ankara.plateCode = 6
        #expect(ankara.applyingCityOverrides(overrides, base: Self.istanbul) == nil)
    }
}

@Suite("Planlayıcı Ramazan girdileri (RC-T33)")
struct PlannerRamadanInputTests {
    @Test("ramadanEnabled false iken sahur bildirimi planlanmaz")
    func ramadanDisabled() throws {
        var settings = UserSettings()
        settings.location = SavedLocation(
            name: "İstanbul",
            coordinates: Coordinates(latitude: 41.0082, longitude: 28.9784, elevation: 0),
            timeZoneIdentifier: "Europe/Istanbul"
        )
        settings.sahurReminderMinutes = 45
        let period = RamadanPeriod(
            hijriYear: 1448,
            start: CivilDate(year: 2027, month: 2, day: 8),
            end: CivilDate(year: 2027, month: 3, day: 9),
            source: .remote
        )
        let now = period.start.noon(in: try #require(settings.location).timeZone)

        let on = NotificationPlanner().plan(now: now, settings: settings, content: nil, ramadanPeriods: [period])
        let off = NotificationPlanner().plan(
            now: now, settings: settings, content: nil, ramadanPeriods: [period], ramadanEnabled: false
        )
        #expect(on.contains { $0.kind == .sahur })
        #expect(!off.contains { $0.kind == .sahur })
    }
}
