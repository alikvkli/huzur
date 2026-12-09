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

    @Test("Başarılı kurulum: dosya yazılır, currentName yeni ad olur, eski adhan-*.caf silinir")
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
        #expect(!FileManager.default.fileExists(atPath: dir.appendingPathComponent("adhan-000000000000.caf").path))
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

    @Test("İndirme ya da çevirme hatası varsayılana düşürür; audio nil varsayılana döner ve eski dosyayı siler")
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
        #expect((try? FileManager.default.contentsOfDirectory(atPath: dir.path))?.isEmpty == true)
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
}
