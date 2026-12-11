import AVFoundation
import VakitKit
import SwiftUI
import UIKit

struct GreetingPage: View {
    let greeting: Greeting
    let category: String
    let files: GreetingFileStore?
    let loadsMedia: Bool
    let online: Bool
    let refreshVersion: Int
    let bottomInset: CGFloat
    let isCurrent: Bool
    let isFavorite: Bool
    let playback: GreetingVideoPool.Slot?
    let canPlayVideo: Bool
    /// Kendiliğinden oynatma açıkken oynat düğmesi gösterilmez.
    let autoplays: Bool
    /// Akış düzeyindeki ses tercihi (GreetingVideoPool.isMuted).
    let isMuted: Bool
    let setMuted: (Bool) -> Void
    let fileActionInProgress: Bool
    let toggleFavorite: () -> Void
    let startVideo: () -> Void
    let setZooming: (Bool) -> Void
    let performFileAction: (GreetingFileActions.Action) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var image: UIImage?
    @State private var mediaMissing = false
    @State private var hasCachedVideo = false
    @State private var mediaRetry = 0
    @State private var soundFeedback: Bool?
    @GestureState private var magnification = 1.0

    private struct MediaRequest: Equatable {
        let greeting: Greeting
        let loadsMedia: Bool
        let online: Bool
        let refreshVersion: Int
        let mediaRetry: Int
    }

    private var mediaRequest: MediaRequest {
        MediaRequest(greeting: greeting, loadsMedia: loadsMedia, online: online,
                     refreshVersion: refreshVersion, mediaRetry: mediaRetry)
    }

