import CryptoKit
import Foundation
import os

/// `config.audio.adhan` (sözleşme §8.5): panelde "Uygulamada" işaretli ezan sesi.
public struct AdhanAudio: Sendable, Hashable, Decodable {
    public let path: String
    public let sha256: String
    public let durationMs: Int

    public init(path: String, sha256: String, durationMs: Int) {
        self.path = path
        self.sha256 = sha256
        self.durationMs = durationMs
    }
}

/// `config.audio` alanı. Bozuk `adhan` yok sayılır (`nil` → gömülü varsayılan).
public struct AudioConfig: Sendable, Hashable, Decodable {
    public let adhan: AdhanAudio?

    private enum CodingKeys: String, CodingKey { case adhan }

    public init(adhan: AdhanAudio?) { self.adhan = adhan }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        adhan = (try? c.decodeIfPresent(AdhanAudio.self, forKey: .adhan)) ?? nil
    }
}

/// Etkin ezan sesi adının tek kaynağı. Bildirim ve alarm planlayıcıları adı buradan alır.
///
/// Ağ yok: indirme `fetch` kapanışıyla dışarıdan (RemoteSync) verilir; çevirme `convert` ile (varsayılan AVFoundation).
/// Her hata gömülü varsayılana (`adhan_short.caf`) düşer.
public struct AdhanSoundStore: Sendable {
    public static let defaultName = "adhan_short.caf"
    private static let logger = Logger(subsystem: "com.cloudkit.vakit.app", category: "AdhanSound")
    static let filePrefix = "adhan-"
    private static let defaultsKey = "vakit.adhan.currentName.v1"
    private static let shaKey = "vakit.adhan.sha256.v1"

    public typealias Fetch = @Sendable (URL) async throws -> Data
    public typealias Convert = @Sendable (_ source: Data, _ destination: URL) throws -> Void

    private let directory: URL
    nonisolated(unsafe) private let defaults: UserDefaults

    /// - Parameter directory: genellikle `Library/Sounds`.
    public init(directory: URL, defaults: UserDefaults) {
        self.directory = directory
        self.defaults = defaults
    }

    /// Uygulamanın `Library/Sounds` klasörü.
    public static func library(defaults: UserDefaults = .standard) -> AdhanSoundStore {
        let lib = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
        return AdhanSoundStore(directory: lib.appendingPathComponent("Sounds", isDirectory: true), defaults: defaults)
    }

    public static func fileName(forSHA256 sha: String) -> String {
        "\(filePrefix)\(sha.prefix(12).lowercased()).caf"
    }

    /// Etkin ses dosyası adı; kayıtlı dosya yoksa gömülü varsayılan.
    public var currentName: String {
        guard let name = defaults.string(forKey: Self.defaultsKey),
              name.hasPrefix(Self.filePrefix),
              FileManager.default.fileExists(atPath: directory.appendingPathComponent(name).path)
        else { return Self.defaultName }
        return name
    }

    /// Önizleme de zamanlanan bildirimdeki etkin dosyayı kullanır.
    public func currentURL(in bundle: Bundle = .main) -> URL? {
        let name = currentName
        if name == Self.defaultName {
            return bundle.url(forResource: name, withExtension: nil)
        }
        return directory.appendingPathComponent(name)
    }

    /// Planlayıcılar için: yalnız `.adhan` özel ses taşır.
    public func soundFileName(for sound: NotificationSound) -> String? {
        sound == .adhan ? currentName : nil
    }

    private enum Install {
        case installed(String)
        /// Hata ya da doğrulama başarısızlığı: gömülü varsayılana düşülür.
        case failed
        /// İptal ya da indirme izni yok: hiçbir şey değişmez.
        case unchanged
    }

