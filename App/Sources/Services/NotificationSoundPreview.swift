import AVFoundation
import Foundation
import Observation
import VakitKit

@MainActor
@Observable
final class NotificationSoundPreview {
    private(set) var playing: NotificationSound?

    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var stopTask: Task<Void, Never>?
    @ObservationIgnored private var previousSession: (AVAudioSession.Category, AVAudioSession.Mode, AVAudioSession.CategoryOptions)?

    // iOS 18+ fabrika varsayılanı Rebound. AVAudioPlayer ile bu örnek anında durdurulabilir.
    private static let systemSoundURL = URL(filePath: "/System/Library/PrivateFrameworks/ToneLibrary.framework/AlertTones/EncoreInfinitum/Rebound-EncoreInfinitum.caf")

    func play(_ sound: NotificationSound) {
        stop()
        let url: URL? = switch sound {
        case .adhan: AppRemote.adhanStore.currentURL()
        case .system: Self.systemSoundURL
        case .silent: nil
        }
        guard let url, let preview = try? AVAudioPlayer(contentsOf: url) else { return }

        let session = AVAudioSession.sharedInstance()
        let previous = (session.category, session.mode, session.categoryOptions)
        do {
            try session.setCategory(.playback, mode: .default, options: .mixWithOthers)
            previousSession = previous
            try session.setActive(true)
        } catch {
            stop()
            return
        }

        player = preview
        guard preview.play() else {
            stop()
            return
        }
        playing = sound
        let duration = min(preview.duration, 5)
        stopTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled else { return }
            self?.stop()
        }
    }

    func stop() {
        stopTask?.cancel()
        stopTask = nil
        player?.stop()
        player = nil
        playing = nil

        if let (category, mode, options) = previousSession {
            previousSession = nil
            let session = AVAudioSession.sharedInstance()
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            try? session.setCategory(category, mode: mode, options: options)
        }
    }
}
