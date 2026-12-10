import Foundation
import HuzurKit
import Synchronization
import Testing

private func day(_ iso: String) -> CivilDate { CivilDate(strictISO: iso)! }

private func hex(_ character: Character) -> String { String(repeating: character, count: 64) }

private func image(
    _ id: String, category: String = "cuma", sortOrder: Int = 0,
    _ extra: [String: Any] = [:]
) -> [String: Any] {
    [
        "id": id, "type": "image", "category": category, "width": 1080, "height": 1920, "color": "#2F4F45",
        "alt": "Hayırlı Cumalar.", "sortOrder": sortOrder,
        "thumb": ["sha256": hex("a"), "bytes": 10], "full": ["sha256": hex("b"), "bytes": 20],
    ].merging(extra) { $1 }
}

private func bundleData(_ items: [[String: Any]], categories: [String] = ["cuma", "kandil"]) throws -> Data {
    try JSONSerialization.data(withJSONObject: [
        "categories": categories.enumerated().map { ["key": $1, "name": $1.capitalized, "sortOrder": $0] },
        "items": items,
    ])
}

private func bundle(_ items: [[String: Any]]) throws -> GreetingsBundle {
    try GreetingsBundle.decode(bundleData(items))
}

@Suite("Tebrikler: paket ve akış (TB-FR-005, 040, 041)")
struct GreetingsBundleTests {
    @Test("Örnek paket görsel ve video olarak çözülür")
    func decodesFixture() throws {
        let bundle = try GreetingsBundle.decode(RemoteFixture.data(.greetings))
        #expect(bundle.categories.map(\.key) == ["cuma", "kandil", "bayram", "ramazan"])
        #expect(bundle.items.map(\.id) == ["g-cuma-1", "g-kandil-1"])
        #expect(bundle.items[0].primaryFile.path == "v1/greetings/\(hex("b")).jpg")
        let video = bundle.items[1]
        #expect(video.isVideo)
        #expect(video.previewFile.format == .jpg)
        #expect(video.primaryFile.path == "v1/greetings/\(hex("d")).mp4")
        #expect(try RemoteFixture.effective().greetings == bundle)
    }

    @Test("Geçersiz ve bilinmeyen türdeki öğe atlanır, kimliği korunur")
    func skipsInvalidItems() throws {
        let decoded = try bundle([
            image("ok"),
            image("ses", ["type": "audio"]),
            image("bosAlt", ["alt": "  "]),
            image("kategoriYok", category: "yok"),
            image("kotuSha", ["full": ["sha256": "../../x", "bytes": 1]]),
            image("kotuTarih", ["visibleFrom": "2026-13-01"]),
            image("tersAralik", ["visibleFrom": "2026-12-12", "visibleUntil": "2026-12-11"]),
            image("onaysiz", ["reviewed": false]),
            image("ok", sortOrder: 5),
        ])
        #expect(decoded.items.map(\.id) == ["ok"])
        #expect(decoded.packageIDs.isSuperset(of: ["ses", "kotuSha", "onaysiz"]))
    }

    @Test("items ya da categories yoksa paket reddedilir")
    func rejectsMissingFields() {
        #expect(throws: (any Error).self) { try GreetingsBundle.decode(Data(#"{"items":[]}"#.utf8)) }
        #expect(throws: (any Error).self) { try GreetingsBundle.decode(Data(#"{"categories":[]}"#.utf8)) }
    }

    @Test("greetings isteğe bağlıdır: yokluğu hazır olmayı engellemez")
    func optionalForReadiness() throws {
        let values = try Dictionary(uniqueKeysWithValues: BundleKind.allCases.filter { $0 != .greetings }.map {
            ($0, RemoteValues.Value(data: try RemoteFixture.data($0), source: .fixture))
        })
        let config = EffectiveRemoteConfig(values: RemoteValues(values: values))
        #expect(config.greetings == nil)
        #expect(config.isReady)
    }