    /// Paneldeki sesi uygular. Etkin ad değiştiyse `true` (çağıran bildirim planını yeniden kurar).
    ///
    /// Eski dosya hemen silinmez (planlı bildirimler hâlâ onu kullanır); temizlik bir sonraki kurulumda
    /// yapılır ve `Library/Sounds`'ta en fazla iki `adhan-*.caf` (etkin + bir önceki) kalır.
    /// `allowDownload == false` iken yalnız önbellekteki dosya kullanılır; `audio == nil` yine uygulanır.
    @discardableResult
    public func update(
        audio: AdhanAudio?,
        baseURL: URL?,
        allowDownload: Bool = true,
        fetch: Fetch,
        convert: Convert
    ) async -> Bool {
        let before = currentName
        guard let audio else {
            defaults.removeObject(forKey: Self.defaultsKey)
            return currentName != before
        }
        guard let baseURL else {
            defaults.removeObject(forKey: Self.defaultsKey)
            return currentName != before
        }
        switch await install(audio, baseURL: baseURL, allowDownload: allowDownload, fetch: fetch, convert: convert) {
        case .unchanged:
            return false
        case .failed:
            defaults.removeObject(forKey: Self.defaultsKey)
        case .installed(let name):
            defaults.set(name, forKey: Self.defaultsKey)
            prune(keeping: [name, before])
        }
        return currentName != before
    }

    /// Sözleşmedeki yol: `v1/audio/<sha256>.m4a`; sha256 64 küçük hex olmalı.
    static func expectedPath(forSHA256 sha: String) -> String? {
        guard sha.utf8.count == 64, sha.utf8.allSatisfy({ ($0 >= 0x30 && $0 <= 0x39) || ($0 >= 0x61 && $0 <= 0x66) })
        else { return nil }
        return "v1/audio/\(sha).m4a"
    }

    private func install(
        _ audio: AdhanAudio,
        baseURL: URL,
        allowDownload: Bool,
        fetch: Fetch,
        convert: Convert
    ) async -> Install {
        guard let expected = Self.expectedPath(forSHA256: audio.sha256), audio.path == expected else {
            Self.logger.error("Ezan sesi yolu veya SHA-256 değeri geçersiz")
            return .failed
        }
        let name = Self.fileName(forSHA256: audio.sha256)
        let target = directory.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: target.path), shaMap[name] == audio.sha256 { return .installed(name) }
        guard allowDownload else { return .unchanged }
        let url = baseURL.appending(path: expected)
        let data: Data
        do {
            data = try await fetch(url)
        } catch {
            if Self.isCancellation(error) || Task.isCancelled { return .unchanged }
            Self.logger.error("Ezan sesi indirilemedi: \(error.localizedDescription, privacy: .private)")
            return .failed
        }
        guard !Task.isCancelled else { return .unchanged }
        guard Self.sha256Hex(data) == audio.sha256 else {
            Self.logger.error("İndirilen ezan sesinin SHA-256 değeri uyuşmuyor")
            return .failed
        }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let temp = directory.appendingPathComponent(".\(UUID().uuidString).tmp.caf")
            defer { try? FileManager.default.removeItem(at: temp) }
            try convert(data, temp)
            try? FileManager.default.removeItem(at: target)
            try FileManager.default.moveItem(at: temp, to: target)
            var map = shaMap
            map[name] = audio.sha256
            defaults.set(map, forKey: Self.shaKey)
            return .installed(name)
        } catch {
            Self.logger.error("Ezan sesi dönüştürülemedi veya kaydedilemedi: \(error.localizedDescription, privacy: .private)")
            return .failed
        }
    }

    private static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || (error as? URLError)?.code == .cancelled
    }

    private var shaMap: [String: String] {
        defaults.dictionary(forKey: Self.shaKey) as? [String: String] ?? [:]
    }

    /// `keeping` dışındaki `adhan-*.caf` dosyalarını siler; ama en son değiştirilen bir önceki dosya da kalır (en çok iki).
    private func prune(keeping keep: [String]) {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        let sounds = names.filter { $0.hasPrefix(Self.filePrefix) && $0.hasSuffix(".caf") }
        let current = keep[0]
        let previous = sounds.filter { $0 != current && keep.contains($0) }.first
            ?? sounds.filter { $0 != current }.max { modified($0) < modified($1) }
        var kept = [current]
        if let previous { kept.append(previous) }
        for name in sounds where !kept.contains(name) {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
        }
        defaults.set(shaMap.filter { kept.contains($0.key) }, forKey: Self.shaKey)
    }

    private func modified(_ name: String) -> Date {
        let url = directory.appendingPathComponent(name)
        return (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }

    static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
