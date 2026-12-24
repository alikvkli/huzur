import SessionReplay
import SwiftUI
import UIKit

/// Oturum kaydı (spec 018). Varsayılan açıktır; kullanıcı Ayarlar'dan kapatabilir.
@MainActor
enum SessionRecording {
    private static let projectKey = "pk_NgIWC1K0iLrGUWpeWh5HRX7e"
    private static let enabledKey = "vakit.sessionReplay.userEnabled.v1"

    private static weak var window: UIWindow?
    private static var isRunning = false
    private static var lastScreen: String?

    /// Kullanıcı seçim yapmadıysa kullanım istatistiği ayarını izler: istatistiği kapatmış kişi kaydedilmez.
    static var isEnabled: Bool {
        get { AppRemote.groupDefaults.object(forKey: enabledKey) as? Bool ?? AppRemote.metricsEnabled }
        set {
            AppRemote.groupDefaults.set(newValue, forKey: enabledKey)
            refresh()
        }
    }

    static func attach(to window: UIWindow) {
        guard window !== self.window else { return }
        stop()
        self.window = window
        refresh()
    }

    /// Ayarı ve ağ koşulunu uygular. Düşük Veri ve Düşük Güç modunda kayıt yapılmaz.
    static func refresh() {
        guard isEnabled, !isTesting, !AppRemote.isResourceConstrained, let window else {
            stop()
            return
        }
        guard !isRunning else { return }
        isRunning = true
        SessionReplay.start(projectKey: projectKey, window: window)
        if let lastScreen { SessionReplay.screen(lastScreen) }
    }

    /// SwiftUI ekranlarının sabit adı; içine şehir ya da kullanıcı metni konmaz.
    static func screen(_ name: String) {
        lastScreen = name
        SessionReplay.screen(name)
    }

    /// Kaydı durdurur ve henüz gönderilmemiş veriyi siler.
    private static func stop() {
        guard isRunning else { return }
        isRunning = false
        SessionReplay.stop()
    }

    private static var isTesting: Bool {
        #if DEBUG
        UITestSupport.isActive || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        #else
        false
        #endif
    }
}

/// Kaydı, içinde bulunduğu pencereye bağlar.
struct SessionRecordingAnchor: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView { AnchorView() }
    func updateUIView(_ uiView: UIView, context: Context) {}

    private final class AnchorView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if let window { SessionRecording.attach(to: window) }
        }
    }
}

private struct ReplayMask: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        SessionReplay.block(view)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}

extension View {
    /// Bu öğenin alanını oturum kaydında örter. Ekrandaki görünümü ve dokunmayı değiştirmez.
    /// SDK SwiftUI metinlerini okuyamaz; şehir ve ibadet verisi yazan her küçük öğe bununla işaretlenir.
    func replayMasked() -> some View {
        overlay { ReplayMask().accessibilityHidden(true) }
    }

    /// Ekran göründüğünde kayda sabit bir ad yazar.
    func replayScreen(_ name: String) -> some View {
        onAppear { SessionRecording.screen(name) }
    }
}
