import SwiftUI

/// Huzur tipografi ölçeği: vakit adları ve ayet/hadis serif, saatler hafif ve sabit genişlikli rakam. (UX-FR-005)
public enum HuzurFont {
    public static var heroLabel: Font {
        .footnote
    }

    public static var heroName: Font {
        .system(.largeTitle, design: .serif, weight: .regular)
    }

    /// Kahraman saat için temel punto. Çağıran görünümler Dynamic Type uyumu için
    /// `@ScaledMetric(relativeTo: .largeTitle) private var clockSize = HuzurFont.heroClockSize` kullanmalıdır.
    public static let heroClockSize: CGFloat = 64

    public static func heroClock(size: CGFloat = heroClockSize) -> Font {
        .system(size: size, weight: .light).monospacedDigit()
    }

    public static var remaining: Font {
        .body
    }

    public static var rowName: Font {
        .system(.body, design: .serif)
    }

    public static var rowTime: Font {
        .body.monospacedDigit()
    }

    public static var verse: Font {
        .system(.title3, design: .serif)
    }

    public static var reference: Font {
        .footnote
    }

    public static var sectionLabel: Font {
        .footnote
    }
}
