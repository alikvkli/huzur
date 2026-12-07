import SwiftUI

/// Huzur hilal işareti: dolu bir daireden kaydırılmış ikinci bir dairenin çıkarılmasıyla çizilir.
/// SF Symbol ay kullanılmaz; marka işareti olarak onboarding ve örnek bildirim simgesinde yer alır.
struct CrescentShape: Shape {
    /// Kesen dairenin yarıçapa oranla yatay kayması.
    var cutOffset: CGFloat = 0.42
    /// Kesen dairenin dış daireye oranla boyutu.
    var cutScale: CGFloat = 0.86

    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let outer = CGRect(
            x: rect.midX - side / 2,
            y: rect.midY - side / 2,
            width: side,
            height: side
        )
        let cutSide = side * cutScale
        let cut = CGRect(
            x: outer.midX - cutSide / 2 + side / 2 * cutOffset,
            y: outer.midY - cutSide / 2 - side * 0.08,
            width: cutSide,
            height: cutSide
        )
        return Path(ellipseIn: outer).subtracting(Path(ellipseIn: cut))
    }
}

struct CrescentMark: View {
    var color: Color
    var size: CGFloat = 40

    var body: some View {
        CrescentShape()
            .fill(color)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
