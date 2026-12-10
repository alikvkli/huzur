import Testing
@testable import Huzur

struct RemoteBootstrapStateTests {
    @Test func validCacheOpensImmediately() {
        let state = RemoteBootstrapState(cacheReady: true)
        #expect(state.phase == .ready)
    }

    @Test func offlineLaunchContinuesWhenConnectivityReturns() {
        var state = RemoteBootstrapState(cacheReady: false)
        #expect(state.phase == .loading)

        state.finish(cacheReady: false, isOffline: true)
        #expect(state.phase == .waitingForNetwork)
        #expect(!state.downloadFailed)

        state.begin()
        #expect(state.phase == .loading)
        state.finish(cacheReady: true, isOffline: false)
        #expect(state.phase == .ready)
    }

    @Test func downloadFailureBacksOffAndSuccessfulRetryResetsState() {
        var state = RemoteBootstrapState(cacheReady: false)
        for expectedDelay in [2, 4, 8, 16, 30, 30] {
            state.begin()
            state.finish(cacheReady: false, isOffline: false)
            #expect(state.phase == .waitingForNetwork)
            #expect(state.downloadFailed)
            #expect(state.retryDelay == expectedDelay)
        }
        state.begin()
        state.finish(cacheReady: true, isOffline: false)
        #expect(state.phase == .ready)
        #expect(!state.downloadFailed)
        #expect(state.retryDelay == 0)
    }
}