    @Test("Tarih penceresi iki uç dahildir")
    func visibilityWindow() throws {
        let feed = GreetingFeed(bundle: try bundle([
            image("dunBitti", ["visibleUntil": "2026-12-09"]),
            image("bugunBitiyor", ["visibleUntil": "2026-12-10"]),
            image("bugunBasliyor", ["visibleFrom": "2026-12-10"]),
            image("yarin", ["visibleFrom": "2026-12-11"]),
        ]), today: day("2026-12-10"))
        #expect(feed.items().map(\.id) == ["bugunBasliyor", "bugunBitiyor"])
    }

    @Test("Bugün Türkiye gününe göredir")
    func turkeyDay() throws {
        let decoded = try bundle([image("a", ["visibleFrom": "2026-12-11"])])
        let lateUTC = RFC3339Timestamp.parseUTC("2026-12-10T22:00:00Z")!
        #expect(GreetingFeed(bundle: decoded, now: lateUTC).items().count == 1)
    }

    @Test("Sıralama ve filtreler")
    func sortAndFilter() throws {
        let feed = GreetingFeed(bundle: try bundle([
            image("z", sortOrder: 1),
            image("tarihsiz"),
            image("eski", ["date": "2026-01-01"]),
            image("yeni", ["date": "2026-12-01"]),
            image("k", category: "kandil", sortOrder: 2),
        ]), today: day("2026-12-10"))
        #expect(feed.items().map(\.id) == ["yeni", "eski", "tarihsiz", "z", "k"])
        #expect(feed.items(.category("kandil")).map(\.id) == ["k"])
        #expect(feed.items(.favorites(["k", "eski", "kalkmis"])).map(\.id) == ["eski", "k"])
    }

    @Test("Öneri satırı: özel gün, yoksa Cuma")
    func suggestion() throws {
        let decoded = try bundle([image("c"), image("k", category: "kandil", ["date": "2026-12-11"])])
        #expect(GreetingFeed(bundle: decoded, today: day("2026-12-11")).suggestedCategory == "kandil")
        #expect(GreetingFeed(bundle: decoded, today: day("2026-12-18")).suggestedCategory == "cuma")
        #expect(GreetingFeed(bundle: decoded, today: day("2026-12-17")).suggestedCategory == nil)
        #expect(GreetingFeed(bundle: nil, today: day("2026-12-18")).suggestedCategory == nil)
    }

    @Test("Sayfalayıcı 20'şer yükler")
    func paging() throws {
        let items = (0..<45).map { image(String(format: "g%02d", $0), sortOrder: $0) }
        var pager = GreetingPager(GreetingFeed(bundle: try bundle(items), today: day("2026-12-10")).items())
        #expect(pager.items.count == 20)
        let early = pager.loadMoreIfNeeded(visible: "g10")
        let second = pager.loadMoreIfNeeded(visible: "g15")
        #expect(!early && second)
        #expect(pager.items.count == 40)
        let third = pager.loadMoreIfNeeded(visible: "g39")
        #expect(third)
        #expect(pager.items.count == 45)
        #expect(!pager.hasMore)
        #expect(pager.upcoming(after: "g42").map(\.id) == ["g43", "g44"])
    }

    @MainActor
    @Test("Favoriler kalıcıdır; paketten kalkan kimlik düşer")
    func favorites() throws {
        let suite = "greetings-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = GreetingFavoritesStore(defaults: defaults)
        store.setFavorite("a", isFavorite: true)
        store.setFavorite("gelecekTur", isFavorite: true)
        store.setFavorite("kalkan", isFavorite: true)
        store.setFavorite("silinen", isFavorite: true)
        store.setFavorite("silinen", isFavorite: false)
        #expect(GreetingFavoritesStore(defaults: defaults).load() == ["a", "gelecekTur", "kalkan"])
        let pruned = store.prune(keeping: try bundle([image("a"), image("gelecekTur", ["type": "audio"])]))
        #expect(pruned == ["a", "gelecekTur"])
        #expect(store.load() == pruned)
    }
}

