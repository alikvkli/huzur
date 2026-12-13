import Foundation

/// Vakitler ekranındaki gökyüzü katmanının evresi. (GK-FR-002)
public enum SkyPhase: String, CaseIterable, Sendable {
    case night, dawn, day, afternoon, dusk

    /// İçinde bulunulan vakitten evre (`nil` → gece).
    public init(currentPrayer: Prayer?) {
        switch currentPrayer ?? .yatsi {
        case .imsak: self = .dawn
        case .gunes, .ogle: self = .day
        case .ikindi: self = .afternoon
        case .aksam: self = .dusk
        case .yatsi: self = .night
        }
    }

    /// Evreyi temsil eden vakit (DEBUG evre zorlamasında palet için).
    public var representativePrayer: Prayer {
        switch self {
        case .night: .yatsi
        case .dawn: .imsak
        case .day: .ogle
        case .afternoon: .ikindi
        case .dusk: .aksam
        }
    }
}

/// Sabit tohumlu SplitMix64; yerleşim her açılışta aynı kalır. (GK-NFR-002)
struct SkyRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func value(in range: ClosedRange<Double>) -> Double {
        let unit = Double(next() >> 11) * 0x1.0p-53
        return range.lowerBound + unit * (range.upperBound - range.lowerBound)
    }
}

/// Ekrana oranlı (`0...1`) konumlu tek yıldız.
public struct SkyStar: Sendable, Equatable {
    public let x: Double
    public let y: Double
    /// Nokta cinsinden yarıçap.
    public let radius: Double
    public let brightness: Double
    /// Parıldamıyorsa `nil`; aksi hâlde saniye cinsinden süre.
    public let twinklePeriod: Double?
    public let twinkleOffset: Double

    /// `time` anındaki opaklık (`0...brightness`).
    public func opacity(at time: TimeInterval) -> Double {
        guard let twinklePeriod else { return brightness }
        let wave = 0.5 + 0.5 * sin(2 * .pi * (time / twinklePeriod) + twinkleOffset)
        return brightness * (1 - 0.6 * wave)
    }

    /// İlk `n` yıldız her `count` için aynıdır.
    public static func field(count: Int, seed: UInt64 = 208) -> [SkyStar] {
        var random = SkyRandom(seed: seed)
        return (0..<max(0, count)).map { _ in
            let x = random.value(in: 0...1)
            // Kare alma yıldızları üste yığar; ufka doğru seyrelir.
            let height = random.value(in: 0...1)
            let y = 0.8 * pow(height, 1.4)
            let size = random.value(in: 0...1)
            let radius = 0.5 + 1.0 * size * size * size
            let brightness = random.value(in: 0.35...1)
            let twinkles = random.value(in: 0...1) < 0.3
            let period = random.value(in: 3...7)
            let offset = random.value(in: 0...(2 * .pi))
            return SkyStar(
                x: x, y: y, radius: radius, brightness: brightness,
                twinklePeriod: twinkles ? period : nil, twinkleOffset: offset
            )
        }
    }
}

/// Bulut katmanının renkleri, yoğunluğu ve miktarı.
public struct SkyClouds: Sendable, Hashable {
    public let lit: UInt32
    public let shadow: UInt32
    /// İki doku katmanı birlikte çizildikten sonra uygulanan en yüksek opaklık.
    public let opacity: Double
    public let coverage: Double

    public init(lit: UInt32, shadow: UInt32, opacity: Double, coverage: Double) {
        self.lit = lit
        self.shadow = shadow
        self.opacity = opacity
        self.coverage = coverage
    }
}

/// Aynı bulut dokusunu farklı hız ve konumda çizen derinlik katmanı.
public struct SkyCloudDrift: Sendable, Equatable {
    public let seed: UInt64
    /// Başlangıç konumu (ekran genişliği cinsinden).
    public let offset: Double
    /// Saniyede ekran genişliği cinsinden kayma.
    public let speed: Double
    /// Katman içi saydamlık.
    public let strength: Double

    /// Doku genişliği, ekran genişliği cinsinden.
    public static let tileWidth = 2.0

    /// Arkadan öne; öndeki daha hızlı kayar.
    public static let layers = [
        SkyCloudDrift(seed: 21, offset: 0.9, speed: 0.003, strength: 0.65),
        SkyCloudDrift(seed: 7, offset: 0, speed: 0.007, strength: 1),
    ]

    /// Sol kopyanın kenarı (`-tileWidth..<0`); sağına ikinci kopya gelince ekran kapanır.
    public func originX(at time: TimeInterval) -> Double {
        var position = (offset + speed * time).truncatingRemainder(dividingBy: Self.tileWidth)
        if position < 0 { position += Self.tileWidth }
        return position - Self.tileWidth
    }
}

/// Renk ve en yüksek opaklık.
public struct SkyTint: Sendable, Equatable {
    public let color: UInt32
    public let opacity: Double

