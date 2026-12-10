import Foundation
import Testing
@testable import Vakit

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
        #expect(state.nextRetryDate == nil)

        state.begin()
        #expect(state.phase == .loading)
        state.finish(cacheReady: true, isOffline: false)
        #expect(state.phase == .ready)
    }

    @Test func downloadFailureBacksOffAndSuccessfulRetryResetsState() {
        var state = RemoteBootstrapState(cacheReady: false)
        let now = Date(timeIntervalSince1970: 1_796_720_400)
        for expectedDelay in [2, 4, 8, 16, 30, 30] {
            state.begin()
            #expect(state.nextRetryDate == nil)
            state.finish(cacheReady: false, isOffline: false, now: now)
            #expect(state.phase == .serverError)
            #expect(state.retryDelay == expectedDelay)
            #expect(state.nextRetryDate == now.addingTimeInterval(TimeInterval(expectedDelay)))
        }
        state.begin()
        state.finish(cacheReady: true, isOffline: false)
        #expect(state.phase == .ready)
        #expect(state.nextRetryDate == nil)
        #expect(state.retryDelay == 0)
    }

    @Test func eachAttemptWaitsForItsOwnManifestProgress() {
        var state = RemoteBootstrapState(cacheReady: false)
        #expect(state.progress == nil)
        state.updateProgress(.init(completed: 1, total: 3))
        #expect(state.progress?.completed == 1)
        #expect(state.progress?.total == 3)
        state.finish(cacheReady: false, isOffline: true)
        state.updateProgress(.init(completed: 2, total: 3))
        #expect(state.progress == nil)
        state.begin()
        #expect(state.progress == nil)
    }
}
