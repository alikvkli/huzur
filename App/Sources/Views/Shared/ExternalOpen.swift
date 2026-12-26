import SwiftUI

extension EnvironmentValues {
    /// Widget ya da bildirim yeni bir ekran açtıkça artar.
    @Entry var externalOpenCount = 0
}

extension View {
    /// Açık sayfayı widget ya da bildirimle gelen ekranın önünden kaldırır (IB-FR-021).
    func closesOnExternalOpen(_ close: @escaping () -> Void) -> some View {
        modifier(ExternalOpenModifier(close: close))
    }
}

private struct ExternalOpenModifier: ViewModifier {
    let close: () -> Void
    @Environment(\.externalOpenCount) private var count

    func body(content: Content) -> some View {
        content.onChange(of: count) { _, _ in close() }
    }
}
