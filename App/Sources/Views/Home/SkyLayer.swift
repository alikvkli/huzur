import SwiftUI
import VakitKit

/// Vakitler ekranında zemin ile içerik arasındaki dekoratif gökyüzü. (GK-FR-001…003)
struct SkyLayer: View {
    let phase: SkyPhase
    let appearance: AtmospherePalette.Appearance
    /// Ekran gerçekten görünüyor mu (seçili sekme, üstte sayfa yok).
    let isVisible: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    /// Hareket kapalıyken hep aynı kare çizilir. (GK-NFR-001)
    private var isStill: Bool { reduceMotion || isLowPower }
    private var isAnimating: Bool { !isStill && isVisible && scenePhase == .active }

    var body: some View {
        ZStack {
            SkyCanvas(
                style: SkyStyle.make(phase: phase, appearance: appearance),
                isAnimating: isAnimating,
                isStill: isStill
            )
            // Evre ya da görünüm değişince eski ve yeni gök birbirine karışır.
            .id("\(phase.rawValue)-\(appearance.rawValue)")
            .transition(.opacity)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 1.5), value: phase)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: appearance)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onReceive(
            NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)
                .receive(on: DispatchQueue.main)
        ) { _ in
            isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }
}

private struct SkyCanvas: View {
    let style: SkyStyle
    let isAnimating: Bool
    let isStill: Bool
    private let stars: [SkyStar]
    /// Arka planda üretilen doku katmanları; hazır olunca yumuşakça belirir.
    @State private var clouds: [CGImage] = []

    init(style: SkyStyle, isAnimating: Bool, isStill: Bool) {
        self.style = style
        self.isAnimating = isAnimating
        self.isStill = isStill
        self.stars = SkyStar.field(count: style.starCount)
    }

    var body: some View {
        ZStack {
            if let sky = style.sky {
                gradient(sky, from: 0, to: SkyStyle.skyEndY, startsOpaque: true)
            }
            if let glow = style.glow {
                gradient(glow, from: SkyStyle.glowStartY, to: 1, startsOpaque: false)
            }
            // Yıldız parıltısı ve bulut kayması yavaştır; düşük kare hızı pil için yeter.
            animated(framesPerSecond: 12, isPaused: stars.isEmpty) { graphics, size, time in
                drawStars(in: graphics, size: size, time: time)
            }
            animated(framesPerSecond: 10, isPaused: clouds.isEmpty) { graphics, size, time in
                drawClouds(in: graphics, size: size, time: time)
            }
            .opacity(clouds.isEmpty ? 0 : 1)
        }
        .task(id: style.clouds) {
            let images = await SkyCloudImages.images(for: style.clouds)
            withAnimation(.easeIn(duration: 0.6)) { clouds = images }
        }
    }

    private func animated(
        framesPerSecond: Double,
        isPaused: Bool,
        draw: @escaping (GraphicsContext, CGSize, TimeInterval) -> Void
    ) -> some View {
        TimelineView(.animation(minimumInterval: 1 / framesPerSecond, paused: !isAnimating || isPaused)) { context in
            // Süre gün içine indirgenir; büyük sayılarda konum hassasiyeti kaybolmasın.
            let time = isStill ? 0 : context.date.timeIntervalSinceReferenceDate
                .truncatingRemainder(dividingBy: 86_400)
            Canvas { graphics, size in
                draw(graphics, size, time)
            }
        }
    }

    private func gradient(_ tint: SkyTint, from start: Double, to end: Double, startsOpaque: Bool) -> some View {
        let solid = Color(skyHex: tint.color, opacity: tint.opacity)
        let clear = Color(skyHex: tint.color, opacity: 0)
        return LinearGradient(
            colors: startsOpaque ? [solid, clear] : [clear, solid],
            startPoint: UnitPoint(x: 0.5, y: start),
            endPoint: UnitPoint(x: 0.5, y: end)
        )
    }

