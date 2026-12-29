import Foundation

/// QuranEnc açık tenvinleri kendi yazı tipine özgü kodlarla yazar; başka yazı tiplerinde ters ötre ve çift noktalı
/// üstün çizilir. Çizimden önce aynı işaretin Unicode koduna çevrilir. Saklanan metin değişmez (CO-FR-007).
public enum ArabicText {
    public static func forDisplay(_ text: String) -> String {
        var result = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\u{0657}": result.append("\u{08F0}")
            case "\u{065E}": result.append("\u{08F1}")
            case "\u{0656}": result.append("\u{08F2}")
            default: result.append(scalar)
            }
        }
        return String(result)
    }

    /// Ayetin ilk sözleri. Kelime ortasından kesilmez: kesik kelimenin işaretleri boşlukta kalır.
    public static func opening(_ text: String, words limit: Int = 5) -> String {
        let words = forDisplay(text).split(separator: " ")
        return words.prefix(limit).joined(separator: " ") + (words.count > limit ? " …" : "")
    }

    /// Ayet sonu işareti; bölünmez boşluk, işaretin tek başına alt satıra düşmesini önler.
    public static func verse(_ text: String, ayah: Int) -> String {
        forDisplay(text) + "\u{00A0}" + mark(ayah: ayah)
    }

    /// Numara gülü.
    public static func mark(ayah: Int) -> String {
        var result = "\u{06DD}"
        result.unicodeScalars.append(contentsOf: String(ayah).unicodeScalars.compactMap { UnicodeScalar($0.value - 0x30 + 0x0660) })
        return result
    }
}
