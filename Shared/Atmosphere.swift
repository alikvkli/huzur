import VakitKit
import SwiftUI

/// Vakte göre sakin iki duraklı zemin geçişi ve mürekkep renkleri. (UX-FR-001, UX-NFR-001)
public struct Atmosphere: Sendable, Equatable {
    public let top: Color
    public let bottom: Color
    public let ink: Color
    public let accent: Color
    /// İbadet bölümlerinin zemini.
    public let panel: Color
    /// Silme ve çıkarma eylemlerinin metni.
    public let destructive: Color
    private let onAccentColor: Color

    public init(palette: AtmospherePalette) {
        self.top = Color(hex: palette.top)
        self.bottom = Color(hex: palette.bottom)
        self.ink = Color(hex: palette.ink)
        self.accent = Color(hex: palette.accent)
        self.onAccentColor = Color(hex: palette.onAccent)
        self.destructive = Color(hex: palette.destructive)
        self.panel = Color(hex: palette.panel.hex).opacity(palette.panel.opacity)
    }

    public init(
        top: Color,
        bottom: Color,
        ink: Color,
        accent: Color,
        onAccent: Color
    ) {
        self.top = top
        self.bottom = bottom
        self.ink = ink
        self.accent = accent
        self.onAccentColor = onAccent
        self.destructive = .red
        self.panel = ink.opacity(0.06)
    }

    public var inkSecondary: Color {
        ink.opacity(AtmospherePalette.inkSecondaryOpacity)
    }

    public var separator: Color {
        ink.opacity(AtmospherePalette.separatorOpacity)
    }

    public var background: LinearGradient {
        LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
    }

    /// Vurgu zeminli birincil eylem düğmesi üzerinde okunaklı metin rengi (#1A1A1A veya beyaz).
    public var onAccent: Color {
        onAccentColor
    }

    /// Onboarding ekranları sabit olarak imsak atmosferini kullanır.
    public static let onboarding = Atmosphere(palette: .onboarding)

    /// Verilen vakit ve renk şeması için atmosfer döner (`nil` vakit → yatsı).
    public static func forPrayer(_ prayer: Prayer?, colorScheme: ColorScheme) -> Atmosphere {
        let appearance: AtmospherePalette.Appearance = (colorScheme == .dark) ? .dark : .light
        return Atmosphere(palette: AtmospherePalette.forPrayer(prayer, appearance: appearance))
    }

    #if DEBUG
    /// WCAG 2.1 göreli parlaklık tabanlı kontrast oranı kontrol yardımcısı (24-bit sRGB hex).
    public static func contrastRatio(_ firstHex: UInt32, _ secondHex: UInt32) -> Double {
        AtmospherePalette.contrastRatio(firstHex, secondHex)
    }

    /// WCAG 2.1 göreli parlaklık tabanlı kontrast oranı kontrol yardımcısı (`Color`).
    public static func contrastRatio(_ first: Color, _ second: Color) -> Double {
        let env = EnvironmentValues()
        let r1 = first.resolve(in: env)
        let r2 = second.resolve(in: env)
        let l1 = AtmospherePalette.relativeLuminance(
            red: Double(r1.red),
            green: Double(r1.green),
            blue: Double(r1.blue)
        )
        let l2 = AtmospherePalette.relativeLuminance(
            red: Double(r2.red),
            green: Double(r2.green),
            blue: Double(r2.blue)
        )
        return AtmospherePalette.contrastRatio(luminance1: l1, luminance2: l2)
    }
    #endif
}

extension Color {
    fileprivate init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1.0)
    }
}

extension View {
    /// Görünümün arkasına güvenli alanı da kaplayan vakit atmosferi zemini yerleştirir.
    public func atmosphereBackground(_ a: Atmosphere) -> some View {
        background {
            a.background.ignoresSafeArea()
        }
    }
}
