import SwiftUI

/// Ayarlar satır simgesi: dolu renkli kare içinde beyaz sembol (iOS Ayarlar dili).
struct SettingsIcon: View {
    let symbol: Image
    let color: Color

    @ScaledMetric(relativeTo: .body) private var scaledSide: CGFloat = 29

    /// Erişilebilirlik boyutlarında kutucuk büyür, ama satırı ele geçirmez.
    private var side: CGFloat { min(scaledSide, 44) }

    var body: some View {
        RoundedRectangle(cornerRadius: side * 7 / 29, style: .continuous)
            .fill(color)
            .frame(width: side, height: side)
            .overlay {
                symbol
                    .font(.system(size: side * 0.52, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }
}

/// Ayarlar kök ekranı satırı: simge, başlık ve sağda ikincil özet.
struct SettingsRow: View {
    let title: String
    private let symbol: Image
    let color: Color
    let value: String
    let masksValue: Bool

    init(title: String, systemImage: String, color: Color, value: String = "", masksValue: Bool = false) {
        self.init(title: title, symbol: Image(systemName: systemImage), color: color, value: value, masksValue: masksValue)
    }

    /// Asset kataloğundaki özel semboller için (ör. tesbih).
    init(title: String, image: String, color: Color, value: String = "", masksValue: Bool = false) {
        self.init(title: title, symbol: Image(image), color: color, value: value, masksValue: masksValue)
    }

    private init(title: String, symbol: Image, color: Color, value: String, masksValue: Bool) {
        self.title = title
        self.symbol = symbol
        self.color = color
        self.value = value
        self.masksValue = masksValue
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                // Büyük yazıda Label metni simgenin altına akıtır; sütunlar ayrı tutulur.
                HStack(alignment: .top, spacing: 12) {
                    icon
                    VStack(alignment: .leading, spacing: 4) {
                        titleText
                        if !value.isEmpty { valueText }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            } else if value.isEmpty {
                titleLabel
            } else {
                LabeledContent {
                    valueText
                } label: {
                    titleLabel
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var titleLabel: some View {
        Label {
            titleText
        } icon: {
            icon
        }
    }

    private var icon: some View {
        SettingsIcon(symbol: symbol, color: color)
    }

    private var titleText: some View {
        Text(title)
            .foregroundStyle(.primary)
    }

    @ViewBuilder
    private var valueText: some View {
        if masksValue {
            Text(value)
                .foregroundStyle(.secondary)
                .replayMasked()
        } else {
            Text(value)
                .foregroundStyle(.secondary)
        }
    }
}
