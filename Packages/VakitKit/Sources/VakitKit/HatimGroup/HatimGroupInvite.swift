import CryptoKit
import Foundation

public enum HatimGroupInvite: Sendable {
    private static let inviteHost = "app.huzur.cloudkit.com.tr"
    private static let codeLength = 8
    private static let alphabet = Set("ABCDEFGHJKMNPQRSTUVWXYZ23456789".unicodeScalars)

    /// 8 geçerli karakter ya da `nil`; bağlantı yapıştırılırsa kodu çıkarır (§11.1, HG-FR-003).
    public static func normalize(_ raw: String) -> String? {
        if let direct = normalizeCode(raw) {
            return direct
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let parsed = URL(string: trimmed) else {
            return nil
        }
        return code(from: parsed)
    }

    /// Yalnızca `https`, host `app.huzur.cloudkit.com.tr`, yol `/hatim` ya da `/hatim/`, parça bölümü (§11.1).
    public static func code(from url: URL) -> String? {
        guard let scheme = url.scheme, asciiLowercased(scheme) == "https",
              url.user == nil, url.password == nil, url.port == nil,
              let host = url.host(percentEncoded: false), asciiLowercased(host) == inviteHost
        else {
            return nil
        }
        let path = url.path(percentEncoded: false)
        guard path == "/hatim" || path == "/hatim/" else {
            return nil
        }
        guard let fragment = URLComponents(url: url, resolvingAgainstBaseURL: true)?.fragment else {
            return nil
        }
        return normalizeCode(fragment)
    }

    public static func url(code: String) -> URL {
        let fragment = normalize(code) ?? code
        var components = URLComponents()
        components.scheme = "https"
        components.host = inviteHost
        components.path = "/hatim/"
        components.fragment = fragment
        return components.url ?? URL(string: "https://\(inviteHost)/hatim/")!
    }

    /// `"K7RM 4XPA"` biçiminde gösterim.
    public static func display(_ code: String) -> String {
        guard let clean = normalize(code) else { return code }
        return "\(clean.prefix(4)) \(clean.suffix(4))"
    }

    /// 32 rastgele bayt, dolgusuz base64url (43 karakter; §11.1).
    public static func makeMemberKey() -> String {
        let data = SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
        return data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    // MARK: - Yardımcılar

    private static func normalizeCode(_ raw: String) -> String? {
        var scalars: [Unicode.Scalar] = []
        scalars.reserveCapacity(codeLength)
        for scalar in raw.unicodeScalars {
            if scalar.properties.isWhitespace || scalar == "-" {
                continue
            }
            let upper = asciiUppercased(scalar)
            guard alphabet.contains(upper) else {
                return nil
            }
            scalars.append(upper)
            if scalars.count > codeLength {
                return nil
            }
        }
        guard scalars.count == codeLength else { return nil }
        return String(String.UnicodeScalarView(scalars))
    }

    private static func asciiUppercased(_ scalar: Unicode.Scalar) -> Unicode.Scalar {
        if scalar.value >= 0x61 && scalar.value <= 0x7A {
            return Unicode.Scalar(scalar.value - 32)!
        }
        return scalar
    }

    private static func asciiLowercased(_ text: String) -> String {
        var scalars = String.UnicodeScalarView()
        scalars.reserveCapacity(text.unicodeScalars.count)
        for scalar in text.unicodeScalars {
            if scalar.value >= 0x41 && scalar.value <= 0x5A {
                scalars.append(Unicode.Scalar(scalar.value + 32)!)
            } else {
                scalars.append(scalar)
            }
        }
        return String(scalars)
    }
}
