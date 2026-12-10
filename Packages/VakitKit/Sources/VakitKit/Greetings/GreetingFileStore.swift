import Foundation

/// Tebrik dosyalarının sha256 adresli, boyut sınırlı (LRU) disk önbelleği (TB-FR-040, 042).
///
/// - Önbelleğe yalnızca sha256'sı doğrulanmış tam dosya girer; her okumada yeniden doğrulanır, bozuk dosya silinir.
/// - Görseller (`images/`) ve videolar (`videos/`) ayrı sınırlanır; video sınırı daha sıkıdır.
/// - Videonun önden indirilen başı `.part` olarak tutulur: oynatılamaz ve paylaşılamaz, tam indirme
///   kaldığı yerden sürer ve bütünü doğrulanır.
public actor GreetingFileStore {
    public struct Limits: Sendable, Equatable {
        public var imageCacheBytes: Int
        public var videoCacheBytes: Int
        public var imageFileBytes: Int
        public var videoFileBytes: Int
        /// Önden getirilen video başının boyutu.
        public var videoHeadBytes: Int

        public init(
            imageCacheBytes: Int = 200 << 20,
            videoCacheBytes: Int = 100 << 20,
            imageFileBytes: Int = 10 << 20,
            videoFileBytes: Int = 50 << 20,
            videoHeadBytes: Int = 1 << 20
        ) {
            self.imageCacheBytes = imageCacheBytes
            self.videoCacheBytes = videoCacheBytes
            self.imageFileBytes = imageFileBytes
            self.videoFileBytes = videoFileBytes
            self.videoHeadBytes = videoHeadBytes
        }

        public static let standard = Limits()
    }

    public enum StoreError: Error, Sendable, Equatable {
        case invalidName
        case tooLarge
        case hashMismatch
    }

    private let directory: URL
    private let downloader: RemoteFileDownloader
    private let limits: Limits
    private let now: @Sendable () -> Date
    private var downloads: [String: Task<URL, Error>] = [:]
    private var heads: [String: Task<Void, Never>] = [:]

    public init(
        directory: URL,
        downloader: RemoteFileDownloader,
        limits: Limits = .standard,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.directory = directory
        self.downloader = downloader
        self.limits = limits
        self.now = now
    }

    /// `Caches/Greetings` altındaki önbellek.
    public static func caches(downloader: RemoteFileDownloader) -> GreetingFileStore {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return GreetingFileStore(
            directory: caches.appendingPathComponent("Greetings", isDirectory: true),
            downloader: downloader
        )
    }

    /// Videoyu tamamı inmeden akıtarak oynatmak için adres (sözleşme §9.2). Paylaşma ve kaydetme `file(_:)` ile yapılır.
    public nonisolated func remoteURL(for file: GreetingFile) -> URL {
        downloader.url(for: file.path)
    }

    /// Ağsız: önbellekteki doğrulanmış dosya; yoksa ya da bozuksa `nil`.
    public func cachedFile(_ file: GreetingFile) -> URL? {
        guard SHA256Hex.isValidLowercaseHex(file.sha256) else { return nil }
        let url = fileURL(file)
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
        guard Self.matches(data, file) else {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
        touch(url)
        return url
    }

    /// Önbellekten ya da indirerek doğrulanmış tam dosya. Aynı dosya için tek indirme yapılır.
    public func file(_ file: GreetingFile) async throws -> URL {
        guard SHA256Hex.isValidLowercaseHex(file.sha256) else { throw StoreError.invalidName }
        if let url = cachedFile(file) { return url }
        let name = fileURL(file).lastPathComponent
        if let running = downloads[name] { return try await running.value }
        let task = Task { try await self.fetch(file) }
        downloads[name] = task
        defer { downloads[name] = nil }
        return try await task.value
    }

    /// Sıradaki `count` öğenin görsellerini (videoda posteri) ve bunların içindeki ilk videonun yalnızca
    /// başını önden indirir. Hatalar yutulur; dosya gerektiğinde yeniden istenir.
    ///
    /// - Parameter videoHead: Düşük Veri Modu'nda `false` verilir (TB-FR-073).
    public func prefetch(_ upcoming: some Sequence<Greeting> & Sendable, count: Int = 3, videoHead: Bool = true) async {
        let window = Array(upcoming.prefix(max(0, count)))
        let images = window.flatMap { $0.isVideo ? [$0.previewFile] : [$0.previewFile, $0.primaryFile] }
        let video = videoHead ? window.first(where: \.isVideo)?.primaryFile : nil
        await withTaskGroup(of: Void.self) { group in
            for image in images {
                group.addTask { _ = try? await self.file(image) }
            }
            if let video {
                group.addTask { await self.prefetchHead(video) }
            }
        }
    }

    /// Videonun yalnızca ilk `videoHeadBytes` baytını `Range` isteğiyle indirir. Düşük Veri Modu'nda istek yapılmaz.
    public func prefetchHead(_ file: GreetingFile) async {
        guard file.format == .mp4, SHA256Hex.isValidLowercaseHex(file.sha256),
              file.bytes > 0, file.bytes <= limits.videoFileBytes
        else { return }
        let name = fileURL(file).lastPathComponent
        guard downloads[name] == nil, heads[name] == nil,
              !FileManager.default.fileExists(atPath: fileURL(file).path),
              !FileManager.default.fileExists(atPath: partURL(file).path)
        else { return }
        let task = Task { await self.fetchHead(file) }
        heads[name] = task
        await task.value
        heads[name] = nil
    }

    public func removeAll() {
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: - İndirme

    private func fetchHead(_ file: GreetingFile) async {
        let length = max(1, min(limits.videoHeadBytes, file.bytes))
        guard let download = try? await downloader.download(
            file.path, range: "0-\(length - 1)", allowsConstrainedAccess: false
        ) else { return }
        defer { try? FileManager.default.removeItem(at: download.file) }
        guard let data = try? Data(contentsOf: download.file, options: .mappedIfSafe) else { return }
        // Küçük videoda "baş" dosyanın tamamıdır.
        if Self.matches(data, file) {
            _ = try? install(data, as: file)
        } else if data.count < file.bytes || !download.isPartial {
            _ = try? write(data.prefix(length), to: partURL(file), limit: limits.videoCacheBytes)
        }
    }

    private func fetch(_ file: GreetingFile) async throws -> URL {
        let maximum = file.format == .mp4 ? limits.videoFileBytes : limits.imageFileBytes
        guard file.bytes <= maximum else { throw StoreError.tooLarge }
        await heads[fileURL(file).lastPathComponent]?.value

        let part = partURL(file)
        if let head = try? Data(contentsOf: part), !head.isEmpty, head.count < file.bytes {
            do {
                let rest = try await downloader.download(file.path, range: "\(head.count)-")
                defer { try? FileManager.default.removeItem(at: rest.file) }
                let tail = try Data(contentsOf: rest.file, options: .mappedIfSafe)
                let data = rest.isPartial ? head + tail : tail
                if data.count <= maximum, Self.matches(data, file) {
                    try? FileManager.default.removeItem(at: part)
                    return try install(data, as: file)
                }
            } catch RemoteConfigError.httpStatus {
                // Aralık isteği reddedildi; baştan indirilir.
            }
        }
        try? FileManager.default.removeItem(at: part)

        let download = try await downloader.download(file.path)
        defer { try? FileManager.default.removeItem(at: download.file) }
        let data = try Data(contentsOf: download.file, options: .mappedIfSafe)
        guard data.count <= maximum else { throw StoreError.tooLarge }
        guard Self.matches(data, file) else { throw StoreError.hashMismatch }
        return try install(data, as: file)
    }

    // MARK: - Disk

    private func folder(_ format: GreetingFile.Format) -> URL {
        directory.appendingPathComponent(format == .mp4 ? "videos" : "images", isDirectory: true)
    }

    private func fileURL(_ file: GreetingFile) -> URL {
        folder(file.format).appendingPathComponent("\(file.sha256).\(file.format.rawValue)")
    }

    private func partURL(_ file: GreetingFile) -> URL {
        folder(file.format).appendingPathComponent("\(file.sha256).part")
    }

    private func install(_ data: Data, as file: GreetingFile) throws -> URL {
        let limit = file.format == .mp4 ? limits.videoCacheBytes : limits.imageCacheBytes
        return try write(data, to: fileURL(file), limit: limit)
    }

    private func write(_ data: Data, to url: URL, limit: Int) throws -> URL {
        guard data.count <= limit else { throw StoreError.tooLarge }
        let parent = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
        touch(url)
        evict(parent, limit: limit, keeping: url.lastPathComponent)
        return url
    }

    private func touch(_ url: URL) {
        try? FileManager.default.setAttributes([.modificationDate: now()], ofItemAtPath: url.path)
    }

    /// En uzun süredir kullanılmayandan başlayarak klasörü `limit` altına indirir.
    private func evict(_ folder: URL, limit: Int, keeping kept: String) {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys))) ?? []
        var entries = files.map { url -> (url: URL, size: Int, used: Date) in
            let values = try? url.resourceValues(forKeys: keys)
            return (url, values?.fileSize ?? 0, values?.contentModificationDate ?? .distantPast)
        }
        var total = entries.reduce(0) { $0 + $1.size }
        entries.sort { $0.used < $1.used }
        for entry in entries where total > limit && entry.url.lastPathComponent != kept {
            try? FileManager.default.removeItem(at: entry.url)
            total -= entry.size
        }
    }

    private static func matches(_ data: Data, _ file: GreetingFile) -> Bool {
        SHA256Hex.matches(data, expectedHex: file.sha256)
    }
}
