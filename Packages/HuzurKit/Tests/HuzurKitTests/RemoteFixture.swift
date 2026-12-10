import Foundation
import HuzurKit
import Testing

enum RemoteFixture {
    static func data(_ kind: BundleKind) throws -> Data {
        let url = try #require(Bundle.module.url(
            forResource: kind.rawValue, withExtension: "json", subdirectory: "RemoteBundles"
        ))
        return try Data(contentsOf: url)
    }

    static func content() throws -> ContentRepository {
        ContentRepository(bundle: try ContentBundle.decode(data(.content)))
    }

    static func effective(replacing overrides: [BundleKind: Data] = [:]) throws -> EffectiveRemoteConfig {
        let values = try Dictionary(uniqueKeysWithValues: BundleKind.allCases.map { kind in
            (kind, RemoteValues.Value(data: try overrides[kind] ?? data(kind), source: .fixture))
        })
        return EffectiveRemoteConfig(values: RemoteValues(values: values))
    }
}
