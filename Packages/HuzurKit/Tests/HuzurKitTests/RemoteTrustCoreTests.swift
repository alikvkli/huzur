import CryptoKit
import Foundation
import HuzurKit
import Testing

@Suite("Remote Güven Çekirdeği: RFC 8785, SHA-256, Ed25519 ve AppVersion (RC-T01…T03)")
struct RemoteTrustCoreTests {
    // MARK: - Ortak Test Vektörü (docs/platform/test-vectors/manifest-v1.json)

    struct SharedVector: Decodable {
        struct ConfigBundleVector: Decodable {
            let canonicalUtf8: String
            let sha256: String
        }

        struct NegativeVector: Decodable {
            let tamperedPayload: String
            let unpaddedSignature: String
            let unknownKeyId: String
        }

        let keyId: String
        let publicKeyRawBase64: String
        let configBundle: ConfigBundleVector
        let manifestCanonicalUtf8: String
        let signatureBase64: String
        let negative: NegativeVector
    }

    static var sharedVectorURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // HuzurKitTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // HuzurKit
            .deletingLastPathComponent() // Packages
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("docs/platform/test-vectors/manifest-v1.json")
    }

    static func loadSharedVector() throws -> (raw: Data, parsed: SharedVector, jsonObject: [String: Any]) {
        let raw = try Data(contentsOf: sharedVectorURL)
        let parsed = try JSONDecoder().decode(SharedVector.self, from: raw)
        let obj = try #require(try JSONSerialization.jsonObject(with: raw) as? [String: Any])
        return (raw, parsed, obj)
    }

    static func vectorPublicKey(_ vector: SharedVector) throws -> Curve25519.Signing.PublicKey {
        let keyData = try #require(Data(base64Encoded: vector.publicKeyRawBase64))
        return try Curve25519.Signing.PublicKey(rawRepresentation: keyData)
    }

    static func subJSONData(_ root: [String: Any], path: [String]) throws -> Data {
        var current: Any = root
        for segment in path {
            let dict = try #require(current as? [String: Any])
            current = try #require(dict[segment])
        }
        return try JSONSerialization.data(withJSONObject: current, options: [.prettyPrinted])
    }

    // MARK: - RC-T01: CanonicalJSON (RFC 8785) ve SHA-256

    @Test("RC-AC-2 / Ortak vektör: configBundle ve manifest kanonik baytları birebir eşleşir")
    func sharedVectorCanonicalBytesMatchByteForByte() throws {
        let (_, vector, root) = try Self.loadSharedVector()

        let configJSON = try Self.subJSONData(root, path: ["configBundle", "json"])
        let canonicalConfig = try CanonicalJSON.canonicalBytes(of: configJSON)
        #expect(canonicalConfig == Data(vector.configBundle.canonicalUtf8.utf8))

        let unsignedManifestJSON = try Self.subJSONData(root, path: ["manifestUnsigned"])
        let canonicalUnsigned = try CanonicalJSON.canonicalBytes(of: unsignedManifestJSON)
        #expect(canonicalUnsigned == Data(vector.manifestCanonicalUtf8.utf8))

        let signedManifestJSON = try Self.subJSONData(root, path: ["manifestSigned"])
        let canonicalSignedExcluded = try CanonicalJSON.canonicalBytes(of: signedManifestJSON, excluding: "signature")
        #expect(canonicalSignedExcluded == Data(vector.manifestCanonicalUtf8.utf8))
    }

    @Test("RC-AC-2: Anahtar sırası farklı ve boşluklu eşdeğer JSON belgeleri aynı bayt dizisini üretir")
    func equivalentJSONProducesIdenticalCanonicalBytes() throws {
        let variantA = """
        {
          "schema" : 1.0,
          "keyId" : "test-rfc8032-1",
          "publishedAt" : "2026-12-08T10:00:00Z",
          "bundles" : {
            "config" : {
              "version" : 1.2e1,
              "minAppVersion" : "1.0.0",
              "sha256" : "0d415c3fc636864da22ce70927f4f995b5b522ff6303b298cef2f815d36b99f7"
            }
          }
        }
        """
        let variantB = """
        {"bundles":{"config":{"sha256":"0d415c3fc636864da22ce70927f4f995b5b522ff6303b298cef2f815d36b99f7",\t\n"minAppVersion":"1\\u002e0.0","version":12}},"publishedAt":"2026-12-08T10:00:00\\u005a","keyId":"test-rfc8032-1","schema":1}
        """

        let bytesA = try CanonicalJSON.canonicalBytes(of: Data(variantA.utf8))
        let bytesB = try CanonicalJSON.canonicalBytes(of: Data(variantB.utf8))
        let (_, vector, _) = try Self.loadSharedVector()

        #expect(bytesA == bytesB)
        #expect(bytesA == Data(vector.manifestCanonicalUtf8.utf8))
    }

    @Test("RC-AC-2 / RFC 8785 §3.2.3: Nesne anahtarları UTF-16 kod birimi sırasına göre dizilir")
    func rfc8785Utf16KeyOrdering() throws {
        // RFC 8785 §3.2.3 örneği: U+1F600 (UTF-16: D83D DE00), U+FB33'ten (UTF-16: FB33) ÖNCE gelmelidir.
        let input = #"""
        {
          "\u20ac": "Euro Sign",
          "\r": "Carriage Return",
          "\ufb33": "Hebrew Letter Dalet With Dagesh",
          "1": "One",
          "\ud83d\ude00": "Emoji: Grinning Face",
          "\u0080": "Control",
          "\u00f6": "Latin Small Letter O With Diaeresis",
          "a": "Letter a",
          "10": "Ten",
          "2": "Two"
        }
        """#

        let canonical = try CanonicalJSON.canonicalString(of: Data(input.utf8))
        let expected =
            "{" +
            "\"\\r\":\"Carriage Return\"," +
            "\"1\":\"One\"," +
            "\"10\":\"Ten\"," +
            "\"2\":\"Two\"," +
            "\"a\":\"Letter a\"," +
            "\"\u{0080}\":\"Control\"," +
            "\"ö\":\"Latin Small Letter O With Diaeresis\"," +
            "\"€\":\"Euro Sign\"," +
            "\"😀\":\"Emoji: Grinning Face\"," +
            "\"דּ\":\"Hebrew Letter Dalet With Dagesh\"" +
            "}"
        #expect(canonical == expected)

        // RFC 8785 §3.2.4: NFC birleştirmesi yapılmaz; NFD ve NFC anahtarlar ayrı kalır ve UTF-16 sırasıyla dizilir.
        // "e\u0301" -> [0x0065, 0x0301], "\u00e9" -> [0x00E9]; 0x0065 < 0x00E9.
        let nonNormalized = #"{"\u00e9":1,"e\u0301":2}"#
        let canonicalNonNormalized = try CanonicalJSON.canonicalBytes(of: Data(nonNormalized.utf8))
        let expectedBytes = Data("{\"e\u{0301}\":2,\"\u{00e9}\":1}".utf8)
        #expect(canonicalNonNormalized == expectedBytes)
    }

    @Test("RC-AC-2 / RFC 8785 §3.2.2.3 & Ek B: ECMAScript sayı serileştirmesi")
    func rfc8785NumberSerialization() throws {
        let cases: [(input: String, expected: String)] = [
            ("0", "0"),
            ("-0", "0"),
            ("-0.0", "0"),
            ("1.00", "1"),
            ("4.50", "4.5"),
            ("2e3", "2000"),
            ("-2e3", "-2000"),
            ("333333333.33333329", "333333333.3333333"),
            ("1E30", "1e+30"),
            ("1e20", "100000000000000000000"),
            ("1e21", "1e+21"),
            ("1e-6", "0.000001"),
            ("1e-7", "1e-7"),
            ("1.1920928955078125e-7", "1.1920928955078125e-7"),
            ("0.002", "0.002"),
            ("5e-324", "5e-324"),
            ("1e23", "1e+23"),
            ("9007199254740991", "9007199254740991"),
            ("-1.7976931348623157e+308", "-1.7976931348623157e+308"),
        ]

        for (input, expected) in cases {
            let actual = try CanonicalJSON.canonicalString(of: Data("[\(input)]".utf8))
            #expect(actual == "[\(expected)]", "Girdi: \(input)")
        }

        // RFC 8785 bileşik yapı örneği
        let composite = #"{"numbers":[333333333.33333329,1E30,4.50,2e-3,0.000000000000000000000000001],"literals":[null,true,false]}"#
        let expectedComposite = #"{"literals":[null,true,false],"numbers":[333333333.3333333,1e+30,4.5,0.002,1e-27]}"#
        #expect(try CanonicalJSON.canonicalString(of: Data(composite.utf8)) == expectedComposite)
    }

    @Test("RC-AC-2 / RFC 8785 §3.2.2.2: Dizgi en az kaçış ve ham UTF-8 kuralları")
    func rfc8785MinimalStringEscapingAndRawUtf8() throws {
        // RFC 8785 §3.2.2.2 örneği: kontrol karakterleri (\b,\t,\n,\f,\r veya küçük harf \u00xx), \" ve \\, / kaçışsız, diğerleri ham UTF-8.
        let input = #"["€$\u000F\u000aA'\u0042\u0022\u005c\\\"\/","\u0000\u0008\u0009\u000c\u000d\u001f","https://example.com/a/b","\ud83d\ude00","İıĞğÜüŞşÖöÇç"]"#
        let expected = "[\"€$\\u000f\\nA'B\\\"\\\\\\\\\\\"/\",\"\\u0000\\b\\t\\f\\r\\u001f\",\"https://example.com/a/b\",\"😀\",\"İıĞğÜüŞşÖöÇç\"]"

        let outBytes = try CanonicalJSON.canonicalBytes(of: Data(input.utf8))
        #expect(outBytes == Data(expected.utf8))
    }

    @Test("RC-AC-2: Geçersiz JSON, tekil vekil (lone surrogate), sonsuz sayı ve yinelenen anahtar reddedilir")
    func canonicalJSONRejectsInvalidInputs() {
        let invalidStrings = [
            "",
            "{",
            #"{"a":1,}"#,
            "[1,2,]",
            #"{"a":1,"a":2}"#,
            #"{"a":1} trailing"#,
            "[1e400]",
            "[-1e400]",
            "[+1]",
            "[01]",
            "[1.]",
            "[.5]",
            #"["\ud800"]"#,
            #"["\udead"]"#,
            #"["\ud800\u0041"]"#,
            "[\"ham\nkontrol\"]",
        ]

        for bad in invalidStrings {
            #expect(throws: (any Error).self, "Reddedilmeliydi: \(bad)") {
                _ = try CanonicalJSON.canonicalBytes(of: Data(bad.utf8))
            }
        }

        // Geçersiz UTF-8 bayt dizisi
        let invalidUTF8 = Data([0x7B, 0x22, 0xFF, 0x22, 0x3A, 0x31, 0x7D])
        #expect(throws: CanonicalJSONError.invalidUTF8) {
            _ = try CanonicalJSON.canonicalBytes(of: invalidUTF8)
        }
    }

    @Test("RC-FR-008 / RC-FR-073 / RC-AC-15: SHA-256 küçük harf hex hesabı ve biçim doğrulaması")
    func sha256LowercaseHexMatchesSharedVectorAndValidatesFormat() throws {
        let (_, vector, _) = try Self.loadSharedVector()
        let bundleBytes = Data(vector.configBundle.canonicalUtf8.utf8)

        #expect(SHA256Hex.hash(bundleBytes) == vector.configBundle.sha256)
        #expect(bundleBytes.sha256Hex == vector.configBundle.sha256)
        #expect(SHA256Hex.matches(bundleBytes, expectedHex: vector.configBundle.sha256))

        // Boş veri bilinen SHA-256 değeri
        #expect(Data().sha256Hex == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")

        // Biçim kuralları (RC-AC-15): büyük harf veya 64 karakter olmayan sha256 reddedilir.
        #expect(SHA256Hex.isValidLowercaseHex(vector.configBundle.sha256))
        #expect(!SHA256Hex.isValidLowercaseHex(vector.configBundle.sha256.uppercased()))
        #expect(!SHA256Hex.matches(bundleBytes, expectedHex: vector.configBundle.sha256.uppercased()))
        #expect(!SHA256Hex.isValidLowercaseHex(String(vector.configBundle.sha256.dropLast())))
        #expect(!SHA256Hex.isValidLowercaseHex(vector.configBundle.sha256 + "0"))
        #expect(!SHA256Hex.isValidLowercaseHex(String(repeating: "g", count: 64)))
    }

    // MARK: - RC-T02: SignatureVerifier (Ed25519) ve Manifest

    @Test("RC-AC-1: Ortak vektördeki imzalı manifest kabul edilir ve Manifest alanları çözülür")
    func validSignedManifestAccepted() throws {
        let (_, vector, root) = try Self.loadSharedVector()
        let rawKey = try #require(Data(base64Encoded: vector.publicKeyRawBase64))
        let verifier = try SignatureVerifier(rawPublicKeys: [vector.keyId: rawKey])

        let signedManifestData = try Self.subJSONData(root, path: ["manifestSigned"])
        let manifest = try verifier.verify(manifestData: signedManifestData)

        #expect(manifest.schema == 1)
        #expect(manifest.keyId == "test-rfc8032-1")
        #expect(manifest.publishedAt == "2026-12-08T10:00:00Z")
        #expect(manifest.publishedDate != nil)
        #expect(manifest.signature == vector.signatureBase64)
        #expect(manifest.bundles.count == 1)

        let configEntry = try #require(manifest.bundles[.config])
        #expect(configEntry.version == 12)
        #expect(configEntry.sha256 == vector.configBundle.sha256)
        #expect(configEntry.minAppVersion == "1.0.0")
        #expect(configEntry.hasValidSHA256)
        #expect(configEntry.parsedMinAppVersion == AppVersion(major: 1, minor: 0, patch: 0))
    }

    @Test("RC-AC-1 & RC-AC-15: Ortak vektördeki tüm negatif girdiler ve eksik/bozuk imzalar reddedilir")
    func negativeVectorsAndMalformedSignaturesRejected() throws {
        let (_, vector, root) = try Self.loadSharedVector()
        let rawKey = try #require(Data(base64Encoded: vector.publicKeyRawBase64))
        let verifier = try SignatureVerifier(rawPublicKeys: [vector.keyId: rawKey])
        let validPayload = Data(vector.manifestCanonicalUtf8.utf8)

        // Doğrudan payload doğrulaması: pozitif kontrol
        try verifier.verify(signatureBase64: vector.signatureBase64, keyId: vector.keyId, payload: validPayload)

        // 1. negative.tamperedPayload (version 12 -> 13)
        #expect(throws: SignatureVerificationError.invalidSignature) {
            try verifier.verify(
                signatureBase64: vector.signatureBase64,
                keyId: vector.keyId,
                payload: Data(vector.negative.tamperedPayload.utf8)
            )
        }

        // Manifest JSON üzerinde bayt değişikliği (version 12 -> 13, eski imza ile)
        var tamperedObj = try #require(try JSONSerialization.jsonObject(with: Data(vector.negative.tamperedPayload.utf8)) as? [String: Any])
        tamperedObj["signature"] = vector.signatureBase64
        let tamperedManifestData = try JSONSerialization.data(withJSONObject: tamperedObj)
        #expect(throws: SignatureVerificationError.invalidSignature) {
            _ = try verifier.verify(manifestData: tamperedManifestData)
        }

        // 2. negative.unpaddedSignature (RC-FR-073, RC-AC-15: dolgusuz base64 reddedilir)
        #expect(throws: SignatureVerificationError.invalidSignatureEncoding) {
            try verifier.verify(
                signatureBase64: vector.negative.unpaddedSignature,
                keyId: vector.keyId,
                payload: validPayload
            )
        }

        var unpaddedManifest = try #require(root["manifestSigned"] as? [String: Any])
        unpaddedManifest["signature"] = vector.negative.unpaddedSignature
        let unpaddedManifestData = try JSONSerialization.data(withJSONObject: unpaddedManifest)
        #expect(throws: SignatureVerificationError.invalidSignatureEncoding) {
            _ = try verifier.verify(manifestData: unpaddedManifestData)
        }

        // 3. negative.unknownKeyId
        #expect(throws: SignatureVerificationError.unknownKeyId(vector.negative.unknownKeyId)) {
            try verifier.verify(
                signatureBase64: vector.signatureBase64,
                keyId: vector.negative.unknownKeyId,
                payload: validPayload
            )
        }

        var unknownKeyManifest = try #require(root["manifestSigned"] as? [String: Any])
        unknownKeyManifest["keyId"] = vector.negative.unknownKeyId
        let unknownKeyManifestData = try JSONSerialization.data(withJSONObject: unknownKeyManifest)
        #expect(throws: SignatureVerificationError.unknownKeyId(vector.negative.unknownKeyId)) {
            _ = try verifier.verify(manifestData: unknownKeyManifestData)
        }

        // 4. Eksik signature alanı (manifestUnsigned ve null signature)
        let unsignedManifestData = try Self.subJSONData(root, path: ["manifestUnsigned"])
        #expect(throws: SignatureVerificationError.missingSignature) {
            _ = try verifier.verify(manifestData: unsignedManifestData)
        }

        let nullSigJSON = #"{"schema":1,"publishedAt":"2026-12-08T10:00:00Z","bundles":{},"keyId":"test-rfc8032-1","signature":null}"#
        #expect(throws: SignatureVerificationError.missingSignature) {
            _ = try verifier.verify(manifestData: Data(nullSigJSON.utf8))
        }

        // 5. Çözülemeyen base64, 64 bayt olmayan imza ve kanonik olmayan dolgu bitleri
        let badSignatures = [
            "",
            "%%%gecersiz%%%",
            Data(repeating: 0xAA, count: 32).base64EncodedString(), // 32 bayt (64 değil)
            Data(repeating: 0xBB, count: 63).base64EncodedString(), // 63 bayt
            Data(repeating: 0xCC, count: 65).base64EncodedString(), // 65 bayt
            vector.signatureBase64.replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_"), // URL-safe base64
            " " + vector.signatureBase64, // boşluklu
            String(vector.signatureBase64.dropLast(3)) + "h==", // kullanılmayan dolgu bitleri sıfır değil ('g' -> 'h')
        ]

        for badSig in badSignatures {
            #expect(throws: SignatureVerificationError.invalidSignatureEncoding, "Reddedilmeliydi: \(badSig)") {
                try verifier.verify(signatureBase64: badSig, keyId: vector.keyId, payload: validPayload)
            }
        }
    }

    @Test("RC-FR-006 / RC-AC-1: Anahtar rotasyonu (2 gömülü anahtar) ve en fazla 2 anahtar sınırı")
    func keyRotationWithSecondKeyAndMaxTwoKeysConstraint() throws {
        let (_, vector, root) = try Self.loadSharedVector()
        let key1 = try Self.vectorPublicKey(vector)
        let rotatedPrivateKey = Curve25519.Signing.PrivateKey()
        let rotatedKeyId = "test-rotated-2"

        // Rotasyon adım 1 & 2: Uygulamada hem eski hem yeni açık anahtar gömülüyken her ikisi de doğrulanır.
        let dualVerifier = try SignatureVerifier(validatingKeys: [
            vector.keyId: key1,
            rotatedKeyId: rotatedPrivateKey.publicKey,
        ])

        // Eski anahtarla imzalı manifest geçer
        let manifestFromKey1 = try dualVerifier.verify(manifestData: try Self.subJSONData(root, path: ["manifestSigned"]))
        #expect(manifestFromKey1.keyId == vector.keyId)

        // Yeni anahtarla çalışma anında imzalanan manifest de geçer
        let unsignedNext = """
        {
          "schema": 1,
          "publishedAt": "2026-12-09T12:00:00Z",
          "bundles": {
            "config": {
              "version": 13,
              "sha256": "\(vector.configBundle.sha256)",
              "minAppVersion": "1.0.0"
            }
          },
          "keyId": "\(rotatedKeyId)"
        }
        """
        let canonicalNext = try CanonicalJSON.canonicalBytes(of: Data(unsignedNext.utf8))
        let nextSig = try rotatedPrivateKey.signature(for: canonicalNext).base64EncodedString()

        var signedNextObj = try #require(try JSONSerialization.jsonObject(with: Data(unsignedNext.utf8)) as? [String: Any])
        signedNextObj["signature"] = nextSig
        let signedNextData = try JSONSerialization.data(withJSONObject: signedNextObj)

        let manifestFromKey2 = try dualVerifier.verify(manifestData: signedNextData)
        #expect(manifestFromKey2.keyId == rotatedKeyId)
        #expect(manifestFromKey2.bundles[.config]?.version == 13)

        // Rotasyon adım 3: Eski açık anahtar kaldırıldıktan sonra yalnızca yeni anahtar kabul edilir.
        let postRotationVerifier = SignatureVerifier(keys: [rotatedKeyId: rotatedPrivateKey.publicKey])
        #expect((try? postRotationVerifier.verify(manifestData: signedNextData))?.keyId == rotatedKeyId)
        #expect(throws: SignatureVerificationError.unknownKeyId(vector.keyId)) {
            _ = try postRotationVerifier.verify(manifestData: try Self.subJSONData(root, path: ["manifestSigned"]))
        }

        // En fazla 2 anahtar sınırı
        let thirdKey = Curve25519.Signing.PrivateKey().publicKey
        #expect(throws: SignatureVerificationError.tooManyKeys(3)) {
            _ = try SignatureVerifier(validatingKeys: [
                vector.keyId: key1,
                rotatedKeyId: rotatedPrivateKey.publicKey,
                "test-3": thirdKey,
            ])
        }
    }

    @Test("RC-FR-007, RC-FR-011, RC-FR-037, RC-FR-073: Şema sürümü, bilinmeyen kind ve publishedAt Z kuralı")
    func manifestSchemaForwardCompatibilityAndTimestampValidation() throws {
        let priv = Curve25519.Signing.PrivateKey()
        let keyId = "test-ephemeral"
        let verifier = SignatureVerifier(keys: [keyId: priv.publicKey])

        func signManifestJSON(_ unsignedJSON: String) throws -> Data {
            let payload = try CanonicalJSON.canonicalBytes(of: Data(unsignedJSON.utf8))
            let sig = try priv.signature(for: payload).base64EncodedString()
            var obj = try #require(try JSONSerialization.jsonObject(with: Data(unsignedJSON.utf8)) as? [String: Any])
            obj["signature"] = sig
            return try JSONSerialization.data(withJSONObject: obj)
        }

        // RC-FR-007: schema > 1 veya schema < 1 reddedilir (imza geçerli olsa bile)
        let schema2 = try signManifestJSON("""
        {"schema":2,"publishedAt":"2026-12-08T10:00:00Z","bundles":{},"keyId":"\(keyId)"}
        """)
        #expect(throws: SignatureVerificationError.unsupportedSchema(2)) {
            _ = try verifier.verify(manifestData: schema2)
        }
        let schema0 = try signManifestJSON("""
        {"schema":0,"publishedAt":"2026-12-08T10:00:00Z","bundles":{},"keyId":"\(keyId)"}
        """)
        #expect(throws: SignatureVerificationError.unsupportedSchema(0)) {
            _ = try verifier.verify(manifestData: schema0)
        }

        // RC-FR-037 & RC-FR-011: bilinmeyen kind ("audio") ve ek alanlar imza doğrulamasını bozmaz, yok sayılır
        let validSha = String(repeating: "a", count: 64)
        let withUnknownKind = try signManifestJSON("""
        {
          "schema": 1,
          "publishedAt": "2026-12-08T10:00:00.250Z",
          "extraTopLevel": true,
          "bundles": {
            "cities": { "version": 2, "sha256": "\(validSha)", "minAppVersion": "1.0", "extraField": 42 },
            "audio": { "version": 1, "sha256": "\(validSha)", "minAppVersion": "1.2.0" }
          },
          "keyId": "\(keyId)"
        }
        """)
        let verified = try verifier.verify(manifestData: withUnknownKind)
        #expect(verified.bundles.keys.sorted(by: { $0.rawValue < $1.rawValue }) == [.cities])
        #expect(verified.bundles[.cities]?.version == 2)
        #expect(verified.publishedDate != nil)

        // Manifest Codable gidiş-dönüş (bundles alanı JSON dizisi değil JSON nesnesi olarak kodlanmalı)
        let encoded = try JSONEncoder().encode(verified)
        let encodedObject = try #require(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        #expect(encodedObject["bundles"] is [String: Any])
        let roundTripped = try JSONDecoder().decode(Manifest.self, from: encoded)
        #expect(roundTripped == verified)

        // RC-FR-073 / RC-AC-15: Z ile bitmeyen publishedAt reddedilir
        let nonZTimestamp = try signManifestJSON("""
        {"schema":1,"publishedAt":"2026-12-08T10:00:00+03:00","bundles":{},"keyId":"\(keyId)"}
        """)
        #expect(throws: SignatureVerificationError.invalidManifest) {
            _ = try verifier.verify(manifestData: nonZTimestamp)
        }
    }

    // MARK: - RC-T03: AppVersion Semver Karşılaştırması

    @Test("RC-FR-009 / RC-AC-4: AppVersion semver karşılaştırması (1.0 == 1.0.0) ve geçersiz biçimler")
    func appVersionSemverComparisonAndParsing() throws {
        // Eksik bileşen 0 kabul edilir: 1 == 1.0 == 1.0.0
        let v1 = try #require(AppVersion("1"))
        let v1_0 = try #require(AppVersion("1.0"))
        let v1_0_0 = try #require(AppVersion("1.0.0"))
        #expect(v1 == v1_0)
        #expect(v1_0 == v1_0_0)
        #expect(v1.hashValue == v1_0_0.hashValue)
        #expect(Set([v1_0]).contains(v1_0_0))
        #expect(v1_0.description == "1.0.0")

        #expect(AppVersion("1.2") == AppVersion("1.2.0"))

        // RC-AC-4: minAppVersion "9.0.0" olan paket 1.0.0 uygulamada uyumsuz sayılır
        let v9 = try #require(AppVersion("9.0.0"))
        #expect(v9 > v1_0_0)
        let futureBundle = BundleEntry(version: 1, sha256: String(repeating: "0", count: 64), minAppVersion: "9.0.0")
        let currentBundle = BundleEntry(version: 1, sha256: String(repeating: "0", count: 64), minAppVersion: "1.0")
        #expect(!futureBundle.isCompatible(with: v1_0_0))
        #expect(currentBundle.isCompatible(with: v1_0_0))

        // Sayısal sıralama (dizgi sıralaması değil: 1.10.0 > 1.2.9)
        #expect(try #require(AppVersion("1.10.0")) > #require(AppVersion("1.2.9")))
        #expect(try #require(AppVersion("2.0.0")) > #require(AppVersion("1.99.99")))
        #expect(try #require(AppVersion("1.0.1")) > #require(AppVersion("1.0.0")))
        #expect(try #require(AppVersion("0.9.9")) < v1_0_0)

        // Codable gidiş-dönüş
        let encoded = try JSONEncoder().encode(AppVersion(major: 1, minor: 4))
        #expect(String(data: encoded, encoding: .utf8) == #""1.4.0""#)
        #expect(try JSONDecoder().decode(AppVersion.self, from: Data(#""1.4""#.utf8)) == AppVersion(major: 1, minor: 4, patch: 0))

        // Geçersiz girdiler nil döner
        for invalid in ["", "v1.0.0", "1.0.0.0", "1..0", ".1.0", "1.0.", "-1.0.0", "1.-1.0", "+1.0.0", "01.0.0", "1.02.0", "1.0.0-beta", "1.a.0", "1.0.0 "] {
            #expect(AppVersion(invalid) == nil, "Geçersiz olmalıydı: '\(invalid)'")
        }
    }
}