    private func drawStars(in graphics: GraphicsContext, size: CGSize, time: TimeInterval) {
        for star in stars {
            let alpha = star.opacity(at: time) * style.starOpacity
            let center = CGPoint(x: star.x * size.width, y: star.y * size.height)
            graphics.fill(
                Path(ellipseIn: CGRect(
                    x: center.x - star.radius, y: center.y - star.radius,
                    width: star.radius * 2, height: star.radius * 2
                )),
                with: .color(Color(skyHex: SkyStyle.starColor, opacity: alpha))
            )
            // Parlak birkaç yıldıza hafif hale.
            guard star.radius > 1.1 else { continue }
            drawSoftEllipse(
                in: graphics, center: center, radiusX: star.radius * 4, radiusY: star.radius * 4,
                color: SkyStyle.starColor, opacity: alpha * 0.3
            )
        }
    }

    /// Katmanlar tek grupta çizilip toplu saydamlaştırılır; üst üste binme opaklık sınırını aşmaz.
    private func drawClouds(in graphics: GraphicsContext, size: CGSize, time: TimeInterval) {
        guard clouds.count == SkyCloudDrift.layers.count else { return }
        let band = CGRect(x: 0, y: 0, width: size.width, height: size.height * SkyStyle.cloudMaxY)
        let tile = size.width * SkyCloudDrift.tileWidth
        var faded = graphics
        faded.opacity = style.clouds.opacity
        faded.clip(to: Path(band))
        faded.drawLayer { group in
            for (drift, image) in zip(SkyCloudDrift.layers, clouds) {
                var layer = group
                layer.opacity = drift.strength
                let resolved = layer.resolve(Image(decorative: image, scale: 1))
                let origin = drift.originX(at: time) * size.width
                for copy in [origin, origin + tile] {
                    layer.draw(resolved, in: CGRect(x: copy, y: 0, width: tile, height: band.height))
                }
            }
            // Bandın altına doğru söner.
            group.blendMode = .destinationIn
            group.fill(
                Path(band),
                with: .linearGradient(
                    Gradient(colors: [.black, .clear]),
                    startPoint: CGPoint(x: 0, y: size.height * SkyStyle.cloudFadeY),
                    endPoint: CGPoint(x: 0, y: band.maxY)
                )
            )
        }
    }

    /// Kenarı olmayan elips: merkezden dışa sönen radyal geçiş.
    private func drawSoftEllipse(
        in graphics: GraphicsContext,
        center: CGPoint,
        radiusX: Double,
        radiusY: Double,
        color: UInt32,
        opacity: Double
    ) {
        var context = graphics
        context.translateBy(x: center.x, y: center.y)
        context.scaleBy(x: 1, y: radiusY / radiusX)
        context.fill(
            Path(ellipseIn: CGRect(x: -radiusX, y: -radiusX, width: radiusX * 2, height: radiusX * 2)),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: Color(skyHex: color, opacity: opacity), location: 0),
                    .init(color: Color(skyHex: color, opacity: opacity * 0.55), location: 0.5),
                    .init(color: Color(skyHex: color, opacity: 0), location: 1),
                ]),
                center: .zero,
                startRadius: 0,
                endRadius: radiusX
            )
        )
    }
}

/// Üretilen bulut dokularını evre değiştikçe yeniden hesaplamamak için saklar.
@MainActor
private enum SkyCloudImages {
    private static var cache: [SkyClouds: [CGImage]] = [:]

    static func images(for clouds: SkyClouds) async -> [CGImage] {
        if let cached = cache[clouds] { return cached }
        let images = await Task.detached(priority: .userInitiated) {
            SkyCloudDrift.layers.compactMap { drift in
                image(SkyCloudTexture(
                    width: 512, height: 308, seed: drift.seed,
                    coverage: clouds.coverage, lit: clouds.lit, shadow: clouds.shadow
                ))
            }
        }.value
        cache[clouds] = images
        return images
    }

    private nonisolated static func image(_ texture: SkyCloudTexture) -> CGImage? {
        guard let provider = CGDataProvider(data: Data(texture.pixels()) as CFData) else { return nil }
        return CGImage(
            width: texture.width, height: texture.height,
            bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: texture.width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
        )
    }
}

extension Color {
    fileprivate init(skyHex hex: UInt32, opacity: Double) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// `-skyPhase night|dawn|day|afternoon|dusk`: ekran görüntüsü için evreyi ve paleti sabitler (yalnız Debug).
enum SkyDebug {
    static let forcedPhase: SkyPhase? = {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-skyPhase"), args.indices.contains(index + 1) else { return nil }
        return SkyPhase(rawValue: args[index + 1])
        #else
        return nil
        #endif
    }()
}