    public init(_ color: UInt32, _ opacity: Double) {
        self.color = color
        self.opacity = opacity
    }
}

/// Bir evre ve görünüm için katman parametreleri. Opaklıklar metin kontrastını koruyacak sınırdadır. (GK-NFR-003)
public struct SkyStyle: Sendable, Equatable {
    /// Gök rengi: tepede en yoğun, `skyEndY`'de biter.
    public let sky: SkyTint?
    /// Ufuk ışıması: `glowStartY`'de başlar, altta en yoğun.
    public let glow: SkyTint?
    public let clouds: SkyClouds
    public let starCount: Int
    public let starOpacity: Double

    public static let starColor: UInt32 = 0xE8EEFF
    public static let skyEndY = 0.6
    public static let glowStartY = 0.6
    /// Bulut bandının alt sınırı; bu yüksekliğin altında bulut görünmez.
    public static let cloudMaxY = 0.55
    /// Bu yüksekliğe kadar bulut tam yoğun, sonra `cloudMaxY`'ye doğru söner.
    public static let cloudFadeY = 0.3

    public static func cloudEnvelope(atY y: Double) -> Double {
        min(1, max(0, (cloudMaxY - y) / (cloudMaxY - cloudFadeY)))
    }

    public static func make(phase: SkyPhase, appearance: AtmospherePalette.Appearance) -> SkyStyle {
        let light = appearance == .light
        switch phase {
        case .night:
            return SkyStyle(
                sky: SkyTint(0x0B1A3A, 0.35), glow: nil,
                clouds: SkyClouds(lit: 0x566488, shadow: 0x27304C, opacity: 0.68, coverage: 0.4),
                starCount: 110, starOpacity: 0.85
            )
        case .dawn:
            return SkyStyle(
                sky: nil, glow: SkyTint(0x8E3F48, 0.55),
                clouds: SkyClouds(lit: 0x69526D, shadow: 0x3C3456, opacity: 0.75, coverage: 0.4),
                starCount: 45, starOpacity: 0.4
            )
        case .day:
            return SkyStyle(
                sky: light ? SkyTint(0x7FB2E4, 0.5) : SkyTint(0x23496F, 0.45), glow: nil,
                clouds: light
                    ? SkyClouds(lit: 0xFFFFFF, shadow: 0xD5E0EA, opacity: 0.95, coverage: 0.5)
                    : SkyClouds(lit: 0x4A5766, shadow: 0x2A3844, opacity: 0.75, coverage: 0.5),
                starCount: 0, starOpacity: 0
            )
        case .afternoon:
            return SkyStyle(
                sky: light ? SkyTint(0xF2B875, 0.22) : SkyTint(0x5C3A1C, 0.3), glow: nil,
                clouds: light
                    ? SkyClouds(lit: 0xFFFBF2, shadow: 0xF0D9B8, opacity: 0.9, coverage: 0.48)
                    : SkyClouds(lit: 0x67523C, shadow: 0x3E301F, opacity: 0.75, coverage: 0.48),
                starCount: 0, starOpacity: 0
            )
        case .dusk:
            return SkyStyle(
                sky: SkyTint(0x201840, 0.4), glow: SkyTint(0x80340A, 0.75),
                clouds: SkyClouds(lit: 0x7E4C49, shadow: 0x3C2444, opacity: 0.75, coverage: 0.45),
                starCount: 35, starOpacity: 0.55
            )
        }
    }

    /// `y` (`0` tepe, `1` alt) yüksekliğinde zemine binen katmanların en yoğun hâlinin sonucu.
    public func peakBackground(atY y: Double, palette: AtmospherePalette) -> UInt32 {
        var color = Self.mix(palette.bottom, over: palette.top, opacity: y)
        if let sky, y < Self.skyEndY {
            color = Self.mix(sky.color, over: color, opacity: sky.opacity * (1 - y / Self.skyEndY))
        }
        if let glow, y > Self.glowStartY {
            let progress = (y - Self.glowStartY) / (1 - Self.glowStartY)
            color = Self.mix(glow.color, over: color, opacity: glow.opacity * progress)
        }
        // `lit` dokunun en parlak rengidir; gölgeli pikseller ondan koyudur.
        color = Self.mix(clouds.lit, over: color, opacity: clouds.opacity * Self.cloudEnvelope(atY: y))
        return color
    }

    static func mix(_ foreground: UInt32, over background: UInt32, opacity: Double) -> UInt32 {
        let alpha = min(1, max(0, opacity))
        return [16, 8, 0].reduce(into: UInt32(0)) { result, shift in
            let front = Double((foreground >> shift) & 0xFF)
            let back = Double((background >> shift) & 0xFF)
            result |= UInt32((alpha * front + (1 - alpha) * back).rounded()) << shift
        }
    }
}
