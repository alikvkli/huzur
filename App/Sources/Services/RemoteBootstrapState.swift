struct RemoteBootstrapState {
    enum Phase: Equatable {
        case ready
        case waitingForNetwork
        case loading
    }

    private(set) var phase: Phase
    private(set) var downloadFailed = false
    private(set) var retryDelay = 0

    init(cacheReady: Bool) {
        phase = cacheReady ? .ready : .loading
    }

    mutating func begin() {
        phase = .loading
    }

    mutating func finish(cacheReady: Bool, isOffline: Bool) {
        if cacheReady {
            phase = .ready
            downloadFailed = false
            retryDelay = 0
        } else {
            phase = .waitingForNetwork
            downloadFailed = !isOffline
            retryDelay = isOffline ? 0 : min(max(2, retryDelay * 2), 30)
        }
    }
}