@Suite("Tebrikler: dosya önbelleği (TB-FR-040, 042, 072)")
struct GreetingFileStoreTests {
    private final class Clock: Sendable {
        private let seconds = Mutex(1_000_000.0)
        func tick() -> Date {
            seconds.withLock { $0 += 10; return Date(timeIntervalSince1970: $0) }
        }
    }

    private struct Fixture {
        let server = StubServer()
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let clock = Clock()

        func store(limits: GreetingFileStore.Limits = .standard) -> GreetingFileStore {
            let clock = clock
            return GreetingFileStore(
                directory: directory,
                downloader: RemoteFileDownloader(baseURL: server.baseURL, session: server.makeSession()),
                limits: limits,
                now: { clock.tick() }
            )
        }

        /// Dosyayı `Range` destekli olarak sunar ve tanımını döner.
        func serve(_ data: Data, _ format: GreetingFile.Format = .jpg, body: Data? = nil) -> GreetingFile {
            let file = GreetingFile(sha256: SHA256Hex.hash(data), bytes: data.count, format: format)
            let body = body ?? data
            server.respond(to: "/" + file.path) { request in
                guard let range = request.value(forHTTPHeaderField: "Range")?.dropFirst("bytes=".count) else {
                    return .ok(body)
                }
                let bounds = range.split(separator: "-", omittingEmptySubsequences: false)
                let start = Int(bounds[0])!
                let end = min(Int(bounds[1]) ?? body.count - 1, body.count - 1)
                return StubServer.Response(status: 206, body: body.subdata(in: start..<(end + 1)))
            }
            return file
        }

        func ranges(_ file: GreetingFile) -> [String?] {
            server.requests.filter { $0.path == "/" + file.path }.map { $0.headers["Range"] }
        }
    }

    private func payload(_ byte: UInt8, _ count: Int = 100) -> Data { Data(repeating: byte, count: count) }

    @Test("Dosya bir kez indirilir, anonim istenir ve önbellekten okunur")
    func downloadsOnce() async throws {
        let f = Fixture()
        let file = f.serve(payload(1))
        let store = f.store()
        async let first = store.file(file)
        async let second = store.file(file)
        let urls = try await [first, second, store.file(file)]
        #expect(Set(urls).count == 1)
        #expect(try Data(contentsOf: urls[0]) == payload(1))
        #expect(f.server.requests.count == 1)
        #expect(store.remoteURL(for: file) == f.server.baseURL.appending(path: file.path))
    }

    @Test("sha256'sı uymayan dosya önbelleğe girmez (AC-3)")
    func rejectsCorruptDownload() async {
        let f = Fixture()
        let file = f.serve(payload(1), body: payload(2))
        let store = f.store()
        await #expect(throws: GreetingFileStore.StoreError.hashMismatch) { try await store.file(file) }
        #expect(await store.cachedFile(file) == nil)
    }

    @Test("Diskte bozulan dosya silinir ve yeniden indirilir")
    func removesCorruptCache() async throws {
        let f = Fixture()
        let file = f.serve(payload(1))
        let store = f.store()
        let url = try await store.file(file)
        try payload(9).write(to: url)
        #expect(await store.cachedFile(file) == nil)
        #expect(!FileManager.default.fileExists(atPath: url.path))
        _ = try await store.file(file)
        #expect(f.server.requests.count == 2)
    }

    @Test("Boyut sınırını aşan dosya reddedilir")
    func rejectsTooLarge() async {
        let f = Fixture()
        let file = f.serve(payload(1))
        let store = f.store(limits: .init(imageFileBytes: 50))
        await #expect(throws: GreetingFileStore.StoreError.tooLarge) { try await store.file(file) }
        #expect(f.server.requests.isEmpty)
    }

