import SwiftUI

struct SettingsToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(configuration)
            .toggleStyle(.switch)
            .tint(Color(red: 0.20, green: 0.55, blue: 0.47))
    }
}
