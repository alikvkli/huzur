import Foundation

/// İmzalı manifestlerle doğrulanmış önbellek değerleri (RC-FR-020…023).
public struct RemoteValues: Sendable, Equatable {
    public enum Source: Sendable, Equatable {
        case cache(version: Int)
        case fixture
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

    public init(values: [BundleKind: Value]) {
        self.values = values
    }

    public subscript(_ kind: BundleKind) -> Value? {
        values[kind]
    }

    public func data(for kind: BundleKind) -> Data? {
        self[kind]?.data
    }

    public static func load(
        cache: RemoteCache?,
        appVersion: AppVersion = .current,
        verifier: SignatureVerifier = TrustedKeys.production
    ) -> RemoteValues {
        guard let cache, let manifestData = cache.manifestData(),
              let manifest = try? verifier.verify(manifestData: manifestData)
        else { return RemoteValues(values: [:]) }

        let index = cache.loadIndex()
        let proofs = cache.verifiedProofs(index: index, verifier: verifier)
        var values: [BundleKind: Value] = [:]
        for (kind, entry) in index.bundles {
            guard entry.isCompatible(with: appVersion),
                  manifest.bundles[kind] == entry || proofs[kind]?.bundles[kind] == entry,
                  let data = cache.bundleData(for: kind, index: index)
            else { continue }
            values[kind] = Value(data: data, source: .cache(version: entry.version))
        }
        return RemoteValues(values: values)
    }
}
