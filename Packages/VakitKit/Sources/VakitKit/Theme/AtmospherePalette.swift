import Foundation

/// SwiftUI'den bağımsız vakit atmosferi renk verisi ve WCAG kontrast hesaplayıcısı. (UX-FR-001, UX-NFR-001)
public struct AtmospherePalette: Sendable, Hashable {
    public enum Appearance: String, CaseIterable, Sendable {
        case light
        case dark
    }

    public static let darkOnAccentHex: UInt32 = 0x1A1A1A
    public static let lightOnAccentHex: UInt32 = 0xFFFFFF
    public static let inkSecondaryOpacity: Double = 0.72
    public static let separatorOpacity: Double = 0.12

    public let top: UInt32
    public let bottom: UInt32
    public let ink: UInt32
    public let accent: UInt32

    public init(top: UInt32, bottom: UInt32, ink: UInt32, accent: UInt32) {
        self.top = top
        self.bottom = bottom
        self.ink = ink
        self.accent = accent
    }

    /// Vurgu rengi üzerindeki birincil düğme metni: göreli parlaklığa göre koyu (#1A1A1A) veya beyaz (#FFFFFF).
    public var onAccent: UInt32 {
        let darkContrast = Self.contrastRatio(accent, Self.darkOnAccentHex)
        let lightContrast = Self.contrastRatio(accent, Self.lightOnAccentHex)
        return darkContrast >= lightContrast ? Self.darkOnAccentHex : Self.lightOnAccentHex
    }

    /// İbadet bölümlerinin yarı saydam zemini: beyaz ya da siyah ve opaklığı.
    /// Akşam gibi orta koyulukta zeminde beyaz katman metin kontrastını düşürür; orada koyulaştırılır.
    public var panel: (hex: UInt32, opacity: Double) {
        if Self.relativeLuminance(of: ink) < 0.5 { return (0xFFFFFF, 0.8) }
        return Self.relativeLuminance(of: bottom) > 0.04 ? (0x000000, 0.18) : (0xFFFFFF, 0.06)
    }

    /// Yumuşak düğmenin vurgu dolgusu; üstündeki metin mürekkep rengidir.
    public static let softFillOpacity = 0.16

    /// Silme ve çıkarma eylemlerinin metni; sistem kırmızısı sıcak zeminlerde okunmaz.
    public var destructive: UInt32 {
        Self.relativeLuminance(of: ink) > 0.5 ? 0xFFB4AB : 0xA3211B
    }

    /// Kıble "buldunuz" yeşili. Vaktin vurgu renginden bağımsızdır: hizalanma her vakitte aynı okunur. (K-FR-021)
    public static func alignedHex(appearance: Appearance) -> UInt32 {
        appearance == .light ? 0x12602F : 0x6BE39A
    }

    /// `alignedHex` dolgusu üzerindeki simge rengi.
    public static func onAlignedHex(appearance: Appearance) -> UInt32 {
        appearance == .light ? 0xFFFFFF : 0x0F2417
    }

    /// Onboarding ekranları sabit olarak imsak atmosferini kullanır.
    public static let onboarding = AtmospherePalette(
        top: 0x232B4A,
        bottom: 0x4A4468,
        ink: 0xF3F0EA,
        accent: 0xE8C27A
    )

