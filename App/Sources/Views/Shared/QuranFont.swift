import SwiftUI
import UIKit

/// Kur'an metninin yazı tipi: Amiri Quran (SIL OFL 1.1). Metin her cihazda aynı görünür.
enum QuranFont {
    private static let name = "AmiriQuran-Regular"
    static func ui(_ size: CGFloat) -> UIFont { UIFont(name: name, size: size) ?? .systemFont(ofSize: size) }
    static func swiftUI(_ size: CGFloat) -> Font { .custom(name, fixedSize: size) }
}

/// Tek bir Arapça metin. Ekran okuyucu Arapça seslendirir (GD-FR-004).
struct ArabicTextView: View {
    /// `ArabicText` ile çizime hazırlanmış metin.
    let text: String
    let size: CGFloat
    var isCentered = false
    var numberColor: Color?

    var body: some View {
        Text(value)
            .font(QuranFont.swiftUI(size))
            .multilineTextAlignment(isCentered ? .center : .leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: isCentered ? .center : .leading)
            .environment(\.layoutDirection, .rightToLeft)
    }

    private var value: AttributedString {
        var value = AttributedString(text)
        value.languageIdentifier = "ar"
        // İşaret, ardındaki rakamla tek `Character` sayılır; bu yüzden kod noktasında aranır.
        if let numberColor, let mark = value.unicodeScalars.lastIndex(of: "\u{06DD}") {
            value[mark...].foregroundColor = numberColor
        }
        return value
    }
}
