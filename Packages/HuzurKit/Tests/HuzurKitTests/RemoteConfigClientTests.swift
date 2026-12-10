import Foundation
@testable import HuzurKit
import Testing

@Suite("RemoteConfigClient (RC-T06)")
struct RemoteConfigClientTests {
    // MARK: - Kurulum

    struct Fixture {
        let server = StubServer()
        let cache = makeTemporaryCache()

        func client(
            appVersion: String = "1.0.0",
            timeouts: RemoteConfigClient.Timeouts = .standard,
            validator: @escaping RemoteConfigClient.BundleValidator = RemoteBundleValidation.isJSONObject
        ) -> RemoteConfigClient {
            RemoteConfigClient(
                baseURL: server.baseURL,
                cache: cache,
                verifier: TestKeys.verifier,
                appVersion: AppVersion(appVersion)!,
                session: server.makeSession(timeouts: timeouts),
                timeouts: timeouts,
                validator: validator
            )
        }

        /// Manifest'i yayınlar; `If-None-Match` aynı ETag'i taşıyorsa `304` döner.
        func publish(_ bundles: [BundleKind: (data: Data, version: Int)], etag: String = "\"m1\"", minAppVersion: String = "1.0.0") {
            var entries: [BundleKind: BundleEntry] = [:]
            for (kind, bundle) in bundles {
                entries[kind] = TestBundles.entry(for: bundle.data, version: bundle.version, minAppVersion: minAppVersion)
                server.respond(to: TestBundles.path(kind, bundle.version), with: .ok(bundle.data))
            }
            publishManifest(TestKeys.signedManifest(bundles: entries), etag: etag)
        }

        func publishManifest(_ manifest: Data, etag: String = "\"m1\"") {
            server.respond(to: TestBundles.manifestPath) { request in
                if request.value(forHTTPHeaderField: "If-None-Match") == etag {
                    return .status(304, headers: ["ETag": etag])
                }
                return .ok(manifest, headers: ["ETag": etag])
            }
        }

        var bundleRequests: [StubServer.RecordedRequest] {
            server.requests.filter { $0.path.hasPrefix("/v1/bundles/") }
        }

        var manifestRequests: [StubServer.RecordedRequest] {
            server.requests(to: TestBundles.manifestPath)
        }
    }

    // MARK: - Temel tur

    @Test("İlk tur manifest + paketleri indirir, önbelleğe yazar ve ETag saklar")
    func firstRoundDownloads() async {
        let f = Fixture()
        let config = TestBundles.config(qibla: false)
        let content = TestBundles.content()
        f.publish([.config: (config, 12), .content: (content, 4)])

        let outcome = await f.client().refresh()

        #expect(outcome.status == .checked)
        #expect(outcome.updated == [.config, .content])
        #expect(outcome.rejected.isEmpty)
        #expect(outcome.deferred.isEmpty)
        #expect(f.cache.bundleData(for: .config) == config)
        #expect(f.cache.bundleData(for: .content) == content)
        #expect(f.cache.etag() == "\"m1\"")
        #expect(f.cache.manifestData() != nil)
        #expect(f.cache.loadIndex().appVersion == "1.0.0")
        #expect(f.manifestRequests.first?.headers["If-None-Match"] == nil)

        let values = RemoteValues.load(cache: f.cache, verifier: TestKeys.verifier)
        #expect(values[.config]?.source == .cache(version: 12))
        #expect(values[.cities] == nil)
    }

    @Test("İstekler anonimdir: sorgu, çerez ya da If-None-Match dışında başlık yok (RC-FR-002)")
    func requestsAreAnonymous() async {
        let f = Fixture()
        f.publish([.config: (TestBundles.config(), 1)])
        let client = f.client()
        _ = await client.refresh()
        _ = await client.refresh()

        #expect(f.server.requests.count == 3)
        for request in f.server.requests {
            #expect(request.method == "GET")
            #expect(request.url.query == nil)
            #expect(Set(request.headers.keys).isSubset(of: ["If-None-Match"]), "Beklenmeyen başlık: \(request.headers)")
        }
        #expect(f.manifestRequests.map(\.timeoutInterval) == [10, 10])
        #expect(f.bundleRequests.map(\.timeoutInterval) == [15])
    }

