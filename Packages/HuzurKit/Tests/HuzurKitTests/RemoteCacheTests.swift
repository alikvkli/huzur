import Foundation
@testable import HuzurKit
import Testing

/// Her test için ayrı geçici önbellek dizini.
func makeTemporaryCache() -> RemoteCache {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("HuzurKitTests-\(UUID().uuidString)", isDirectory: true)
        .appendingPathComponent(RemoteCache.directoryName, isDirectory: true)
    return RemoteCache(directory: directory)
}

@Suite("Test altyapısı: StubURLProtocol + TestKeys (RC-T04)")
struct RemoteTestSupportTests {
    @Test("Test vektörü özel anahtarı vektördeki açık anahtarı üretir")
    func vectorKeyDerivesPublicKey() {
        #expect(TestKeys.vectorPrivateKey.publicKey.rawRepresentation == TestKeys.vectorPublicKeyRaw)
    }

    @Test("TestKeys ile imzalanan manifest iki test anahtarıyla da doğrulanır (RC-AC-1)")
    func signedManifestVerifies() throws {
        let entry = TestBundles.entry(for: TestBundles.config(), version: 3)
        for keyId in [TestKeys.vectorKeyId, TestKeys.secondKeyId] {
            let data = TestKeys.signedManifest(bundles: [.config: entry], keyId: keyId)
            let manifest = try TestKeys.verifier.verify(manifestData: data)
            #expect(manifest.keyId == keyId)
            #expect(manifest.bundles[.config] == entry)
        }
    }

    @Test("Sahte sunucu istekleri kaydeder, tanımsız yola 404 döner")
    func stubServerRecordsRequests() async throws {
        let server = StubServer()
        server.respond(to: "/v1/hello", with: .ok(Data("merhaba".utf8), headers: ["ETag": "\"x\""]))
        let session = server.makeSession()

        let (body, response) = try await session.data(from: server.baseURL.appendingPathComponent("v1/hello"))
        #expect(String(decoding: body, as: UTF8.self) == "merhaba")
        #expect((response as? HTTPURLResponse)?.value(forHTTPHeaderField: "ETag") == "\"x\"")

        let (_, missing) = try await session.data(from: server.baseURL.appendingPathComponent("v1/yok"))
        #expect((missing as? HTTPURLResponse)?.statusCode == 404)

        #expect(server.requests.map(\.path) == ["/v1/hello", "/v1/yok"])
        #expect(server.baseURL.host?.hasSuffix(".example.com") == true)
    }

    @Test("Sahte sunucu ağ hatası döndürebilir")
    func stubServerFailure() async {
        let server = StubServer()
        server.respond(to: "/v1/x", with: .failure(.notConnectedToInternet))
        await #expect(throws: URLError.self) {
            _ = try await server.makeSession().data(from: server.baseURL.appendingPathComponent("v1/x"))
        }
    }
}

@Suite("RemoteCache: App Group önbelleği, atomik yazım, okumada SHA (RC-T05)")
struct RemoteCacheTests {
    @Test("Paket yazılıp dizin işlenince okunur")
    func storeAndRead() throws {
        let cache = makeTemporaryCache()
        let data = TestBundles.content()
        let entry = TestBundles.entry(for: data, version: 4)

        try cache.storeBundle(data, kind: .content, entry: entry)
        var index = cache.loadIndex()
        index.bundles[.content] = entry
        try cache.commit(index)

        #expect(cache.bundleData(for: .content) == data)
        #expect(cache.loadIndex().bundles[.content] == entry)
        #expect(cache.bundleData(for: .config) == nil)
        #expect(FileManager.default.fileExists(atPath: cache.bundleFileURL(for: .content, version: 4).path))
    }

