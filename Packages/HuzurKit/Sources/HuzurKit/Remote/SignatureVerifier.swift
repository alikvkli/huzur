import CryptoKit
import Foundation

/// Manifest imza ve şema doğrulama hataları. (RC-FR-005…007, RC-FR-073)
public enum SignatureVerificationError: Error, Sendable, Equatable {
    case tooManyKeys(Int)
    case invalidManifest
    case missingSignature
    case invalidSignatureEncoding
    case unknownKeyId(String)
    case invalidSignature
    case unsupportedSchema(Int)
}

/// Ed25519 manifest imza doğrulayıcı. En fazla 2 güvenilir açık anahtar taşır. (RC-FR-005…007, RC-FR-073)
public struct SignatureVerifier: Sendable {
    public static let maxTrustedKeys = 2
    public static let ed25519SignatureByteCount = 64

    public let keys: [String: Curve25519.Signing.PublicKey]

    /// En fazla 2 güvenilir açık anahtarla doğrulayıcı oluşturur (`plan.md`: init'te `precondition`).
    public init(keys: [String: Curve25519.Signing.PublicKey]) {
        precondition(
            keys.count <= Self.maxTrustedKeys,
            "SignatureVerifier en fazla \(Self.maxTrustedKeys) gömülü açık anahtar kabul eder."
        )
        self.keys = keys
    }

    /// Anahtar sayısı sınırını fırlatmalı olarak denetleyen kurucu.
    public init(validatingKeys keys: [String: Curve25519.Signing.PublicKey]) throws {
        guard keys.count <= Self.maxTrustedKeys else {
            throw SignatureVerificationError.tooManyKeys(keys.count)
        }
        self.keys = keys
    }

    /// Ham 32 baytlık Ed25519 açık anahtarlardan doğrulayıcı oluşturur.
    public init(rawPublicKeys: [String: Data]) throws {
        guard rawPublicKeys.count <= Self.maxTrustedKeys else {
            throw SignatureVerificationError.tooManyKeys(rawPublicKeys.count)
        }
        var parsed: [String: Curve25519.Signing.PublicKey] = [:]
        parsed.reserveCapacity(rawPublicKeys.count)
        for (keyId, raw) in rawPublicKeys {
            parsed[keyId] = try Curve25519.Signing.PublicKey(rawRepresentation: raw)
        }
        self.keys = parsed
    }

    /// Ham manifest JSON baytlarının Ed25519 imzasını ve şemasını doğrulayıp `Manifest` modelini döner.
    ///
    /// İmzalanan veri: manifest JSON'undan `signature` alanı çıkarıldıktan sonra RFC 8785 (JCS)
    /// kanonik biçimindeki UTF-8 bayt dizisidir (`keyId` imzalanan veriye dahildir).
    public func verify(manifestData: Data) throws -> Manifest {
        let root: CanonicalJSON.Node
        do {
            root = try CanonicalJSON.parseRoot(from: manifestData)
        } catch {
            throw SignatureVerificationError.invalidManifest
        }

        guard case .object(let entries) = root else {
            throw SignatureVerificationError.invalidManifest
        }

        let signatureNode = entries.first(where: { $0.key.utf8.elementsEqual("signature".utf8) })?.value
        let signatureBase64: String
        switch signatureNode {
        case nil, .null:
            throw SignatureVerificationError.missingSignature
        case .string(let value):
            signatureBase64 = value
        default:
            throw SignatureVerificationError.invalidSignatureEncoding
        }

        guard case .string(let keyId) = entries.first(where: { $0.key.utf8.elementsEqual("keyId".utf8) })?.value,
              !keyId.isEmpty
        else {
            throw SignatureVerificationError.invalidManifest
        }

        let canonicalPayload = CanonicalJSON.serializeRoot(root, excludingTopLevelKeys: ["signature"])
        try verify(signatureBase64: signatureBase64, keyId: keyId, payload: canonicalPayload)

        let manifest: Manifest
        do {
            manifest = try JSONDecoder().decode(Manifest.self, from: manifestData)
        } catch {
            throw SignatureVerificationError.invalidManifest
        }

        guard (1...Manifest.supportedSchemaVersion).contains(manifest.schema) else {
            throw SignatureVerificationError.unsupportedSchema(manifest.schema)
        }

        return manifest
    }

    /// Standart dolgulu base64 imzasını (`RFC 4648 §4`, 64 bayt) verilen `keyId` ve `payload` üzerinde doğrular.
    public func verify(signatureBase64: String, keyId: String, payload: Data) throws {
        guard let publicKey = keys[keyId] else {
            throw SignatureVerificationError.unknownKeyId(keyId)
        }
        let signatureBytes = try Self.decodeStandardPaddedBase64Signature(signatureBase64)
        guard publicKey.isValidSignature(signatureBytes, for: payload) else {
            throw SignatureVerificationError.invalidSignature
        }
    }

    /// Sözleşme §7.1 / RC-FR-073: Standart base64 (RFC 4648 §4), zorunlu `=` dolgulu, kanonik dolgu bitli ve tam 64 bayt.
    public static func decodeStandardPaddedBase64Signature(_ base64: String) throws -> Data {
        let utf8 = base64.utf8
        // 64 baytlık Ed25519 imzasının dolgulu standart base64 gösterimi tam 88 karakterdir (ceil(64 / 3) * 4).
        guard utf8.count > 0, utf8.count.isMultiple(of: 4) else {
            throw SignatureVerificationError.invalidSignatureEncoding
        }
        for byte in utf8 {
            let isUpper = (0x41...0x5A).contains(byte)
            let isLower = (0x61...0x7A).contains(byte)
            let isDigit = (0x30...0x39).contains(byte)
            let isStdSymbol = (byte == 0x2B || byte == 0x2F || byte == 0x3D) // '+', '/', '='
            if !isUpper && !isLower && !isDigit && !isStdSymbol {
                throw SignatureVerificationError.invalidSignatureEncoding
            }
        }
        guard let decoded = Data(base64Encoded: base64),
              decoded.count == ed25519SignatureByteCount,
              decoded.base64EncodedString() == base64
        else {
            throw SignatureVerificationError.invalidSignatureEncoding
        }
        return decoded
    }
}
