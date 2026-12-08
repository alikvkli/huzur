import Foundation

/// Uzak yapılandırma ve metrik taban adresleri (RC-FR-001, RC-FR-056).
///
/// Değerler yalnızca derleme ayarından (xcconfig → `Info.plist`) gelir; koda adres yazılmaz.
/// Boş, `https` olmayan ya da host'suz değer "kapalı" demektir: o kapı için hiçbir ağ isteği yapılmaz
/// ve uygulama gömülü varsayılanlarla çalışır (Anayasa II).
public struct RemoteEndpoints: Sendable, Equatable {
    /// `Info.plist` anahtarı: manifest/paket kökü (`PUBLIC_BASE_URL`, CDN).
    public static let configInfoKey = "HuzurRemoteBaseURL"
    /// `Info.plist` anahtarı: metrik tabanı (sözleşme §7.1 `API_BASE_URL`).
    public static let metricsInfoKey = "API_BASE_URL"

    public let configBaseURL: URL?
    public let metricsBaseURL: URL?

    public init(configBaseURL: String?, metricsBaseURL: String?) {
        self.configBaseURL = Self.parse(configBaseURL)
        self.metricsBaseURL = Self.parse(metricsBaseURL)
    }

    /// İki kapı da kapalı.
    public static let disabled = RemoteEndpoints(configBaseURL: nil, metricsBaseURL: nil)

    /// `Info.plist` sözlüğünden okur.
    public init(infoDictionary: [String: Any]?) {
        self.init(
            configBaseURL: infoDictionary?[Self.configInfoKey] as? String,
            metricsBaseURL: infoDictionary?[Self.metricsInfoKey] as? String
        )
    }

    /// Yalnızca boş olmayan, `https` şemalı ve host'u olan adres kabul edilir.
    static func parse(_ raw: String?) -> URL? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty,
              let url = URL(string: trimmed),
              url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty
        else { return nil }
        return url
    }
}

/// Uygulamaya gömülü güvenilir manifest açık anahtarları (RC-FR-006; en fazla 2).
///
/// Yalnızca açık anahtar taşır; gizli değildir. Özel anahtar yalnızca yayın hattının ortam değişkenindedir.
/// Rotasyon sırası sözleşme §7.2'dedir. Test anahtarları yalnızca test hedefindedir.
public enum TrustedKeys {
    /// `keyId → ham 32 bayt Ed25519 açık anahtar (standart base64)`.
    static let productionRaw: [String: String] = [
        "2026-12": "4QouB1PCAYSN4j+ytWqpaaew6Nuh/DcXvoH8h41X62E=",
    ]

    /// Üretim doğrulayıcısı.
    public static let production: SignatureVerifier = {
        var raw: [String: Data] = [:]
        for (keyId, base64) in productionRaw {
            guard let data = Data(base64Encoded: base64) else {
                preconditionFailure("Gömülü açık anahtar base64 değil: \(keyId)")
            }
            raw[keyId] = data
        }
        do {
            return try SignatureVerifier(rawPublicKeys: raw)
        } catch {
            preconditionFailure("Gömülü açık anahtar geçersiz: \(error)")
        }
    }()
}
