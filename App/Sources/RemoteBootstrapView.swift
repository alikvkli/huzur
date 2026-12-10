import SwiftUI

struct RemoteBootstrapView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title) private var titleSize = 26.0
    @ScaledMetric(relativeTo: .subheadline) private var copyWidth = 244.0
    @ScaledMetric(relativeTo: .subheadline) private var bodyLineSpacing = 4.0

    let state: RemoteBootstrapState
    let retry: () -> Void

    private let atmosphere = Atmosphere.onboarding
    private let onAccent = Color(red: 28.0 / 255, green: 32.0 / 255, blue: 54.0 / 255)

    var body: some View {
        GeometryReader { geometry in
            let height = geometry.size.height + geometry.safeAreaInsets.top + geometry.safeAreaInsets.bottom
            let top = max(24, height * (190.0 / 640) - geometry.safeAreaInsets.top)

            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 40) {
                        horizon
                        copy
                    }
                    .id(state.phase)
                    .transition(.opacity)
                    .padding(.top, top)
                    .padding(.bottom, 24)
                    .frame(maxWidth: .infinity)
                }

                if state.phase != .loading {
                    retryButton
                        .id(state.phase)
                        .transition(.opacity)
                        .padding(.top, 8)
                        .padding(.bottom, max(0, 44 - geometry.safeAreaInsets.bottom))
                }
            }
            .animation(.easeInOut(duration: 0.2), value: state.phase)
        }
        .atmosphereBackground(atmosphere)
        .preferredColorScheme(.dark)
    }

    private var copy: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.system(size: titleSize, weight: .semibold))
                .tracking(-0.2)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("remoteBootstrap.title")

            Text(message)
                .font(.subheadline)
                .lineSpacing(bodyLineSpacing)
                .foregroundStyle(atmosphere.ink.opacity(0.68))
                .frame(maxWidth: copyWidth)
                .padding(.top, 12)

            hint
                .font(.footnote)
                .foregroundStyle(atmosphere.ink.opacity(0.42))
                .frame(maxWidth: copyWidth)
                .padding(.top, 22)
        }
        .foregroundStyle(atmosphere.ink)
        .multilineTextAlignment(.center)
        .frame(maxWidth: 480)
        .padding(.horizontal, 28)
    }

    @ViewBuilder
    private var hint: some View {
        switch state.phase {
        case .loading:
            if let progress = state.progress, progress.total > 0 {
                Text("\(progress.completed) / \(progress.total) paket indirildi")
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(.default, value: progress.completed)
                    .accessibilityLabel(Text("İndirme ilerlemesi"))
                    .accessibilityValue(Text("\(progress.total) paketten \(progress.completed) tanesi"))
                    .accessibilityIdentifier("remoteBootstrap.progress")
            } else {
                Text("Sunucuya bağlanılıyor…")
                    .accessibilityIdentifier("remoteBootstrap.progress")
            }

        case .waitingForNetwork:
            Text("Bağlanınca indirme kendiliğinden devam eder.")

        case .serverError:
            if let retryDate = state.nextRetryDate {
                let startedAt = retryDate.addingTimeInterval(-TimeInterval(state.retryDelay))
                TimelineView(.periodic(from: startedAt, by: 1)) { context in
                    let seconds = max(0, Int(ceil(retryDate.timeIntervalSince(context.date))))
                    if seconds == 0 {
                        Text("Yeniden deneniyor…")
                    } else {
                        Text("\(seconds) saniye sonra tekrar denenecek")
                    }
                }
                .accessibilityIdentifier("remoteBootstrap.countdown")
            }

        case .ready:
            EmptyView()
        }
    }

    private var title: LocalizedStringKey {
        switch state.phase {
        case .ready, .loading: "Huzur hazırlanıyor"
        case .waitingForNetwork: "İnternete bağlanın"
        case .serverError: "İndirme tamamlanamadı"
        }
    }

    private var message: LocalizedStringKey {
        switch state.phase {
        case .ready, .loading: "Namaz vakitleri ve günlük içerikler indiriliyor. Bu işlem yalnızca ilk açılışta yapılır."
        case .waitingForNetwork: "İlk kurulum için internet gerekiyor. Sonrasında Huzur’u çevrimdışı da kullanabilirsiniz."
        case .serverError: "İlk kurulum için gereken içeriklere şu anda ulaşılamıyor."
        }
    }

    private var retryButton: some View {
        let label: LocalizedStringKey = state.phase == .serverError ? "Şimdi tekrar dene" : "Tekrar dene"
        return Button(action: retry) {
            Text(label)
                .font(.system(.callout, weight: .semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(onAccent)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(atmosphere.accent, in: Capsule(style: .circular))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("remoteBootstrap.retry")
        .frame(maxWidth: 480)
        .padding(.horizontal, 24)
    }

    private var horizon: some View {
        BootstrapHorizon(
            state: state,
            accent: atmosphere.accent,
            track: atmosphere.ink.opacity(0.22),
            reduceMotion: reduceMotion
        )
        .accessibilityHidden(true)
    }
}

private struct BootstrapHorizon: View {
    let state: RemoteBootstrapState
    let accent: Color
    let track: Color
    let reduceMotion: Bool

    @State private var animationStart = Date.now

    private let width = 180.0
    private let shimmerWidth = 42.0

    var body: some View {
        let isLoading = state.phase == .loading
        let isOffline = state.phase == .waitingForNetwork
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || !(isLoading || isOffline))) { context in
            let time = max(0, context.date.timeIntervalSince(animationStart))
            let rise = reduceMotion ? 0.5 : oscillation(time: time, period: 3.2)
            let glow = reduceMotion ? 0.35 : 0.25 + 0.30 * oscillation(time: time, period: 3)
            let sunTop = isLoading ? 40 - 30 * rise : (isOffline ? 44 : 30)

            ZStack(alignment: .bottom) {
                RadialGradient(colors: [accent.opacity(0.28), .clear], center: .center, startRadius: 0, endRadius: 55)
                    .frame(width: 120, height: 120)
                    .scaleEffect(x: 200.0 / 120, y: 1)
                    .opacity(isOffline ? glow : 1)
                    .offset(y: 30)

                Circle()
                    .fill(accent)
                    .frame(width: 96, height: 96)
                    .offset(y: sunTop)
                    .frame(height: 64, alignment: .top)
                    .clipped()
                    .opacity(isLoading ? 1 : (isOffline ? 0.55 : 0.75))
                    .offset(y: -6)

                Capsule()
                    .fill(track)
                    .frame(width: width, height: 3)
                    .overlay(alignment: .leading) {
                        if isLoading {
                            if let progress = state.progress {
                                let fraction = progress.total == 0 ? 1 : Double(progress.completed) / Double(progress.total)
                                Capsule()
                                    .fill(accent)
                                    .frame(width: width * fraction)
                                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: fraction)
                            } else if !reduceMotion {
                                let position = time.truncatingRemainder(dividingBy: 2.8) / 2.8
                                Capsule()
                                    .fill(accent.opacity(0.85))
                                    .frame(width: shimmerWidth)
                                    .blur(radius: 3)
                                    .offset(x: (width + shimmerWidth) * position - shimmerWidth)
                            }
                        }
                    }
                    .clipShape(Capsule())
            }
            .frame(width: width, height: 70, alignment: .bottom)
        }
    }

    private func oscillation(time: TimeInterval, period: TimeInterval) -> Double {
        (1 - cos(2 * .pi * time / period)) / 2
    }
}
