import AVFoundation
import Combine
import VakitKit
import SwiftUI

@MainActor
@Observable
final class GreetingVideoPool {
    @MainActor
    @Observable
    final class Slot {
        let greeting: Greeting
        let player = AVQueuePlayer()
        private let url: URL
        private var looper: AVPlayerLooper?
        private var failureObservation: AnyCancellable?
        private var playbackFailure: AnyCancellable?
        private var prerollObservation: AnyCancellable?
        private(set) var hasFailed = false

        init(greeting: Greeting, url: URL) {
            self.greeting = greeting
            self.url = url
            player.isMuted = true
            configure()
        }

        var progress: Double {
            guard case .video(_, _, let duration) = greeting.media else { return 0 }
            let elapsed = player.currentTime().seconds
            return elapsed.isFinite ? min(max(elapsed * 1000 / Double(duration), 0), 1) : 0
        }

        func play() {
            cancelPreload()
            player.currentItem?.preferredForwardBufferDuration = 0
            player.play()
        }

        func preload() {
            // KVO ve bildirimler arka plan kuyruğundan gelebilir: kapanışlardan önce ana kuyruğa geç.
            prerollObservation = player.publisher(for: \.status)
                .receive(on: DispatchQueue.main)
                .filter { $0 == .readyToPlay }
                .prefix(1)
                .sink { [weak self] _ in
                    MainActor.assumeIsolated {
                        guard let self, self.prerollObservation != nil else { return }
                        self.player.rate = 0
                        self.player.preroll(atRate: 1)
                    }
                }
        }

        func cancelPreload() {
            prerollObservation = nil
            player.cancelPendingPrerolls()
        }

        func retry() {
            configure()
            play()
        }

        func stop() {
            cancelPreload()
            player.pause()
            player.isMuted = true
        }

        private func configure() {
            failureObservation = nil
            playbackFailure = nil
            looper?.disableLooping()
            player.removeAllItems()
            hasFailed = false

            let item = AVPlayerItem(url: url)
            item.preferredForwardBufferDuration = 1
            let looper = AVPlayerLooper(player: player, templateItem: item)
            self.looper = looper

            failureObservation = player.publisher(for: \.currentItem)
                .receive(on: DispatchQueue.main)
                .map { item in
                    item?.publisher(for: \.status).eraseToAnyPublisher()
                        ?? Just(AVPlayerItem.Status.unknown).eraseToAnyPublisher()
                }
                .switchToLatest()
                .merge(with: looper.publisher(for: \.status).receive(on: DispatchQueue.main)
                    .compactMap { $0 == .failed ? AVPlayerItem.Status.failed : nil })
                .receive(on: DispatchQueue.main)
                .filter { $0 == .failed }
                .sink { [weak self] _ in
                    MainActor.assumeIsolated { self?.hasFailed = true }
                }

            playbackFailure = NotificationCenter.default.publisher(for: .AVPlayerItemFailedToPlayToEndTime)
                .receive(on: DispatchQueue.main)
                .sink { [weak self] notification in
                    MainActor.assumeIsolated {
                        guard let item = notification.object as? AVPlayerItem,
                              self?.player.currentItem === item
                        else { return }
                        self?.hasFailed = true
                    }
                }
        }
    }

    private(set) var active: Slot?
    /// Akış boyunca geçerli ses tercihi: kullanıcı sesi bir kez açarsa sonraki videolar da sesli başlar.
    private(set) var isMuted = true

    func setMuted(_ muted: Bool) {
        isMuted = muted
        active?.player.isMuted = muted
    }
    private var standby: Slot?

    func retain(active greeting: Greeting?, upcoming: Greeting?) {
        if active?.greeting != greeting {
            active?.stop()
            active = nil
        }
        if standby?.greeting != greeting, standby?.greeting != upcoming {
            standby?.stop()
            standby = nil
        }
    }

    func play(_ greeting: Greeting, url: URL) {
        if active?.greeting == greeting { return }
        active?.stop()
        active = nil
        if let standby, standby.greeting == greeting, !standby.hasFailed {
            active = standby
            self.standby = nil
        } else {
            if standby?.greeting == greeting { standby = nil }
            active = Slot(greeting: greeting, url: url)
        }
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        active?.player.isMuted = isMuted
        active?.play()
    }

    func preload(_ greeting: Greeting, url: URL) {
        guard active?.greeting != greeting, standby?.greeting != greeting else { return }
        standby?.stop()
        standby = nil
        let slot = Slot(greeting: greeting, url: url)
        standby = slot
        slot.preload()
    }

    func stop() {
        retain(active: nil, upcoming: nil)
    }
}

struct GreetingPlayerSurface: UIViewRepresentable {
    let player: AVQueuePlayer

    func makeUIView(context: Context) -> Surface {
        let surface = Surface()
        surface.playerLayer.videoGravity = .resizeAspect
        return surface
    }

    func updateUIView(_ surface: Surface, context: Context) {
        surface.playerLayer.player = player
    }

    static func dismantleUIView(_ surface: Surface, coordinator: ()) {
        surface.playerLayer.player = nil
    }

    final class Surface: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}
