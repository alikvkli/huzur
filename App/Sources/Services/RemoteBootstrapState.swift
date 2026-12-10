import Foundation
import HuzurKit

struct RemoteBootstrapState {
    enum Phase: Equatable {
        case ready
        case waitingForNetwork
        case loading
        case serverError
    }

    private(set) var phase: Phase
    private(set) var progress: RemoteConfigClient.BundleProgress?
    private(set) var nextRetryDate: Date?
    private(set) var retryDelay = 0

    init(cacheReady: Bool) {
        phase = cacheReady ? .ready : .loading
    }

    mutating func begin() {
        phase = .loading
        progress = nil
        nextRetryDate = nil
    }

    mutating func updateProgress(_ progress: RemoteConfigClient.BundleProgress) {
        if phase == .loading {
            self.progress = progress
        }
    }

    mutating func finish(cacheReady: Bool, isOffline: Bool, now: Date = .now) {
        progress = nil
        if !cacheReady && !isOffline {
            phase = .serverError
            retryDelay = min(max(2, retryDelay * 2), 30)
            nextRetryDate = now.addingTimeInterval(TimeInterval(retryDelay))
        } else {
            phase = cacheReady ? .ready : .waitingForNetwork
            retryDelay = 0
            nextRetryDate = nil
        }
    }
}
