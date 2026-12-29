import SwiftUI
import UIKit
import VakitKit

/// Kur'an metninin yazı tipi: Amiri Quran (SIL OFL 1.1). Metin her cihazda aynı görünür.
enum QuranFont {
    private static let name = "AmiriQuran-Regular"
    static func ui(_ size: CGFloat) -> UIFont { UIFont(name: name, size: size) ?? .systemFont(ofSize: size) }
    static func swiftUI(_ size: CGFloat) -> Font { .custom(name, fixedSize: size) }
}

/// Ayraçlı ayetin numara gülü: vurgu rengiyle dolu, rakamı açık (CO-FR-010).
struct VerseBadge: Equatable {
    let ayah: Int
    let size: CGFloat
    let fill: Color
    let ink: Color

    // Amiri Quran'da gülün çizimi, yazı boyutunun katı olarak: soldan 0,04–1,24; satır tabanının 0,37 altı–0,71 üstü.
    private static let left = 0.02, top = 0.72, width = 1.24, height = 1.11

    /// Gülün, sol kenarı ve satır tabanı verilen metindeki yeri.
    func frame(left: CGFloat, baseline: CGFloat) -> CGRect {
        CGRect(x: left + Self.left * size, y: baseline - Self.top * size, width: Self.width * size, height: Self.height * size)
    }

    /// Görüntünün alt kenarı satır tabanına oturunca gereken kaydırma.
    var baselineOffset: CGFloat { (Self.top - Self.height) * size }

    @MainActor func image() -> UIImage {
        let bounds = CGRect(x: 0, y: 0, width: Self.width * size, height: Self.height * size)
        let mark = NSAttributedString(string: ArabicText.mark(ayah: ayah),
                                      attributes: [.font: QuranFont.ui(size), .foregroundColor: UIColor(ink)])
        return UIGraphicsImageRenderer(bounds: bounds).image { renderer in
            UIColor(fill).setFill()
            UIBezierPath(roundedRect: bounds, cornerRadius: bounds.height / 2).fill()
            let context = renderer.cgContext
            context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
            context.textPosition = CGPoint(x: -Self.left * size, y: Self.top * size)
            CTLineDraw(CTLineCreateWithAttributedString(mark), context)
        }
    }
}

/// Tek bir Arapça metin. Ekran okuyucu Arapça seslendirir (GD-FR-004).
struct ArabicTextView: View {
    /// `ArabicText` ile çizime hazırlanmış metin.
    let text: String
    let size: CGFloat
    var isCentered = false
    var numberColor: Color?
    /// Ayraçlı ayette sondaki numaranın yerine geçer.
    var badge: VerseBadge?

    var body: some View {
        content
            .font(QuranFont.swiftUI(size))
            .multilineTextAlignment(isCentered ? .center : .leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: isCentered ? .center : .leading)
            .environment(\.layoutDirection, .rightToLeft)
    }

    private var content: Text {
        guard let badge, let mark = value.unicodeScalars.lastIndex(of: "\u{06DD}") else { return Text(value) }
        return Text(AttributedString(value[..<mark])) + Text(Image(uiImage: badge.image())).baselineOffset(badge.baselineOffset)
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
