import Foundation

/// Her `kind` için uygulama paketine gömülü varsayılan paket gövdesi (Anayasa II, RC-FR-023).
///
public struct EmbeddedDefaults: Sendable, Equatable {
    private let bundles: [BundleKind: Data]

    /// Eksik `kind`'lar için en dar geçerli gövde (`{}`) kullanılır; böylece her `kind`'ın bir değeri olur.
    public init(bundles: [BundleKind: Data]) {
        self.bundles = bundles
    }

    public func data(for kind: BundleKind) -> Data {
        bundles[kind] ?? Data("{}".utf8)
    }

    /// HuzurKit kaynaklarındaki gömülü varsayılanlar.
    public static let standard = EmbeddedDefaults(bundles: embeddedSeed)
}

/// Tüm `kind`'lar için etkin değerler (RC-FR-023). Öncelik: geçerli önbellek → gömülü varsayılan.
///
/// Paket gövdeleri ham `Data` olarak taşınır; tipli modeller (`ConfigBundle` vb.) Faz C'de bu gövdeleri çözer.
public struct RemoteValues: Sendable, Equatable {
    public enum Source: Sendable, Equatable {
        /// Önbellekteki, doğrulanmış uzak paket.
        case cache(version: Int)
        /// Uygulama paketine gömülü varsayılan.
        case embedded
    }

    public struct Value: Sendable, Equatable {
        public let data: Data
        public let source: Source

        public init(data: Data, source: Source) {
            self.data = data
            self.source = source
        }
    }

    private let values: [BundleKind: Value]

    public init(values: [BundleKind: Value], embedded: EmbeddedDefaults = .standard) {
        var all = values
        for kind in BundleKind.allCases where all[kind] == nil {
            all[kind] = Value(data: embedded.data(for: kind), source: .embedded)
        }
        self.values = all
    }

    public subscript(kind: BundleKind) -> Value {
        values[kind]!
    }

    public func data(for kind: BundleKind) -> Data {
        self[kind].data
    }

    /// Önbellekten (yoksa gömülü varsayılandan) etkin değerleri senkron ve ağsız yükler (RC-NFR-001).
    /// Widget eklentisi yalnızca bunu kullanır (RC-NFR-003).
    public static func load(cache: RemoteCache?, embedded: EmbeddedDefaults = .standard) -> RemoteValues {
        var values: [BundleKind: Value] = [:]
        if let cache {
            let index = cache.loadIndex()
            for (kind, entry) in index.bundles {
                if let data = cache.bundleData(for: kind, index: index) {
                    values[kind] = Value(data: data, source: .cache(version: entry.version))
                }
            }
        }
        return RemoteValues(values: values, embedded: embedded)
    }
}
