import Foundation

/// Önbellek yazım hataları.
public enum RemoteCacheError: Error, Sendable, Equatable {
    /// Yazılmak istenen baytların SHA-256'sı girdiyle uyuşmuyor.
    case hashMismatch
    /// Geçici dosyaya yazılan baytlar geri okunduğunda farklı çıktı.
    case verificationFailed
}

/// Doğrulanmış manifest ve paketlerin App Group önbelleği (RC-FR-020…022).
///
/// Dizin düzeni (`RemoteConfig/` altında):
/// - `bundles/{kind}-{version}.json` — paket baytları (değişmez; sürüm adı taşır)
/// - `index.json` — kabul edilmiş paket girdileri (`kind → version/sha256/minAppVersion`), son denetim zamanı
/// - `manifest.json`, `etag` — en son doğrulanmış manifest ve ETag'i
///
/// Yazım sırası: önce paket dosyaları, sonra `index.json`, en son manifest. `index.json`
/// yerine konmadan yeni paket görünmez; yarım kalan tur önceki tutarlı durumu bozmaz (RC-FR-021).
/// Okumada her paketin SHA-256'sı dizindeki değerle yeniden karşılaştırılır; tutmayan dosya silinir
/// ve o `kind` önbellekte yok sayılır (RC-FR-022).
///
/// Widget eklentisi aynı dizini yalnızca okur (RC-NFR-003); yazımlar `RemoteConfigClient` aktöründen yapılır.
public struct RemoteCache: Sendable {
    public static let directoryName = "RemoteConfig"

    /// Kabul edilmiş paketlerin dizini.
    public struct Index: Codable, Sendable, Equatable {
        public var bundles: [BundleKind: BundleEntry]
        /// Son başarılı manifest denetimi (`200` ya da `304`).
        public var lastCheckedAt: Date?
        /// Dizinin yazıldığı uygulama sürümü; değişirse saklı ETag kullanılmaz.
        public var appVersion: String?

        public init(bundles: [BundleKind: BundleEntry] = [:], lastCheckedAt: Date? = nil, appVersion: String? = nil) {
            self.bundles = bundles
            self.lastCheckedAt = lastCheckedAt
            self.appVersion = appVersion
        }

        /// Manifest kanıtı, sonraki bir manifest eski geçerli paketin yerine geçemediğinde kullanılır.
        var proofs: [BundleKind: Data] = [:]

        private enum CodingKeys: String, CodingKey {
            case bundles, lastCheckedAt, appVersion, proofs
        }

        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            let raw = try container.decode([String: BundleEntry].self, forKey: .bundles)
            var bundles: [BundleKind: BundleEntry] = [:]
            for (key, entry) in raw {
                if let kind = BundleKind(rawValue: key) { bundles[kind] = entry }
            }
            self.bundles = bundles
            lastCheckedAt = try container.decodeIfPresent(Date.self, forKey: .lastCheckedAt)
            appVersion = try container.decodeIfPresent(String.self, forKey: .appVersion)
            let rawProofs = try container.decodeIfPresent([String: Data].self, forKey: .proofs) ?? [:]
            proofs = Dictionary(uniqueKeysWithValues: rawProofs.compactMap { key, data in
                BundleKind(rawValue: key).map { ($0, data) }
            })
        }

