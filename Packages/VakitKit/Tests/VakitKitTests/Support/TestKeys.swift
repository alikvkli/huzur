import CryptoKit
import Foundation
import VakitKit

/// Yalnızca test hedefindeki anahtar çiftleri ve imzalı fikstür üreticileri (RC-T04, RC-NFR-006).
///
/// - Birincil anahtar: `docs/platform/test-vectors/manifest-v1.json` içindeki RFC 8032 §7.1 TEST 1
///   anahtarı (herkese açıktır, üretimde asla kullanılmaz).
/// - İkincil anahtar: test sürecinde CryptoKit ile üretilir; depoya özel anahtar girmez.
enum TestKeys {
    static let vectorKeyId = "test-rfc8032-1"
    static let secondKeyId = "test-second"

    static let vectorPrivateKey: Curve25519.Signing.PrivateKey = {
        let vector = try! sharedVector()
        let pkcs8 = Data(base64Encoded: vector["privateKeyPkcs8Base64"] as! String)!
        // Ed25519 PKCS#8 (RFC 8410): 16 baytlık ASN.1 öneki + 32 baytlık tohum.
        precondition(pkcs8.count == 48, "Beklenmeyen PKCS#8 uzunluğu")
        return try! Curve25519.Signing.PrivateKey(rawRepresentation: pkcs8.suffix(32))
    }()

    static let vectorPublicKeyRaw: Data = {
        let vector = try! sharedVector()
        return Data(base64Encoded: vector["publicKeyRawBase64"] as! String)!
    }()

    static let secondPrivateKey = Curve25519.Signing.PrivateKey()

    /// Test vektörü anahtarı ve ikinci test anahtarıyla doğrulayıcı.
    static var verifier: SignatureVerifier {
        SignatureVerifier(keys: [
            vectorKeyId: vectorPrivateKey.publicKey,
            secondKeyId: secondPrivateKey.publicKey,
        ])
    }

    static func privateKey(for keyId: String) -> Curve25519.Signing.PrivateKey {
        keyId == secondKeyId ? secondPrivateKey : vectorPrivateKey
    }

    // MARK: - Ortak vektör

    static var sharedVectorURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // Support
            .deletingLastPathComponent() // VakitKitTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // VakitKit
            .deletingLastPathComponent() // Packages
            .deletingLastPathComponent() // repo kökü
            .appendingPathComponent("docs/platform/test-vectors/manifest-v1.json")
    }

    static func sharedVector() throws -> [String: Any] {
        let data = try Data(contentsOf: sharedVectorURL)
        return try JSONSerialization.jsonObject(with: data) as! [String: Any]
    }

    // MARK: - İmzalı manifest

    /// `signature` hariç kanonik baytları imzalayıp imzalı manifest JSON'u üretir.
    static func signedManifest(
        bundles: [BundleKind: BundleEntry],
        keyId: String = vectorKeyId,
        publishedAt: String = "2026-12-08T10:00:00Z",
        schema: Int = 1
    ) -> Data {
        var bundlesObject: [String: Any] = [:]
        for (kind, entry) in bundles {
            bundlesObject[kind.rawValue] = [
                "version": entry.version,
                "sha256": entry.sha256,
                "minAppVersion": entry.minAppVersion,
            ]
        }
        let unsigned: [String: Any] = [
            "schema": schema,
            "publishedAt": publishedAt,
            "bundles": bundlesObject,
            "keyId": keyId,
        ]
        return sign(unsigned, keyId: keyId)
    }

    static func sign(_ unsigned: [String: Any], keyId: String) -> Data {
        let unsignedData = try! JSONSerialization.data(withJSONObject: unsigned)
        let canonical = try! CanonicalJSON.canonicalBytes(of: unsignedData)
        let signature = try! privateKey(for: keyId).signature(for: canonical)
        var signed = unsigned
        signed["signature"] = signature.base64EncodedString()
        return try! JSONSerialization.data(withJSONObject: signed, options: [.sortedKeys])
    }
}

/// Testte kullanılan paket gövdeleri ve manifest girdileri.
enum TestBundles {
    static func data(_ json: String) -> Data { Data(json.utf8) }

    static func config(qibla: Bool = true) -> Data {
        data(#"{"flags":{"ramadanMode":true,"liveActivity":true,"qibla":\#(qibla),"metrics":false},"minSupportedAppVersion":"1.0.0","updateMessage":null}"#)
    }

    static func content(id: String = "a1", text: String = "Metin") -> Data {
        data(#"{"items":[{"id":"\#(id)","kind":"ayet","text":"\#(text)","reference":"Bakara 2:255","source":"Kur'an","reviewed":true,"reviewedAt":"2026-12-01T09:00:00Z"}]}"#)
    }

    static func cities(latitude: Double = 41.0082) -> Data {
        data(#"{"overrides":[{"plateCode":34,"latitude":\#(latitude),"longitude":28.9784,"elevation":39}]}"#)
    }

    static func entry(for data: Data, version: Int, minAppVersion: String = "1.0.0") -> BundleEntry {
        BundleEntry(version: version, sha256: SHA256Hex.hash(data), minAppVersion: minAppVersion)
    }

    static func path(_ kind: BundleKind, _ version: Int) -> String {
        "/v1/bundles/\(kind.rawValue)/\(version).json"
    }

    static let manifestPath = "/v1/manifest.json"
}
