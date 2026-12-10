import SwiftUI

struct RemoteBootstrapView: View {
    @Environment(\.colorScheme) private var colorScheme

    let state: RemoteBootstrapState
    let retry: () -> Void

    var body: some View {
        let atmosphere = Atmosphere.forPrayer(.imsak, colorScheme: colorScheme)
        ScrollView {
            VStack(spacing: 16) {
                ProgressView()
                    .controlSize(.small)
                    .tint(atmosphere.inkSecondary)
                    .accessibilityHidden(true)

                if state.phase == .waitingForNetwork || state.downloadFailed {
                    Text("İnternet bağlantısı bekleniyor")
                        .font(HuzurFont.heroName)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("remoteBootstrap.title")

                    Text(state.downloadFailed
                         ? "İçerik şu an indirilemedi. Biraz sonra tekrar denenecek."
                         : "Huzur ilk açılışta içeriğini bir kez indirir. Bağlantı gelince kendiliğinden devam eder.")
                        .font(HuzurFont.rowName)
                        .foregroundStyle(atmosphere.inkSecondary)

                    Button("Tekrar dene", action: retry)
                        .buttonStyle(.bordered)
                        .tint(atmosphere.ink)
                        .disabled(state.phase == .loading)
                } else {
                    Text("İçerik indiriliyor")
                        .font(HuzurFont.heroName)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(atmosphere.ink)
            .frame(maxWidth: 480)
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .atmosphereBackground(atmosphere)
    }
}