        public func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            let raw = Dictionary(uniqueKeysWithValues: bundles.map { ($0.key.rawValue, $0.value) })
            try container.encode(raw, forKey: .bundles)
            try container.encodeIfPresent(lastCheckedAt, forKey: .lastCheckedAt)
            try container.encodeIfPresent(appVersion, forKey: .appVersion)
            if !proofs.isEmpty {
                let rawProofs = Dictionary(uniqueKeysWithValues: proofs.map { ($0.key.rawValue, $0.value) })
                try container.encode(rawProofs, forKey: .proofs)
            }
        }
    }

    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    /// App Group kapsayıcısındaki `RemoteConfig/` önbelleği. Kapsayıcıya erişilemezse (ör. imzasız
    /// simülatör derlemesi) sürecin kendi Application Support klasörüne düşer; gömülü varsayılan
    /// olmadığından önbelleksiz kalmak uygulamayı bekleme ekranında kilitlerdi (#124).
    public static func appGroup(identifier: String = SettingsStore.appGroup) -> RemoteCache? {
        let fileManager = FileManager.default
        let base = fileManager.containerURL(forSecurityApplicationGroupIdentifier: identifier)
            ?? fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        guard let base else { return nil }
        return RemoteCache(directory: base.appendingPathComponent(directoryName, isDirectory: true))
    }

    // MARK: - Yollar

    private var bundlesDirectory: URL { directory.appendingPathComponent("bundles", isDirectory: true) }
    private var indexURL: URL { directory.appendingPathComponent("index.json") }
    private var manifestURL: URL { directory.appendingPathComponent("manifest.json") }
    private var etagURL: URL { directory.appendingPathComponent("etag") }

    public func bundleFileURL(for kind: BundleKind, version: Int) -> URL {
        bundlesDirectory.appendingPathComponent("\(kind.rawValue)-\(version).json")
    }

    // MARK: - Okuma

    /// Kabul edilmiş paket dizini; yoksa ya da çözülemezse boş dizin.
    public func loadIndex() -> Index {
        guard let data = try? Data(contentsOf: indexURL),
              let index = try? Self.decoder.decode(Index.self, from: data)
        else {
            return Index()
        }
        return index
    }

    /// `kind` için önbellekteki paket baytları. SHA-256 dizindeki değerle tutmazsa dosya silinir ve `nil` döner.
    public func bundleData(for kind: BundleKind) -> Data? {
        bundleData(for: kind, index: loadIndex(), removeCorruptFile: true)
    }

    func bundleData(for kind: BundleKind, index: Index, removeCorruptFile: Bool = false) -> Data? {
        guard let entry = index.bundles[kind] else { return nil }
        let url = bundleFileURL(for: kind, version: entry.version)
        guard let data = try? Data(contentsOf: url) else { return nil }
        guard SHA256Hex.matches(data, expectedHex: entry.sha256) else {
            if removeCorruptFile { try? FileManager.default.removeItem(at: url) }
            return nil
        }
        return data
    }

    func verifiedProofs(index: Index, verifier: SignatureVerifier) -> [BundleKind: Manifest] {
        var manifests: [Data: Manifest] = [:]
        for data in Set(index.proofs.values) {
            manifests[data] = try? verifier.verify(manifestData: data)
        }
        return index.proofs.compactMapValues { manifests[$0] }
    }

    public func manifestData() -> Data? {
        try? Data(contentsOf: manifestURL)
    }

    public func etag() -> String? {
        guard let data = try? Data(contentsOf: etagURL) else { return nil }
        let value = String(decoding: data, as: UTF8.self)
        return value.isEmpty ? nil : value
    }

    // MARK: - Yazma

    /// Paket baytlarını `entry` ile doğrulayıp atomik olarak yazar. `commit(_:)` çağrılana kadar okunmaz.
    public func storeBundle(_ data: Data, kind: BundleKind, entry: BundleEntry) throws {
        guard SHA256Hex.matches(data, expectedHex: entry.sha256) else {
            throw RemoteCacheError.hashMismatch
        }
        try atomicWrite(data, to: bundleFileURL(for: kind, version: entry.version))
    }

    /// Dizini atomik olarak yerine koyar ve artık başvurulmayan paket dosyalarını siler.
    public func commit(_ index: Index) throws {
        try atomicWrite(try Self.encoder.encode(index), to: indexURL)
        removeStaleBundles(keeping: index)
    }

    /// Doğrulanmış manifest'i ve ETag'ini yazar (turun en son adımı). `etag == nil` saklı ETag'i siler.
    public func storeManifest(_ data: Data, etag: String?) throws {
        try atomicWrite(data, to: manifestURL)
        if let etag, !etag.isEmpty {
            try atomicWrite(Data(etag.utf8), to: etagURL)
        } else {
            try? FileManager.default.removeItem(at: etagURL)
        }
    }

    /// Önbelleği tümüyle siler.
    public func removeAll() {
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: - Yardımcılar

    /// Geçici dosyaya yazar, geri okuyup doğrular, sonra `replaceItemAt` ile yerine koyar (RC-FR-021).
    private func atomicWrite(_ data: Data, to url: URL) throws {
        let fileManager = FileManager.default
        let parent = url.deletingLastPathComponent()
        try fileManager.createDirectory(at: parent, withIntermediateDirectories: true)
        let temporary = parent.appendingPathComponent(".\(url.lastPathComponent).\(UUID().uuidString).tmp")
        do {
            try data.write(to: temporary)
            guard try Data(contentsOf: temporary) == data else {
                throw RemoteCacheError.verificationFailed
            }
            if fileManager.fileExists(atPath: url.path) {
                _ = try fileManager.replaceItemAt(url, withItemAt: temporary)
            } else {
                try fileManager.moveItem(at: temporary, to: url)
            }
        } catch {
            try? fileManager.removeItem(at: temporary)
            throw error
        }
    }

    private func removeStaleBundles(keeping index: Index) {
        let keep = Set(index.bundles.map { bundleFileURL(for: $0.key, version: $0.value.version).lastPathComponent })
        let files = (try? FileManager.default.contentsOfDirectory(atPath: bundlesDirectory.path)) ?? []
        for file in files where !keep.contains(file) {
            try? FileManager.default.removeItem(at: bundlesDirectory.appendingPathComponent(file))
        }
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .secondsSince1970
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }
}