    @Test("SHA-256'sı girdiyle uyuşmayan paket yazılmaz")
    func storeRejectsHashMismatch() {
        let cache = makeTemporaryCache()
        let entry = TestBundles.entry(for: TestBundles.content(text: "A"), version: 1)
        #expect(throws: RemoteCacheError.hashMismatch) {
            try cache.storeBundle(TestBundles.content(text: "B"), kind: .content, entry: entry)
        }
        #expect(!FileManager.default.fileExists(atPath: cache.bundleFileURL(for: .content, version: 1).path))
    }

    @Test("Okumada SHA tutmazsa dosya silinir ve paket yok sayılır (RC-FR-022)")
    func corruptedFileIsMissing() throws {
        let cache = makeTemporaryCache()
        let data = TestBundles.cities()
        let entry = TestBundles.entry(for: data, version: 2)
        try cache.storeBundle(data, kind: .cities, entry: entry)
        try cache.commit(RemoteCache.Index(bundles: [.cities: entry]))

        let url = cache.bundleFileURL(for: .cities, version: 2)
        try Data("bozuk".utf8).write(to: url)

        #expect(cache.bundleData(for: .cities) == nil)
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test("İşlenmemiş yazım görünmez; dizin işlenene kadar eski sürüm etkin kalır (RC-FR-021)")
    func uncommittedWriteInvisible() throws {
        let cache = makeTemporaryCache()
        let v1 = TestBundles.content(text: "v1")
        let v2 = TestBundles.content(text: "v2")
        let e1 = TestBundles.entry(for: v1, version: 1)
        let e2 = TestBundles.entry(for: v2, version: 2)

        try cache.storeBundle(v1, kind: .content, entry: e1)
        try cache.commit(RemoteCache.Index(bundles: [.content: e1]))

        try cache.storeBundle(v2, kind: .content, entry: e2) // tur yarıda kaldı
        #expect(cache.bundleData(for: .content) == v1)

        try cache.commit(RemoteCache.Index(bundles: [.content: e2]))
        #expect(cache.bundleData(for: .content) == v2)
        // Eski sürüm dosyası temizlenir.
        #expect(!FileManager.default.fileExists(atPath: cache.bundleFileURL(for: .content, version: 1).path))
    }

    @Test("Manifest ve ETag saklanır; ETag nil ise silinir")
    func manifestAndETag() throws {
        let cache = makeTemporaryCache()
        #expect(cache.manifestData() == nil)
        #expect(cache.etag() == nil)

        let manifest = TestKeys.signedManifest(bundles: [:])
        try cache.storeManifest(manifest, etag: "\"abc\"")
        #expect(cache.manifestData() == manifest)
        #expect(cache.etag() == "\"abc\"")

        try cache.storeManifest(manifest, etag: nil)
        #expect(cache.etag() == nil)
        #expect(cache.manifestData() == manifest)
    }

    @Test("Dizin alanları gidiş-dönüşte korunur; bozuk dizin boş sayılır")
    func indexRoundTripAndCorruption() throws {
        let cache = makeTemporaryCache()
        #expect(cache.loadIndex() == RemoteCache.Index())

        let checked = Date(timeIntervalSince1970: 1_800_000_000)
        let index = RemoteCache.Index(
            bundles: [.config: BundleEntry(version: 3, sha256: String(repeating: "a", count: 64), minAppVersion: "1.0")],
            lastCheckedAt: checked,
            appVersion: "1.2.0"
        )
        try cache.commit(index)
        #expect(cache.loadIndex() == index)

        try Data("{bozuk".utf8).write(to: cache.directory.appendingPathComponent("index.json"))
        #expect(cache.loadIndex() == RemoteCache.Index())
    }

    @Test("removeAll önbelleği temizler")
    func removeAll() throws {
        let cache = makeTemporaryCache()
        let data = TestBundles.config()
        let entry = TestBundles.entry(for: data, version: 1)
        try cache.storeBundle(data, kind: .config, entry: entry)
        try cache.commit(RemoteCache.Index(bundles: [.config: entry]))
        try cache.storeManifest(Data("{}".utf8), etag: "e")

        cache.removeAll()
        #expect(cache.bundleData(for: .config) == nil)
        #expect(cache.manifestData() == nil)
        #expect(cache.etag() == nil)
        #expect(cache.loadIndex() == RemoteCache.Index())
    }
}

@Suite("RemoteValues + EmbeddedDefaults (RC-T06, RC-FR-023, RC-NFR-001)")
struct RemoteValuesTests {
    @Test("Her kind için gömülü varsayılan bulunur ve JSON nesnesidir (Anayasa II)")
    func embeddedDefaultsCoverAllKinds() throws {
        let embedded = EmbeddedDefaults.standard
        for kind in BundleKind.allCases {
            let data = embedded.data(for: kind)
            let object = try JSONSerialization.jsonObject(with: data)
            #expect(object is [String: Any], "\(kind) gömülü varsayılanı JSON nesnesi değil")
            #expect(RemoteBundleValidation.isJSONObject(kind, data))
        }
    }

    @Test("Gömülü config sözleşme §3.2 alanlarını taşır")
    func embeddedConfigShape() throws {
        let data = EmbeddedDefaults.standard.data(for: .config)
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let flags = try #require(object["flags"] as? [String: Bool])
        #expect(Set(flags.keys) == ["ramadanMode", "liveActivity", "qibla", "metrics", "tracking", "kerahat", "dailyContent", "favorites", "widgets", "announcements", "dhikr"])
        #expect(object["minSupportedAppVersion"] as? String == "1.0.0")
    }

    @Test("Önbellek yoksa tüm değerler gömülü varsayılandan gelir")
    func emptyCacheUsesEmbedded() {
        let values = RemoteValues.load(cache: makeTemporaryCache())
        for kind in BundleKind.allCases {
            #expect(values[kind].source == .embedded)
            #expect(values.data(for: kind) == EmbeddedDefaults.standard.data(for: kind))
        }
        #expect(RemoteValues.load(cache: nil) == values)
    }

    @Test("Geçerli önbellek gömülü varsayılanın önüne geçer; bozuk önbellek gömülüye düşer (RC-AC-6)")
    func cachePrecedenceAndCorruption() throws {
        let cache = makeTemporaryCache()
        let data = TestBundles.content(text: "uzak")
        let entry = TestBundles.entry(for: data, version: 7)
        try cache.storeBundle(data, kind: .content, entry: entry)
        try cache.commit(RemoteCache.Index(bundles: [.content: entry]))

        let values = RemoteValues.load(cache: cache)
        #expect(values[.content] == RemoteValues.Value(data: data, source: .cache(version: 7)))
        #expect(values[.config].source == .embedded)

        try Data("bozuk".utf8).write(to: cache.bundleFileURL(for: .content, version: 7))
        let fallback = RemoteValues.load(cache: cache)
        #expect(fallback[.content].source == .embedded)
        #expect(fallback.data(for: .content) == EmbeddedDefaults.standard.data(for: .content))
    }
}
