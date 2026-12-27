import SwiftUI
import Testing
import UIKit
@testable import SessionReplay
@testable import Vakit

@MainActor
@Suite(.serialized)
struct SessionRecordingTests {
    @Test func maskCoversSwiftUIElement() async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(
            rootView: Color.white.frame(width: 120, height: 40).replayMasked()
        )
        window.isHidden = false
        defer { window.isHidden = true }
        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(200))

        let masks = try #require(SessionReplay.reader.privateRects(in: window))
        #expect(masks.contains { abs($0.width - 120) < 1 && abs($0.height - 40) < 1 }, "\(masks)")
        // Yalnızca işaretli öğe örtülür, ekranın tamamı değil.
        #expect(masks.allSatisfy { $0.width <= 121 && $0.height <= 41 })
    }

    /// Araç çubuğu ve liste satırları ayrı UIKit katmanlarında çizilir; maske orada da metni kapatmalıdır.
    @Test func capturedFrameHidesToolbarAndListText() async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let secret = Text(verbatim: "█████").foregroundStyle(Color(red: 1, green: 0, blue: 0))
        window.rootViewController = UIHostingController(rootView: NavigationStack {
            List { LabeledContent("Şehir") { secret.replayMasked() } }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {} label: { secret.replayMasked().padding(.horizontal, 12) }.buttonStyle(.plain)
                    }
                }
        })
        window.isHidden = false
        defer { window.isHidden = true }
        try await Task.sleep(for: .seconds(1))

        let (data, _) = try #require(SessionReplay.reader.captureVisual(window))
        #expect(redPixels(in: data) == 0)
        // Maskesiz aynı ekranda kırmızı görünür; ölçüm boşa çalışmıyor.
        let plain = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
        }
        #expect(redPixels(in: try #require(plain.jpegData(compressionQuality: 0.9))) > 100)
    }

    private func redPixels(in data: Data) -> Int {
        guard let image = UIImage(data: data)?.cgImage else { return -1 }
        let width = image.width, height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return -1 }
        return stride(from: 0, to: bytes.count, by: 4).count { bytes[$0] > 180 && bytes[$0 + 1] < 90 && bytes[$0 + 2] < 90 }
    }

    @Test func defaultFollowsUsageStatisticsUntilUserChooses() {
        let defaults = AppRemote.groupDefaults
        let keys = ["vakit.sessionReplay.userEnabled.v1", "vakit.metrics.userEnabled.v1"]
        let saved = keys.map { defaults.object(forKey: $0) }
        defer { for (key, value) in zip(keys, saved) { defaults.set(value, forKey: key) } }
        keys.forEach { defaults.removeObject(forKey: $0) }

        #expect(SessionRecording.isEnabled)
        AppRemote.metricsEnabled = false
        #expect(!SessionRecording.isEnabled)
        SessionRecording.isEnabled = true
        #expect(SessionRecording.isEnabled)
        AppRemote.metricsEnabled = true
        SessionRecording.isEnabled = false
        #expect(!SessionRecording.isEnabled)
    }

    @Test func recordingDoesNotStartInTests() {
        SessionRecording.refresh()
        #expect(SessionReplay.sessionId == nil)
    }

    @Test func shouldRecordDecisionTable() {
        for enabled in [false, true] {
            for testing in [false, true] {
                for constrained in [false, true] {
                    for suspended in [false, true] {
                        let expected = enabled && !testing && !constrained && !suspended
                        #expect(
                            SessionRecording.shouldRecord(
                                isEnabled: enabled,
                                isTesting: testing,
                                isConstrained: constrained,
                                isSuspended: suspended
                            ) == expected
                        )
                    }
                }
            }
        }
    }

    @Test func nestedSuspensionHoldsUntilLastEnds() throws {
        let defaults = AppRemote.groupDefaults
        let enabledKey = "vakit.sessionReplay.userEnabled.v1"
        let savedEnabled = defaults.object(forKey: enabledKey)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let mainWindow = scene.windows.first
        let tempWindow = UIWindow(windowScene: scene)
        defer {
            while SessionRecording.suspensionCount > 0 {
                SessionRecording.endSuspension()
            }
            defaults.set(savedEnabled, forKey: enabledKey)
            if let mainWindow { SessionRecording.attach(to: mainWindow) }
            tempWindow.isHidden = true
        }

        #expect(SessionRecording.suspensionCount == 0)
        #expect(!SessionRecording.isSuspended)

        SessionRecording.beginSuspension()
        #expect(SessionRecording.suspensionCount == 1)
        #expect(SessionRecording.isSuspended)

        SessionRecording.beginSuspension()
        #expect(SessionRecording.suspensionCount == 2)
        #expect(SessionRecording.isSuspended)

        // Askı sürerken refresh, attach ve isEnabled kaydı başlatmaz.
        SessionRecording.isEnabled = true
        SessionRecording.attach(to: tempWindow)
        SessionRecording.refresh()
        #expect(SessionRecording.isSuspended)
        #expect(SessionRecording.suspensionCount == 2)
        #expect(SessionReplay.sessionId == nil)

        SessionRecording.endSuspension()
        #expect(SessionRecording.suspensionCount == 1)
        #expect(SessionRecording.isSuspended)

        SessionRecording.endSuspension()
        #expect(SessionRecording.suspensionCount == 0)
        #expect(!SessionRecording.isSuspended)
    }

    @Test func unmatchedEndSuspensionDoesNotGoNegative() {
        defer {
            while SessionRecording.suspensionCount > 0 {
                SessionRecording.endSuspension()
            }
        }

        #expect(SessionRecording.suspensionCount == 0)
        SessionRecording.endSuspension()
        SessionRecording.endSuspension()
        #expect(SessionRecording.suspensionCount == 0)
        #expect(!SessionRecording.isSuspended)

        // Sayaç negatife düşmediği için tek begin hemen askıya alır.
        SessionRecording.beginSuspension()
        #expect(SessionRecording.suspensionCount == 1)
        #expect(SessionRecording.isSuspended)

        SessionRecording.endSuspension()
        SessionRecording.endSuspension()
        #expect(SessionRecording.suspensionCount == 0)
        #expect(!SessionRecording.isSuspended)
    }

    @Test func replaySuspendedViewInWindowUpdatesCount() async throws {
        struct HostView: View {
            var showNested = false
            var body: some View {
                VStack {
                    Color.clear.frame(width: 40, height: 40)
                    if showNested {
                        Color.clear.frame(width: 20, height: 20).replaySuspended()
                    }
                }
                .replaySuspended()
            }
        }

        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let hosting = UIHostingController(rootView: HostView())
        defer {
            window.rootViewController = nil
            window.isHidden = true
            while SessionRecording.suspensionCount > 0 {
                SessionRecording.endSuspension()
            }
        }

        #expect(SessionRecording.suspensionCount == 0)
        window.rootViewController = hosting
        window.isHidden = false
        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(150))

        #expect(SessionRecording.suspensionCount == 1)
        #expect(SessionRecording.isSuspended)

        hosting.rootView = HostView(showNested: true)
        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(150))
        #expect(SessionRecording.suspensionCount == 2)

        hosting.rootView = HostView(showNested: false)
        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(150))
        #expect(SessionRecording.suspensionCount == 1)

        window.rootViewController = nil
        try await Task.sleep(for: .milliseconds(150))
        #expect(SessionRecording.suspensionCount == 0)
        #expect(!SessionRecording.isSuspended)
    }

    @Test func screenNameNotStoredDuringSuspension() {
        let previousScreen = SessionRecording.lastScreen
        defer {
            while SessionRecording.suspensionCount > 0 {
                SessionRecording.endSuspension()
            }
            if let previousScreen {
                SessionRecording.screen(previousScreen)
            }
        }

        SessionRecording.screen("/home")
        #expect(SessionRecording.lastScreen == "/home")

        SessionRecording.beginSuspension()
        SessionRecording.screen("/fasting")
        SessionRecording.screen("/fasting/debt")
        #expect(SessionRecording.lastScreen == "/home")
        #expect(SessionReplay.sessionId == nil)

        SessionRecording.endSuspension()
        #expect(SessionRecording.lastScreen == "/home")
    }
}
