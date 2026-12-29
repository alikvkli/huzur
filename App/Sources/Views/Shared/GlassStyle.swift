import SwiftUI

extension View {
    @ViewBuilder
    func glassCapsule() -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular.interactive(), in: .capsule)
        } else {
            background(.ultraThinMaterial, in: Capsule())
        }
    }

    @ViewBuilder
    func glassCard(cornerRadius: CGFloat) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular.interactive(), in: .rect(cornerRadius: cornerRadius))
        } else {
            background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
        }
    }

    @ViewBuilder
    func glassIconButton() -> some View {
        if #available(iOS 26, *) {
            buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
        } else {
            buttonStyle(.plain)
                .background(.ultraThinMaterial, in: Circle())
        }
    }

    /// iOS 27 kaydırınca üst çubuğun altına keskin bir sınır çizer; içerik burada iOS 26'daki gibi yumuşakça erir.
    @ViewBuilder
    func softTopEdge() -> some View {
        if #available(iOS 26, *) {
            scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            self
        }
    }

    @ViewBuilder
    func toolbarGlassIconButton() -> some View {
        if #available(iOS 26, *) {
            self
        } else {
            glassIconButton()
        }
    }
}

extension ToolbarContent {
    @ToolbarContentBuilder
    func standaloneGlassToolbarItem() -> some ToolbarContent {
        if #available(iOS 26, *) {
            sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}