    /// Verilen vakit ve görünüm modu için palet döner (`nil` vakit → yatsı).
    public static func forPrayer(_ prayer: Prayer?, appearance: Appearance) -> AtmospherePalette {
        switch prayer ?? .yatsi {
        case .imsak:
            Self.onboarding
        case .gunes:
            switch appearance {
            case .light:
                AtmospherePalette(top: 0xF6EBDD, bottom: 0xEBD6BE, ink: 0x2A2420, accent: 0xB5562E)
            case .dark:
                AtmospherePalette(top: 0x2A231D, bottom: 0x3A2E24, ink: 0xF2E8DC, accent: 0xE39A6E)
            }
        case .ogle:
            switch appearance {
            case .light:
                AtmospherePalette(top: 0xEEF2F0, bottom: 0xD9E4E2, ink: 0x1D2A2A, accent: 0x1F6B5C)
            case .dark:
                AtmospherePalette(top: 0x16201F, bottom: 0x22302E, ink: 0xE6EEEC, accent: 0x6FC1AA)
            }
        case .ikindi:
            switch appearance {
            case .light:
                AtmospherePalette(top: 0xF3E6D0, bottom: 0xE3C9A0, ink: 0x2E2417, accent: 0x9A5B13)
            case .dark:
                AtmospherePalette(top: 0x2A2116, bottom: 0x3B2D1B, ink: 0xF2E6D2, accent: 0xE0A85A)
            }
        case .aksam:
            AtmospherePalette(top: 0x3A2638, bottom: 0x7A3E3A, ink: 0xF7EDE6, accent: 0xF0B27A)
        case .yatsi:
            AtmospherePalette(top: 0x0E1424, bottom: 0x1C2540, ink: 0xE9ECF4, accent: 0x9FB4E8)
        }
    }

    // MARK: - WCAG 2.1 Göreli Parlaklık ve Kontrast

    /// 24-bit sRGB (`0xRRGGBB`) renginin WCAG 2.1 göreli parlaklığını (`0...1`) hesaplar.
    public static func relativeLuminance(of hex: UInt32) -> Double {
        let (r, g, b) = normalizedSRGB(of: hex)
        return relativeLuminance(red: r, green: g, blue: b)
    }

    /// İki 24-bit sRGB rengi arasındaki WCAG kontrast oranını (`1...21`) hesaplar.
    public static func contrastRatio(_ firstHex: UInt32, _ secondHex: UInt32) -> Double {
        let l1 = relativeLuminance(of: firstHex)
        let l2 = relativeLuminance(of: secondHex)
        return contrastRatio(luminance1: l1, luminance2: l2)
    }

    /// Opaklıklı bir ön plan renginin arka plan üzerine sRGB alfa harmanlaması sonrası kontrast oranını hesaplar.
    public static func blendedContrastRatio(
        foreground: UInt32,
        opacity: Double,
        over background: UInt32
    ) -> Double {
        let clampedAlpha = min(1.0, max(0.0, opacity))
        let (fr, fg, fb) = normalizedSRGB(of: foreground)
        let (br, bg, bb) = normalizedSRGB(of: background)

        let blendedR = clampedAlpha * fr + (1.0 - clampedAlpha) * br
        let blendedG = clampedAlpha * fg + (1.0 - clampedAlpha) * bg
        let blendedB = clampedAlpha * fb + (1.0 - clampedAlpha) * bb

        let blendedLuminance = relativeLuminance(red: blendedR, green: blendedG, blue: blendedB)
        let backgroundLuminance = relativeLuminance(red: br, green: bg, blue: bb)
        return contrastRatio(luminance1: blendedLuminance, luminance2: backgroundLuminance)
    }

    public static func contrastRatio(luminance1: Double, luminance2: Double) -> Double {
        let lighter = max(luminance1, luminance2)
        let darker = min(luminance1, luminance2)
        return (lighter + 0.05) / (darker + 0.05)
    }

    public static func relativeLuminance(red: Double, green: Double, blue: Double) -> Double {
        0.2126 * linearizeSRGB(red) + 0.7152 * linearizeSRGB(green) + 0.0722 * linearizeSRGB(blue)
    }

    private static func normalizedSRGB(of hex: UInt32) -> (Double, Double, Double) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        return (r, g, b)
    }

    private static func linearizeSRGB(_ channel: Double) -> Double {
        let c = min(1.0, max(0.0, channel))
        if c <= 0.04045 {
            return c / 12.92
        }
        return pow((c + 0.055) / 1.055, 2.4)
    }
}