    @Test("ETag eşleşince 304: paket isteği yapılmaz, önbellek denetlendi işaretlenir (RC-AC-5)")
    func notModifiedSkipsBundles() async throws {
        let f = Fixture()
        f.publish([.config: (TestBundles.config(), 1), .content: (TestBundles.content(), 1)])
        let client = f.client()
        _ = await client.refresh()
        let firstCheck = try #require(f.cache.loadIndex().lastCheckedAt)
        let bundlesAfterFirst = f.bundleRequests.count

        let outcome = await client.refresh()

        #expect(outcome.status == .notModified)
        #expect(outcome.updated.isEmpty)
        #expect(f.manifestRequests.last?.headers["If-None-Match"] == "\"m1\"")
        #expect(f.bundleRequests.count == bundlesAfterFirst)
        let secondCheck = try #require(f.cache.loadIndex().lastCheckedAt)
        #expect(secondCheck >= firstCheck)
        #expect(await client.lastCheckedAt() == secondCheck)
    }

    @Test("Yalnızca sürümü artan kind'lar indirilir (RC-FR-008)")
    func onlyChangedKindsDownloaded() async {
        let f = Fixture()
        let config = TestBundles.config()
        f.publish([.config: (config, 1), .content: (TestBundles.content(text: "v1"), 1)])
        let client = f.client()
        _ = await client.refresh()

        let content2 = TestBundles.content(text: "v2")
        f.publish([.config: (config, 1), .content: (content2, 2)], etag: "\"m2\"")
        let outcome = await client.refresh()

        #expect(outcome.updated == [.content])
        #expect(f.bundleRequests.map(\.path).sorted() == [
            TestBundles.path(.config, 1), TestBundles.path(.content, 1), TestBundles.path(.content, 2),
        ].sorted())
        #expect(f.cache.bundleData(for: .content) == content2)
    }

    // MARK: - İmza

    @Test("İmzası bozuk ya da bilinmeyen keyId'li manifest reddedilir; önbellek değişmez (RC-FR-006, RC-FR-012)")
    func invalidManifestRejected() async throws {
        let f = Fixture()
        let config = TestBundles.config()
        f.publish([.config: (config, 1)])
        let client = f.client()
        _ = await client.refresh()
        let indexBefore = f.cache.loadIndex()

        // Tek bayt değiştirilmiş (sürüm 1 → 2) imzalı manifest.
        let entry = TestBundles.entry(for: TestBundles.config(qibla: false), version: 2)
        let signed = TestKeys.signedManifest(bundles: [.config: entry])
        let tampered = Data(String(decoding: signed, as: UTF8.self).replacingOccurrences(of: "\"version\":2", with: "\"version\":3").utf8)
        #expect(tampered != signed)
        f.publishManifest(tampered, etag: "\"bad\"")
        f.server.respond(to: TestBundles.path(.config, 3), with: .ok(TestBundles.config(qibla: false)))

        let outcome = await client.refresh()
        #expect(outcome.status == .failed(.manifest(.invalidSignature)))
        #expect(f.cache.loadIndex().bundles == indexBefore.bundles)
        #expect(f.cache.bundleData(for: .config) == config)
        #expect(f.cache.etag() == "\"m1\"")

        let unknown = TestKeys.sign(
            ["schema": 1, "publishedAt": "2026-12-08T10:00:00Z", "bundles": [String: Any](), "keyId": "2099-01"],
            keyId: TestKeys.vectorKeyId
        )
        f.publishManifest(unknown, etag: "\"unknown\"")
        #expect(await client.refresh().status == .failed(.manifest(.unknownKeyId("2099-01"))))
        #expect(f.bundleRequests.count == 1)
    }

    @Test("İkinci gömülü anahtarla imzalı manifest kabul edilir (RC-AC-1)")
    func secondKeyAccepted() async {
        let f = Fixture()
        let data = TestBundles.cities()
        let manifest = TestKeys.signedManifest(
            bundles: [.cities: TestBundles.entry(for: data, version: 1)],
            keyId: TestKeys.secondKeyId
        )
        f.server.respond(to: TestBundles.path(.cities, 1), with: .ok(data))
        f.publishManifest(manifest)

        let outcome = await f.client().refresh()
        #expect(outcome.updated == [.cities])
    }

    // MARK: - Paket doğrulama

    @Test("SHA uyuşmayan content reddedilir, aynı turdaki cities kabul edilir (RC-AC-3)")
    func hashMismatchIsolated() async {
        let f = Fixture()
        let content = TestBundles.content(text: "beklenen")
        let cities = TestBundles.cities()
        f.publish([.content: (content, 2), .cities: (cities, 1)])
        f.server.respond(to: TestBundles.path(.content, 2), with: .ok(TestBundles.content(text: "kurcalanmış")))

        let outcome = await f.client().refresh()

        #expect(outcome.status == .checked)
        #expect(outcome.updated == [.cities])
        #expect(outcome.rejected == [.content: .hashMismatch])
        #expect(f.cache.bundleData(for: .content) == nil)
        #expect(f.cache.bundleData(for: .cities) == cities)
        #expect(RemoteValues.load(cache: f.cache, verifier: TestKeys.verifier)[.content] == nil)
    }

    @Test("Bozuk JSON ve eksik alanlı paket reddedilir; önceki sürüm etkin kalır (RC-AC-3, RC-FR-011)")
    func invalidContentRejected() async {
        let f = Fixture()
        let v1 = TestBundles.content(text: "v1")
        // Doğrulayıcı: content paketinde `items` zorunlu (paket modelleri #56'da bağlanır).
        let validator: RemoteConfigClient.BundleValidator = { kind, data in
            guard RemoteBundleValidation.isJSONObject(kind, data) else { return false }
            guard kind == .content else { return true }
            let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            return object?["items"] is [Any]
        }
        let client = f.client(validator: validator)
        f.publish([.content: (v1, 1)])
        #expect(await client.refresh().updated == [.content])

        let broken = Data("{\"items\":[".utf8)
        f.publish([.content: (broken, 2)], etag: "\"m2\"")
        #expect(await client.refresh().rejected == [.content: .invalidContent])

        let missing = Data("{\"other\":[]}".utf8)
        f.publish([.content: (missing, 3)], etag: "\"m3\"")
        #expect(await client.refresh().rejected == [.content: .invalidContent])

        #expect(f.cache.bundleData(for: .content) == v1)
        #expect(f.cache.loadIndex().bundles[.content]?.version == 1)
    }

    @Test("Büyük harf ya da 64 karakter olmayan sha256 indirilmeden reddedilir (RC-AC-15, RC-FR-008)")
    func invalidSHAFormatRejected() async {
        let f = Fixture()
        let data = TestBundles.config()
        let upper = BundleEntry(version: 1, sha256: SHA256Hex.hash(data).uppercased(), minAppVersion: "1.0.0")
        let short = BundleEntry(version: 1, sha256: String(SHA256Hex.hash(data).prefix(63)), minAppVersion: "1.0.0")
        f.server.respond(to: TestBundles.path(.config, 1), with: .ok(data))
        f.server.respond(to: TestBundles.path(.content, 1), with: .ok(data))
        f.publishManifest(TestKeys.signedManifest(bundles: [.config: upper, .content: short]))

        let outcome = await f.client().refresh()
        #expect(outcome.rejected == [.config: .invalidSHA256Format, .content: .invalidSHA256Format])
        #expect(f.bundleRequests.isEmpty)
    }

    @Test("minAppVersion uygulamadan büyükse paket indirilmez; önceki önbellek kalır (RC-AC-4)")
    func minAppVersionSkipped() async {
        let f = Fixture()
        let v1 = TestBundles.config()
        let client = f.client(appVersion: "1.0")
        f.publish([.config: (v1, 1)])
        _ = await client.refresh()

        f.publish([.config: (TestBundles.config(qibla: false), 2)], etag: "\"m2\"", minAppVersion: "9.0.0")
        let outcome = await client.refresh()

        #expect(outcome.rejected == [.config: .requiresNewerApp(minAppVersion: "9.0.0")])
        #expect(f.bundleRequests.count == 1)
        #expect(f.cache.bundleData(for: .config) == v1)
    }

    @Test("Uygulama sürümü değişince saklı ETag gönderilmez; eskiden uyumsuz paket indirilir")
    func appUpdateInvalidatesETag() async {
        let f = Fixture()
        let data = TestBundles.config()
        f.publish([.config: (data, 1)], minAppVersion: "2.0.0")
        _ = await f.client(appVersion: "1.0.0").refresh()
        #expect(f.cache.bundleData(for: .config) == nil)

        let outcome = await f.client(appVersion: "2.0.0").refresh()
        #expect(f.manifestRequests.last?.headers["If-None-Match"] == nil)
        #expect(outcome.updated == [.config])
    }

    // MARK: - Geri yürütme koruması (RC-AC-14)

    @Test("Önbellekte v5 iken v4 reddedilir; v6 (içerik v4) kabul; aynı sürüm farklı sha reddedilir")
    func rollbackProtection() async {
        let f = Fixture()
        let client = f.client()
        let v4 = TestBundles.content(text: "dört")
        let v5 = TestBundles.content(text: "beş")
        f.publish([.content: (v5, 5)], etag: "\"m5\"")
        _ = await client.refresh()

        f.publish([.content: (v4, 4)], etag: "\"m4\"")
        let rollback = await client.refresh()
        #expect(rollback.rejected == [.content: .rollback(cachedVersion: 5, offeredVersion: 4)])
        #expect(f.bundleRequests.map(\.path) == [TestBundles.path(.content, 5)])
        #expect(f.cache.bundleData(for: .content) == v5)

        f.publish([.content: (TestBundles.content(text: "başka"), 5)], etag: "\"m5b\"")
        let reuse = await client.refresh()
        #expect(reuse.rejected == [.content: .versionReuse(version: 5)])
        #expect(f.bundleRequests.count == 1)
        #expect(f.cache.bundleData(for: .content) == v5)

        f.publish([.content: (v4, 6)], etag: "\"m6\"")
        let forward = await client.refresh()
        #expect(forward.updated == [.content])
        #expect(f.cache.bundleData(for: .content) == v4)
        #expect(f.cache.loadIndex().bundles[.content]?.version == 6)
    }

    // MARK: - Çevrimdışı ve hatalar (RC-AC-6)

    @Test("Çevrimdışı: önbellek varsa onun değerleri döner ve önbellek silinmez")
    func offlineKeepsCache() async {
        let f = Fixture()
        let client = f.client()
        let config = TestBundles.config(qibla: false)
        f.publish([.config: (config, 3)])
        _ = await client.refresh()

        f.server.respond(to: TestBundles.manifestPath, with: .failure(.notConnectedToInternet))
        let outcome = await client.refresh()

        #expect(outcome.status == .failed(.offline))
        let values = await client.currentValues()
        #expect(values[.config] == RemoteValues.Value(data: config, source: .cache(version: 3)))
        #expect(f.cache.etag() == "\"m1\"")
    }

    @Test("Çevrimdışı ve önbellek yok: etkin değer yoktur")
    func offlineWithoutCacheHasNoValues() async {
        let f = Fixture()
        f.server.respond(to: TestBundles.manifestPath, with: .failure(.notConnectedToInternet))
        let client = f.client()
        #expect(await client.refresh().status == .failed(.offline))
        let values = await client.currentValues()
        for kind in BundleKind.allCases {
            #expect(values[kind] == nil)
        }
    }

    @Test("Sunucu hatası tur başarısızlığıdır; önbellek değişmez")
    func serverErrorFails() async {
        let f = Fixture()
        f.server.respond(to: TestBundles.manifestPath, with: .status(500))
        #expect(await f.client().refresh().status == .failed(.httpStatus(500)))
        #expect(f.cache.manifestData() == nil)
        #expect(f.cache.loadIndex() == RemoteCache.Index())
    }

    // MARK: - Zaman aşımı (RC-FR-004)

    static let shortTimeouts = RemoteConfigClient.Timeouts(manifest: 0.2, bundle: 0.2, round: 1)

    @Test("Manifest zaman aşımı: tur başarısız, değerler değişmez")
    func manifestTimeout() async {
        let f = Fixture()
        f.server.respond(to: TestBundles.manifestPath, with: .ok(Data(), delay: .seconds(2)))
        let outcome = await f.client(timeouts: Self.shortTimeouts).refresh()
        #expect(outcome.status == .failed(.timeout))
        #expect(f.cache.loadIndex() == RemoteCache.Index())
    }

    @Test("Paket zaman aşımı: o kind ertelenir, diğerleri işlenir, ETag saklanmaz")
    func bundleTimeoutDefers() async {
        let f = Fixture()
        let content = TestBundles.content()
        let cities = TestBundles.cities()
        f.publish([.content: (content, 1), .cities: (cities, 1)])
        f.server.respond(to: TestBundles.path(.content, 1), with: .ok(content, delay: .seconds(2)))
        let client = f.client(timeouts: Self.shortTimeouts)

        let outcome = await client.refresh()
        #expect(outcome.status == .checked)
        #expect(outcome.updated == [.cities])
        #expect(outcome.deferred == [.content])
        #expect(f.cache.etag() == nil)

        // Bir sonraki tur ETag göndermez ve ertelenen paketi indirir.
        f.server.respond(to: TestBundles.path(.content, 1), with: .ok(content))
        let next = await client.refresh()
        #expect(f.manifestRequests.last?.headers["If-None-Match"] == nil)
        #expect(next.updated == [.content])
        #expect(f.cache.etag() == "\"m1\"")
    }

    @Test("Tur zaman aşımı: hiçbir şey yazılmaz")
    func roundTimeoutCommitsNothing() async {
        let f = Fixture()
        let config = TestBundles.config()
        f.publish([.config: (config, 1)])
        f.server.respond(to: TestBundles.path(.config, 1), with: .ok(config, delay: .milliseconds(800)))
        let timeouts = RemoteConfigClient.Timeouts(manifest: 1, bundle: 2, round: 0.3)

        let outcome = await f.client(timeouts: timeouts).refresh()
        #expect(outcome.status == .failed(.timeout))
        #expect(f.cache.loadIndex() == RemoteCache.Index())
        #expect(f.cache.manifestData() == nil)
    }

    @Test("Dosya indirme: Düşük Veri kapalı, yönlendirme/200 dışı hata, başka host reddedilir")
    func downloadFileBoundary() async throws {
        let f = Fixture()
        let client = f.client()
        let ok = f.server.baseURL.appending(path: "v1/audio/x.m4a")
        f.server.respond(to: "/v1/audio/x.m4a", with: .ok(Data("ses".utf8)))
        #expect(try await client.downloadFile(ok) == Data("ses".utf8))
        #expect(f.server.requests(to: "/v1/audio/x.m4a").allSatisfy { !$0.allowsConstrainedNetworkAccess })

        f.server.respond(to: "/v1/audio/r.m4a", with: .status(302, headers: ["Location": "https://evil.example.com/a.m4a"]))
        await #expect(throws: (any Error).self) { try await client.downloadFile(f.server.baseURL.appending(path: "v1/audio/r.m4a")) }
        await #expect(throws: (any Error).self) { try await client.downloadFile(URL(string: "https://evil.example.com/v1/audio/x.m4a")!) }
    }

    // MARK: - Politika ve tekilleştirme (RC-AC-12)

    @Test("Düşük Veri Modu'nda ilk indirme ve yenileme paketleri indirebilir (RC-FR-062)")
    func downloadsAllowConstrainedNetworkAccess() async {
        let f = Fixture()
        f.publish([.config: (TestBundles.config(), 1)])
        let client = f.client()
        #expect(await client.refresh().updated == [.config])

        f.publish([.config: (TestBundles.config(qibla: false), 2)], etag: "\"m2\"")
        #expect(await client.refresh().updated == [.config])
        #expect(f.manifestRequests.map(\.allowsConstrainedNetworkAccess) == [true, true])
        #expect(f.bundleRequests.map(\.allowsConstrainedNetworkAccess) == [true, true])
    }

    @Test("Bozuk paket aynı sürümle, saklı ETag kullanılmadan onarılır")
    func corruptBundleIsDownloadedAgain() async throws {
        let f = Fixture()
        let config = TestBundles.config()
        f.publish([.config: (config, 1)])
        let client = f.client()
        #expect(await client.refresh().updated == [.config])

        try Data("bozuk".utf8).write(to: f.cache.bundleFileURL(for: .config, version: 1))
        #expect(await client.currentValues()[.config] == nil)
        #expect(await client.refresh().updated == [.config])
        #expect(f.manifestRequests.map { $0.headers["If-None-Match"] } == [nil, nil])
        #expect(await client.currentValues().data(for: .config) == config)
    }

    @Test("Tüm paketler geçerli olmadan ilk indirme hazır sayılmaz")
    func bootstrapRequiresCompleteCache() async throws {
        let f = Fixture()
        let payload = try Dictionary(uniqueKeysWithValues: BundleKind.allCases.map { kind in
            (kind, (data: try RemoteFixture.data(kind), version: 1))
        })
        f.publish(payload)
        f.server.respond(to: TestBundles.path(.content, 1), with: .status(503))
        let client = f.client(validator: RemoteBundleValidation.typed)

        #expect(await client.refresh().deferred == [.content])
        #expect(!EffectiveRemoteConfig(values: await client.currentValues()).isReady)
        f.publish(payload)
        #expect(await client.refresh().updated == [.content])
        #expect(EffectiveRemoteConfig(values: await client.currentValues()).isReady)
    }

    @Test("İki eşzamanlı refresh() tek manifest isteği üretir (RC-FR-063)")
    func concurrentRefreshDeduplicated() async {
        let f = Fixture()
        let data = TestBundles.config()
        f.server.respond(to: TestBundles.path(.config, 1), with: .ok(data))
        let manifest = TestKeys.signedManifest(bundles: [.config: TestBundles.entry(for: data, version: 1)])
        f.server.respond(to: TestBundles.manifestPath, with: .ok(manifest, delay: .milliseconds(300)))
        let client = f.client()

        async let a = client.refresh()
        async let b = client.refresh()
        let (first, second) = await (a, b)

        #expect(first == second)
        #expect(f.manifestRequests.count == 1)
        #expect(f.bundleRequests.count == 1)

        // Tur bittikten sonra yeni tur yeniden ağa gider.
        _ = await client.refresh()
        #expect(f.manifestRequests.count == 2)
    }

    @Test("cancel() süren turu iptal eder; hiçbir şey yazılmaz (RC-FR-061)")
    func cancelRound() async {
        let f = Fixture()
        f.publish([.config: (TestBundles.config(), 1)])
        f.server.respond(to: TestBundles.manifestPath, with: .ok(Data(), delay: .seconds(5)))
        let client = f.client()

        async let outcome = client.refresh()
        try? await Task.sleep(for: .milliseconds(100))
        await client.cancel()
        #expect(await outcome.status == .failed(.cancelled))
        #expect(f.cache.loadIndex() == RemoteCache.Index())
    }

    // MARK: - Değişiklik bildirimi (RC-FR-025)

    @Test("Yeni etkin değer gelince changes() akışı yayın yapar")
    func changeStream() async throws {
        let f = Fixture()
        let config = TestBundles.config(qibla: false)
        f.publish([.config: (config, 2)])
        let client = f.client()
        let stream = await client.changes()

        _ = await client.refresh()

        var iterator = stream.makeAsyncIterator()
        let change = try #require(await iterator.next())
        #expect(change.kinds == [.config])
        #expect(change.values[.config] == RemoteValues.Value(data: config, source: .cache(version: 2)))
    }
}
