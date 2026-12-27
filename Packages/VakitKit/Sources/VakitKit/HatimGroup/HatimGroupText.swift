import Foundation

public enum HatimGroupText: Sendable {
    public static let nameLimit = 40
    public static let nicknameLimit = 20

    private static let allowedPunctuation: Set<Unicode.Scalar> = [
        ".", ",", "'", "\u{2019}", "-", "&", "(", ")",
    ]

    /// Sözleşme §11.1 metin kuralı; geçersizse `nil`.
    public static func clean(_ raw: String, limit: Int) -> String? {
        guard limit > 0 else { return nil }

        let nfc = raw.precomposedStringWithCanonicalMapping
        var collapsedScalars = String.UnicodeScalarView()
        collapsedScalars.reserveCapacity(nfc.unicodeScalars.count)
        var pendingSpace = false

        for scalar in nfc.unicodeScalars {
            if scalar.properties.isWhitespace {
                if !collapsedScalars.isEmpty {
                    pendingSpace = true
                }
            } else {
                if pendingSpace {
                    collapsedScalars.append(" ")
                    pendingSpace = false
                }
                collapsedScalars.append(scalar)
            }
        }

        let cleaned = String(collapsedScalars).precomposedStringWithCanonicalMapping
        guard !cleaned.isEmpty, cleaned.count <= limit else {
            return nil
        }

        let scalars = Array(cleaned.unicodeScalars)
        for (index, scalar) in scalars.enumerated() {
            guard isAllowed(scalar) else {
                return nil
            }
            if scalar == "." {
                var next = index + 1
                while next < scalars.count && isCombiningMark(scalars[next]) {
                    next += 1
                }
                if next < scalars.count && (isLetter(scalars[next]) || isNumber(scalars[next])) {
                    return nil
                }
            }
        }

        return cleaned
    }

    private static func isAllowed(_ scalar: Unicode.Scalar) -> Bool {
        scalar == " "
            || isLetter(scalar)
            || isCombiningMark(scalar)
            || isNumber(scalar)
            || allowedPunctuation.contains(scalar)
    }

    private static func isLetter(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter:
            true
        default:
            false
        }
    }

    private static func isCombiningMark(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .nonspacingMark, .spacingMark:
            true
        default:
            false
        }
    }

    private static func isNumber(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .decimalNumber, .letterNumber, .otherNumber:
            true
        default:
            false
        }
    }
}
