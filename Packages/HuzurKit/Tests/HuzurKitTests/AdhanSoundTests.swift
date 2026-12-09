import CryptoKit
import Foundation
import HuzurKit
import Testing

private func sha(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }

private func tempDir() -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("adhan-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private func makeStore(_ dir: URL) -> AdhanSoundStore {
    AdhanSoundStore(directory: dir, defaults: UserDefaults(suiteName: "adhan-\(UUID().uuidString)")!)
}

@Suite("Ezan sesi panelden (§8.5)")
struct AdhanSoundTests {
    let payload = Data("m4a-bayt".utf8)
    let base = URL(string: "https://cdn.example.com")!

    private func audio(sha256: String) -> AdhanAudio {
        AdhanAudio(path: "v1/audio/\(sha256).m4a", sha256: sha256, durationMs: 24000)
    }

    @Test("config.audio.adhan çözülür; null ya da eksik alan nil olur")
    func decodesConfigAudio() throws {
        let h = String(repeating: "a", count: 64)
        let with = try ConfigBundle.decode(Data("""
        {"flags": {}, "minSupportedAppVersion": "1.0.0",
         "audio": {"adhan": {"path": "v1/audio/\(h).m4a", "sha256": "\(h)", "durationMs": 24000}}}
        """.utf8))
        #expect(with.audio?.adhan == AdhanAudio(path: "v1/audio/\(h).m4a", sha256: h, durationMs: 24000))
        let null = try ConfigBundle.decode(Data(#"{"flags": {}, "minSupportedAppVersion": "1.0.0", "audio": {"adhan": null}}"#.utf8))
        #expect(null.audio?.adhan == nil)
        let missing = try ConfigBundle.decode(Data(#"{"flags": {}, "minSupportedAppVersion": "1.0.0"}"#.utf8))
        #expect(missing.audio?.adhan == nil)
    }

    @Test("Ad üretimi: adhan-<sha256 ilk 12>.caf")
    func fileName() {
        let h = "0123456789abcdef" + String(repeating: "0", count: 48)
        #expect(AdhanSoundStore.fileName(forSHA256: h) == "adhan-0123456789ab.caf")
    }

    @Test("Başarılı kurulum: dosya yazılır, currentName yeni ad olur, yabancı dosyaya dokunulmaz")
    func installsAndCleansOld() async throws {
        let dir = tempDir()
        try Data("eski".utf8).write(to: dir.appendingPathComponent("adhan-000000000000.caf"))
        try Data("baska".utf8).write(to: dir.appendingPathComponent("diger.caf"))
        let store = makeStore(dir)
        let h = sha(payload)
        let changed = await store.update(
            audio: audio(sha256: h), baseURL: base,
            fetch: { _ in payload },
            convert: { data, dest in try data.write(to: dest) }
        )
        #expect(changed)
        #expect(store.currentName == "adhan-\(h.prefix(12)).caf")
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent(store.currentName).path))
        // En fazla iki adhan-*.caf: yeni + bir önceki (eski dosya hemen silinmez).
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("adhan-000000000000.caf").path))
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("diger.caf").path))
    }

    @Test("sha256 uyuşmazlığında varsayılana düşer ve dosya yazılmaz")
    func shaMismatchFallsBack() async {
        let dir = tempDir()
        let store = makeStore(dir)
        let changed = await store.update(
            audio: audio(sha256: String(repeating: "b", count: 64)), baseURL: base,
            fetch: { _ in payload }, convert: { data, dest in try data.write(to: dest) }
        )
        #expect(!changed)
        #expect(store.currentName == AdhanSoundStore.defaultName)
        #expect((try? FileManager.default.contentsOfDirectory(atPath: dir.path))?.isEmpty == true)
    }

    @Test("İndirme ya da çevirme hatası varsayılana düşürür; audio nil varsayılana döner")
    func failuresAndNil() async {
        let dir = tempDir()
        let store = makeStore(dir)
        let h = sha(payload)
        struct Boom: Error {}
        _ = await store.update(audio: audio(sha256: h), baseURL: base, fetch: { _ in throw Boom() }, convert: { _, _ in })
        #expect(store.currentName == AdhanSoundStore.defaultName)
        _ = await store.update(audio: audio(sha256: h), baseURL: base, fetch: { _ in payload }, convert: { _, _ in throw Boom() })
        #expect(store.currentName == AdhanSoundStore.defaultName)
        _ = await store.update(audio: audio(sha256: h), baseURL: base, fetch: { _ in payload }, convert: { d, u in try d.write(to: u) })
        #expect(store.currentName != AdhanSoundStore.defaultName)
        let changed = await store.update(audio: nil, baseURL: base, fetch: { _ in payload }, convert: { _, _ in })
        #expect(changed)
        #expect(store.currentName == AdhanSoundStore.defaultName)
    }

    @Test("Planlayıcı etkin adı kullanır: yalnız .adhan için currentName, diğerleri nil")
    func plannerUsesCurrentName() async {
        let dir = tempDir()
        let store = makeStore(dir)
        #expect(store.soundFileName(for: .adhan) == AdhanSoundStore.defaultName)
        let h = sha(payload)
        _ = await store.update(audio: audio(sha256: h), baseURL: base, fetch: { _ in payload }, convert: { d, u in try d.write(to: u) })
        #expect(store.soundFileName(for: .adhan) == "adhan-\(h.prefix(12)).caf")
        #expect(store.soundFileName(for: .system) == nil)
        #expect(store.soundFileName(for: .silent) == nil)
    }

    @Test("Kayıtlı dosya silinmişse currentName varsayılana döner")
    func missingFileFallsBack() async throws {
        let dir = tempDir()
        let store = makeStore(dir)
        let h = sha(payload)
        _ = await store.update(audio: audio(sha256: h), baseURL: base, fetch: { _ in payload }, convert: { d, u in try d.write(to: u) })
        try FileManager.default.removeItem(at: dir.appendingPathComponent(store.currentName))
        #expect(store.currentName == AdhanSoundStore.defaultName)
    }

    private func install(_ store: AdhanSoundStore, _ data: Data) async {
        _ = await store.update(audio: audio(sha256: sha(data)), baseURL: base, fetch: { _ in data }, convert: { d, u in try d.write(to: u) })
    }

    private func adhanFiles(_ dir: URL) -> Set<String> {
        Set(((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).filter { $0.hasPrefix("adhan-") })
    }

    @Test("En fazla iki adhan-*.caf kalır: etkin + bir önceki")
    func keepsAtMostTwo() async {
        let dir = tempDir()
        let store = makeStore(dir)
        let a = Data("a".utf8), b = Data("b".utf8), c = Data("c".utf8)
        await install(store, a)
        await install(store, b)
        #expect(adhanFiles(dir).count == 2)
        await install(store, c)
        let files = adhanFiles(dir)
        #expect(files.count == 2)
        #expect(files.contains(AdhanSoundStore.fileName(forSHA256: sha(c))))
        #expect(files.contains(AdhanSoundStore.fileName(forSHA256: sha(b))))
    }

    @Test("İptal: hiçbir şey değişmez, hata gibi varsayılana düşülmez")
    func cancellationChangesNothing() async {
        let dir = tempDir()
        let store = makeStore(dir)
        await install(store, payload)
        let name = store.currentName
        let other = Data("baska".utf8)
        for error in [CancellationError() as Error, URLError(.cancelled)] {
            let changed = await store.update(audio: audio(sha256: sha(other)), baseURL: base, fetch: { _ in throw error }, convert: { _, _ in })
            #expect(!changed)
            #expect(store.currentName == name)
        }
    }

    @Test("CDN sınırı: bozuk sha256 ve uyuşmayan yol reddedilir; URL yoldan üretilir")
    func rejectsBadShaAndPath() async {
        let dir = tempDir()
        let store = makeStore(dir)
        let h = sha(payload)
        final class Box: @unchecked Sendable { var urls: [URL] = [] }
        let box = Box()
        let fetch: AdhanSoundStore.Fetch = { url in box.urls.append(url); return payload }
        let convert: AdhanSoundStore.Convert = { d, u in try d.write(to: u) }
        for bad in [
            AdhanAudio(path: "v1/audio/\(h.uppercased()).m4a", sha256: h.uppercased(), durationMs: 1),
            AdhanAudio(path: "v1/audio/../x.m4a", sha256: h, durationMs: 1),
            AdhanAudio(path: "https://evil.example.com/v1/audio/\(h).m4a", sha256: h, durationMs: 1),
            AdhanAudio(path: "v1/audio/abc.m4a", sha256: "abc", durationMs: 1),
        ] {
            _ = await store.update(audio: bad, baseURL: base, fetch: fetch, convert: convert)
        }
        #expect(box.urls.isEmpty)
        #expect(store.currentName == AdhanSoundStore.defaultName)
        _ = await store.update(audio: audio(sha256: h), baseURL: base, fetch: fetch, convert: convert)
        #expect(box.urls == [URL(string: "https://cdn.example.com/v1/audio/\(h).m4a")!])
    }

    @Test("Önbellek isabeti tam sha256'ya bakar; aynı 12 haneli önek farklı içerikle yeniden indirilir")
    func cacheHitUsesFullSHA() async {
        let dir = tempDir()
        let store = makeStore(dir)
        await install(store, payload)
        let h = sha(payload)
        final class Counter: @unchecked Sendable { var n = 0 }
        let counter = Counter()
        _ = await store.update(audio: audio(sha256: h), baseURL: base, fetch: { _ in counter.n += 1; return payload }, convert: { _, _ in })
        #expect(counter.n == 0)
        let other = Data("x".utf8)
        let fake = String(h.prefix(12)) + String(sha(other).dropFirst(12))
        _ = await store.update(audio: audio(sha256: fake), baseURL: base, fetch: { _ in counter.n += 1; return other }, convert: { _, _ in })
        #expect(counter.n == 1)
        #expect(store.currentName == AdhanSoundStore.defaultName)
    }

    @Test("İndirme izni yokken: önbellek kullanılır, indirme yapılmaz; audio nil yine uygulanır")
    func noDownloadWhenNotAllowed() async {
        let dir = tempDir()
        let store = makeStore(dir)
        await install(store, payload)
        let other = Data("yeni".utf8)
        final class Counter: @unchecked Sendable { var n = 0 }
        let counter = Counter()
        let changed = await store.update(audio: audio(sha256: sha(other)), baseURL: base, allowDownload: false,
                                         fetch: { _ in counter.n += 1; return other }, convert: { _, _ in })
        #expect(!changed)
        #expect(counter.n == 0)
        #expect(store.currentName == AdhanSoundStore.fileName(forSHA256: sha(payload)))
        let cleared = await store.update(audio: nil, baseURL: base, allowDownload: false, fetch: { _ in other }, convert: { _, _ in })
        #expect(cleared)
        #expect(store.currentName == AdhanSoundStore.defaultName)
    }
}
