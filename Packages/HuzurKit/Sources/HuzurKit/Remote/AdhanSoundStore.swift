import CryptoKit
import Foundation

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
    static let filePrefix = "adhan-"
    private static let defaultsKey = "huzur.adhan.currentName.v1"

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

    /// Planlayıcılar için: yalnız `.adhan` özel ses taşır.
    public func soundFileName(for sound: NotificationSound) -> String? {
        sound == .adhan ? currentName : nil
    }

    /// Paneldeki sesi uygular. Etkin ad değiştiyse `true` (çağıran bildirim planını yeniden kurar).
    @discardableResult
    public func update(
        audio: AdhanAudio?,
        baseURL: URL?,
        fetch: Fetch,
        convert: Convert
    ) async -> Bool {
        let before = currentName
        var keep: String?
        if let audio, let baseURL, let name = await install(audio, baseURL: baseURL, fetch: fetch, convert: convert) {
            keep = name
        }
        if let keep {
            defaults.set(keep, forKey: Self.defaultsKey)
        } else {
            defaults.removeObject(forKey: Self.defaultsKey)
        }
        removeStale(keeping: keep)
        return currentName != before
    }

    private func install(_ audio: AdhanAudio, baseURL: URL, fetch: Fetch, convert: Convert) async -> String? {
        let name = Self.fileName(forSHA256: audio.sha256)
        let target = directory.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: target.path) { return name }
        guard let url = URL(string: audio.path, relativeTo: baseURL.appendingPathComponent("/"))?.absoluteURL,
              url.host == baseURL.host,
              let data = try? await fetch(url),
              Self.sha256Hex(data) == audio.sha256.lowercased()
        else { return nil }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let temp = directory.appendingPathComponent(".\(UUID().uuidString).tmp.caf")
            defer { try? FileManager.default.removeItem(at: temp) }
            try convert(data, temp)
            try FileManager.default.moveItem(at: temp, to: target)
            return name
        } catch {
            return nil
        }
    }

    private func removeStale(keeping keep: String?) {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        for name in names where name.hasPrefix(Self.filePrefix) && name != keep {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
        }
    }

    static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