    private var video: GreetingVideoPool.Slot? {
        guard playback?.greeting == greeting else { return nil }
        return playback
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                background
                media(in: geometry.size)
                LinearGradient(colors: [.clear, .black.opacity(0.66)], startPoint: .top, endPoint: .bottom)
                    .frame(maxHeight: geometry.size.height * 0.45)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                playbackControls
                caption
                if isCurrent, let video, !video.hasFailed, case .video(_, _, let duration) = greeting.media {
                    GreetingPlaybackProgress(player: video.player, duration: Double(duration) / 1000)
                        .id(ObjectIdentifier(video.player))
                        .padding(.bottom, bottomInset + 5)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                }
            }
        }
        .clipped()
        .accessibilityElement(children: .contain)
        .task(id: mediaRequest) { [request = mediaRequest] in await loadMedia(request) }
        .task(id: soundFeedback) {
            guard soundFeedback != nil else { return }
            do {
                try await Task.sleep(for: .milliseconds(750))
                soundFeedback = nil
            } catch {}
        }
        .onChange(of: magnification > 1) { _, zooming in setZooming(zooming) }
        .onChange(of: isCurrent) { _, current in
            if !current { soundFeedback = nil }
        }
    }

    private var background: Color {
        let rgb = UInt32(greeting.color.dropFirst(), radix: 16) ?? 0x111113
        return Color(red: Double((rgb >> 16) & 255) / 255, green: Double((rgb >> 8) & 255) / 255,
                     blue: Double(rgb & 255) / 255)
    }

    private func media(in size: CGSize) -> some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size.width, height: size.height)
                    .scaleEffect(magnification)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: magnification == 1)
            }
            if let video, !video.hasFailed {
                GreetingPlayerSurface(player: video.player)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityHidden(true)
        .contentShape(Rectangle())
        .simultaneousGesture(MagnifyGesture().updating($magnification) { value, scale, _ in
            scale = min(max(1, value.magnification), 3)
        }, including: greeting.isVideo ? .none : .gesture)
    }

    private func toggleSound(_ video: GreetingVideoPool.Slot) {
        setMuted(!isMuted)
        soundFeedback = !isMuted
    }

    /// Video sessiz oynarken sesin açılabileceğini söyler; ses açılınca küçük bir simgeye döner.
    @ViewBuilder
    private var soundIndicator: some View {
        if isCurrent, let video, !video.hasFailed {
            Button {
                toggleSound(video)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .contentTransition(.symbolEffect(.replace))
                    if isMuted {
                        Text("Sesi açmak için dokunun")
                            .transition(.opacity)
                    }
                }
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 12)
                .frame(minHeight: 34)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .modifier(GreetingGlassCapsule(reduceTransparency: reduceTransparency))
            .animation(.easeOut(duration: 0.2), value: isMuted)
            .accessibilityLabel(isMuted ? "Sesi aç" : "Sesi kapat")
            .accessibilityIdentifier("greetings.soundIndicator")
        }
    }

    private var caption: some View {
        HStack(alignment: .bottom, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                soundIndicator
                VStack(alignment: .leading, spacing: 3) {
                    Text(category)
                        .font(.subheadline.weight(.semibold))
                    Text(greeting.alt)
                        .font(.footnote)
                        .lineLimit(4)
                        .minimumScaleFactor(0.75)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(greeting.alt)
                .accessibilityValue(category)
                .accessibilityIdentifier("greetings.caption")
                .shadow(color: .black.opacity(0.65), radius: 3, y: 1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 12) {
                actionButton("Favori", icon: isFavorite ? "bookmark.fill" : "bookmark",
                             label: isFavorite ? "Favorilerden çıkar" : "Favorilere ekle",
                             action: toggleFavorite)
                .accessibilityAddTraits(isFavorite ? .isSelected : [])

                actionButton("Paylaş", icon: "square.and.arrow.up", label: "Paylaş") {
                    performFileAction(.share)
                }
                .disabled(fileActionInProgress)

                actionButton("İndir", icon: "arrow.down.to.line", label: "Fotoğraflara indir") {
                    performFileAction(.save)
                }
                .disabled(fileActionInProgress)
            }
            // Çok büyük yazıda sütun alt metni ezmesin; düğmelerin erişilebilirlik etiketi vardır.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .padding(.leading, 20)
        .padding(.trailing, 18)
        .padding(.bottom, bottomInset + 18)
        .frame(maxHeight: .infinity, alignment: .bottom)
    }

    private func actionButton(
        _ title: LocalizedStringKey, icon: String, label: LocalizedStringKey, action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 5) {
            glassButton(icon, label: label, action: action)
            Text(title)
                .font(.caption2.weight(.medium))
                .shadow(color: .black.opacity(0.65), radius: 3, y: 1)
                .accessibilityHidden(true)
        }
    }

    private func glassButton(_ icon: String, label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.title3)
                .frame(width: 48, height: 48)
                .contentShape(Circle())
        }
        .modifier(GreetingGlassCircle(reduceTransparency: reduceTransparency))
        .accessibilityLabel(Text(label))
    }

    @ViewBuilder
    private var playbackControls: some View {
        if isCurrent {
            if let video, !video.hasFailed {
                Button {
                    toggleSound(video)
                } label: {
                    Color.clear
                        .contentShape(Rectangle())
                        .overlay {
                            if let soundFeedback {
                                Image(systemName: soundFeedback ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                    .font(.title2)
                                    .padding(16)
                                    .background(.black.opacity(0.65), in: Circle())
                            }
                        }
                }
                .buttonStyle(.plain)
                .padding(.bottom, bottomInset + 44)
                .accessibilityLabel(isMuted ? "Sesi aç" : "Sesi kapat")
                .accessibilityIdentifier("greetings.sound")
            } else if video?.hasFailed == true || mediaMissing {
                VStack(spacing: 12) {
                    if video?.hasFailed == true {
                        Text("Video oynatılamadı. Bağlantınızı kontrol edip tekrar deneyin.")
                    } else if greeting.isVideo {
                        Text("Video yüklenemedi. Bağlantınızı kontrol edin.")
                    } else {
                        Text("Görsel yüklenemedi. Bağlantınızı kontrol edip tekrar deneyin.")
                    }
                    Button("Tekrar dene") {
                        if let video, video.hasFailed {
                            video.retry()
                        } else {
                            mediaRetry += 1
                        }
                    }
                    .buttonStyle(.bordered)
                }
                .multilineTextAlignment(.center)
                .padding(16)
                .background(.black.opacity(0.76), in: RoundedRectangle(cornerRadius: 20))
                .padding(.horizontal, 36)
            } else if greeting.isVideo, !autoplays, canPlayVideo || hasCachedVideo {
                glassButton("play.fill", label: "Videoyu oynat", action: startVideo)
                    .accessibilityIdentifier("greetings.play")
            }
        }
    }

    private func loadMedia(_ request: MediaRequest) async {
        guard request.loadsMedia else {
            image = nil
            mediaMissing = false
            hasCachedVideo = false
            return
        }
        guard let files else {
            mediaMissing = true
            return
        }
        mediaMissing = false
        let item = request.greeting
        async let preview = Self.loadImage(item.previewFile, from: files, online: request.online)
        if item.isVideo {
            let poster = await preview
            let cachedVideo = request.online ? nil : await files.cachedFile(item.primaryFile)
            guard !Task.isCancelled else { return }
            image = poster
            hasCachedVideo = cachedVideo != nil
            return
        }

        async let full = Self.loadImage(item.primaryFile, from: files, online: request.online)
        if let thumbnail = await preview, !Task.isCancelled, image == nil {
            image = thumbnail
        }
        let fullImage = await full
        guard !Task.isCancelled else { return }
        if let fullImage { image = fullImage }
        mediaMissing = image == nil
    }

    private nonisolated static func loadImage(
        _ file: GreetingFile, from files: GreetingFileStore, online: Bool
    ) async -> UIImage? {
        let url: URL?
        if online {
            url = try? await files.file(file)
        } else {
            url = await files.cachedFile(file)
        }
        guard !Task.isCancelled, let url else { return nil }
        return UIImage(contentsOfFile: url.path)?.preparingForDisplay()
    }
}

private struct GreetingPlaybackProgress: View {
    let player: AVPlayer
    let duration: TimeInterval

    @State private var progress = 0.0
    @State private var timeObserver: Any?

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle().fill(.white.opacity(0.3))
                Rectangle().fill(.white)
                    .frame(width: geometry.size.width * progress)
            }
        }
        .frame(height: 2)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            guard timeObserver == nil else { return }
            updateProgress(at: player.currentTime())
            timeObserver = player.addPeriodicTimeObserver(
                forInterval: CMTime(value: 3, timescale: 20), queue: .main
            ) { time in
                MainActor.assumeIsolated { updateProgress(at: time) }
            }
        }
        .onDisappear {
            guard let timeObserver else { return }
            player.removeTimeObserver(timeObserver)
            self.timeObserver = nil
        }
    }

    private func updateProgress(at time: CMTime) {
        let seconds = time.seconds
        progress = seconds.isFinite ? min(max(seconds / duration, 0), 1) : 0
    }
}

private struct GreetingGlassCircle: ViewModifier {
    let reduceTransparency: Bool

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.buttonStyle(.plain).background(Color(white: 0.18), in: Circle())
        } else {
            content.glassIconButton()
        }
    }
}