    @Test("LRU: en uzun süredir kullanılmayan görsel silinir; videonun sınırı ayrıdır")
    func evictsLeastRecentlyUsed() async throws {
        let f = Fixture()
        let a = f.serve(payload(1)), b = f.serve(payload(2)), c = f.serve(payload(3))
        let v1 = f.serve(payload(4), .mp4), v2 = f.serve(payload(5), .mp4)
        let store = f.store(limits: .init(imageCacheBytes: 250, videoCacheBytes: 150))
        _ = try await store.file(v1)
        _ = try await store.file(a)
        _ = try await store.file(b)
        #expect(await store.cachedFile(a) != nil) // a artık b'den yeni
        _ = try await store.file(c)
        #expect(await store.cachedFile(b) == nil)
        #expect(await store.cachedFile(a) != nil)
        #expect(await store.cachedFile(c) != nil)
        #expect(await store.cachedFile(v1) != nil)
        _ = try await store.file(v2)
        #expect(await store.cachedFile(v1) == nil)
        #expect(await store.cachedFile(a) != nil)
    }

    @Test("Videonun yalnızca başı iner; tam indirme kaldığı yerden sürer")
    func videoHeadThenResume() async throws {
        let f = Fixture()
        let data = Data((0..<100).map { UInt8($0) })
        let file = f.serve(data, .mp4)
        let store = f.store(limits: .init(videoHeadBytes: 30))
        await store.prefetchHead(file)
        #expect(f.ranges(file) == ["bytes=0-29"])
        #expect(await store.cachedFile(file) == nil)
        let url = try await store.file(file)
        #expect(try Data(contentsOf: url) == data)
        #expect(f.ranges(file) == ["bytes=0-29", "bytes=30-"])
    }

    @Test("Bozuk video başı atılır, dosya baştan indirilir")
    func corruptHeadRestarts() async throws {
        let f = Fixture()
        let data = Data((0..<100).map { UInt8($0) })
        let file = f.serve(data, .mp4)
        let store = f.store(limits: .init(videoHeadBytes: 30))
        await store.prefetchHead(file)
        try payload(9, 30).write(to: f.directory.appendingPathComponent("videos/\(file.sha256).part"))
        let url = try await store.file(file)
        #expect(try Data(contentsOf: url) == data)
        #expect(f.ranges(file) == ["bytes=0-29", "bytes=30-", nil])
    }

    @Test("Önden getirme: sonraki N görsel ve yalnızca ilk videonun başı")
    func prefetch() async throws {
        let f = Fixture()
        let thumb = f.serve(payload(1)), full = f.serve(payload(2)), poster = f.serve(payload(3))
        let video = f.serve(payload(4), .mp4), later = f.serve(payload(5), .mp4), beyond = f.serve(payload(6))
        func ref(_ file: GreetingFile) -> [String: Any] { ["sha256": file.sha256, "bytes": file.bytes] }
        func videoItem(_ id: String, _ file: GreetingFile, _ order: Int) -> [String: Any] {
            image(id, sortOrder: order, ["type": "video", "durationMs": 1000, "poster": ref(poster), "video": ref(file)])
        }
        let items = try bundle([
            image("a", sortOrder: 0, ["thumb": ref(thumb), "full": ref(full)]),
            videoItem("b", video, 1),
            videoItem("c", later, 2),
            image("d", sortOrder: 3, ["thumb": ref(beyond), "full": ref(beyond)]),
        ]).items
        let store = f.store(limits: .init(videoHeadBytes: 30))

        await store.prefetch(items, count: 3)

        for file in [thumb, full, poster] {
            #expect(await store.cachedFile(file) != nil)
        }
        #expect(f.ranges(video) == ["bytes=0-29"])
        #expect(f.ranges(later).isEmpty)
        #expect(f.ranges(beyond).isEmpty)
        #expect(f.server.requests.first { $0.path == "/" + video.path }?.allowsConstrainedNetworkAccess == false)
    }
}
