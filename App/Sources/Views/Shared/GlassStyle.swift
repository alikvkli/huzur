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
    func glassIconButton() -> some View {
        if #available(iOS 26, *) {
            buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
        } else {
            buttonStyle(.plain)
                .background(.ultraThinMaterial, in: Circle())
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
