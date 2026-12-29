import Foundation

/// Kur'an metnini bir kez indirir, doğrular ve cihazda tutar (CO-FR-004, sözleşme §13.2).
public actor QuranStore {
    static let maximumBytes = 4 << 20

    public enum StoreError: Error, Sendable, Equatable { case mismatch }

    private let directory: URL
    private let download: @Sendable (String) async throws -> Data
    private var running: (sha256: String, task: Task<QuranText, Error>)?
    private var loaded: (sha256: String, text: QuranText)?

    init(directory: URL, download: @escaping @Sendable (String) async throws -> Data) {
        self.directory = directory
        self.download = download
    }

    /// `Caches/Quran`: sistem temizlerse yeniden iner.
    public init(downloader: RemoteFileDownloader) {
        self.init(
            directory: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Quran", isDirectory: true)
        ) { path in
            let file = try await downloader.download(path).file
            defer { try? FileManager.default.removeItem(at: file) }
            return try Data(contentsOf: file)
        }
    }

    public func text(_ edition: QuranBundle.Edition) async throws -> QuranText {
        if let loaded, loaded.sha256 == edition.sha256 { return loaded.text }
        if let running, running.sha256 == edition.sha256 { return try await running.task.value }
        let task = Task { try await load(edition) }
        running = (edition.sha256, task)
        defer { if running?.sha256 == edition.sha256 { running = nil } }
        let text = try await task.value
        loaded = (edition.sha256, text)
        return text
    }

    private func load(_ edition: QuranBundle.Edition) async throws -> QuranText {
        let file = directory.appendingPathComponent("\(edition.sha256).json")
        if let data = try? Data(contentsOf: file), let text = try? Self.verified(data, edition) { return text }
        let data = try await download(edition.path)
        let text = try Self.verified(data, edition)
        // Diske yazılamazsa metin yine gösterilir; sonraki açılışta yeniden iner.
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if (try? data.write(to: file, options: .atomic)) != nil {
            let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
            for old in files where old.lastPathComponent != file.lastPathComponent {
                try? FileManager.default.removeItem(at: old)
            }
        }
        return text
    }

    private static func verified(_ data: Data, _ edition: QuranBundle.Edition) throws -> QuranText {
        guard data.count == edition.bytes, SHA256Hex.hash(data) == edition.sha256 else { throw StoreError.mismatch }
        return try JSONDecoder().decode(QuranText.self, from: data)
    }
}

/// Okuma tercihleri, cüz başına son okunan ayet ve ayraçlar. Yalnızca cihazdadır.
public struct QuranReaderState: Codable, Equatable, Sendable {
    public static let textSteps = -1...3

    /// Okunan satır (CO-FR-011). Yazı boyutu değişse de bulunması için satır, ayetin içindeki yerle saklanır.
    public struct Line: Codable, Equatable, Sendable {
        /// Satırın ilk harfinin, ayetin çizilen metnindeki sırası.
        public let offset: Int
        /// Satırın ekrandaki yüksekliği.
        public let height: Double

        public init(offset: Int, height: Double) {
            self.offset = offset
            self.height = height
        }
    }

    /// Kapalıyken Arapça mushaftaki gibi kesintisiz akar (CO-FR-002).
    public var showsMeaning = false
    public var textStep = 0 {
        didSet { textStep = min(Self.textSteps.upperBound, max(Self.textSteps.lowerBound, textStep)) }
    }
    public var positions: [Int: VerseID] = [:]
    public var lines: [Int: Line] = [:]
    /// En son konan başta (CO-FR-010).
    public private(set) var bookmarks: [VerseID] = []

    public init() {}

    public mutating func toggleBookmark(_ verse: VerseID) {
        if let index = bookmarks.firstIndex(of: verse) { bookmarks.remove(at: index) } else { bookmarks.insert(verse, at: 0) }
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        showsMeaning = (try? c.decode(Bool.self, forKey: .showsMeaning)) ?? false
        let step = (try? c.decode(Int.self, forKey: .textStep)) ?? 0
        textStep = Self.textSteps.contains(step) ? step : 0
        positions = (try? c.decode([Int: VerseID].self, forKey: .positions)) ?? [:]
        lines = (try? c.decode([Int: Line].self, forKey: .lines)) ?? [:]
        bookmarks = ((try? c.decode([VerseID].self, forKey: .bookmarks)) ?? []).filter {
            (1...QuranText.suraCount).contains($0.sura) && $0.ayah >= 1 && $0.ayah <= QuranIndex.verseCount($0.sura)
        }
    }
}

public struct QuranReaderStore {
    public static let key = "quran.reader.v1"
    private let defaults: UserDefaults?

    public init(defaults: UserDefaults? = UserDefaults(suiteName: SettingsStore.appGroup)) {
        self.defaults = defaults
    }

    public func load() -> QuranReaderState {
        defaults?.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(QuranReaderState.self, from: $0) }
            ?? QuranReaderState()
    }

    public func save(_ state: QuranReaderState) {
        if let data = try? JSONEncoder().encode(state) { defaults?.set(data, forKey: Self.key) }
    }

    /// "Hatim verisini sil": okuma yerleri ve ayraçlar gider, tercihler kalır.
    public func deletePlaces() {
        let old = load()
        var state = QuranReaderState()
        state.showsMeaning = old.showsMeaning
        state.textStep = old.textStep
        save(state)
    }
}
