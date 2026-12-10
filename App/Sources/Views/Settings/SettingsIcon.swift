import SwiftUI

/// Ayarlar satır simgesi: dolu renkli kare içinde beyaz sembol (iOS Ayarlar dili).
struct SettingsIcon: View {
    let systemName: String
    let color: Color

    @ScaledMetric(relativeTo: .body) private var scaledSide: CGFloat = 29

    /// Erişilebilirlik boyutlarında kutucuk büyür, ama satırı ele geçirmez.
    private var side: CGFloat { min(scaledSide, 44) }

    var body: some View {
        RoundedRectangle(cornerRadius: side * 7 / 29, style: .continuous)
            .fill(color)
            .frame(width: side, height: side)
            .overlay {
                Image(systemName: systemName)
                    .font(.system(size: side * 0.52, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }
}

/// Ayarlar kök ekranı satırı: simge, başlık ve sağda ikincil özet.
struct SettingsRow: View {
    let title: String
    let systemImage: String
    let color: Color
    var value: String = ""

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
        SettingsIcon(systemName: systemImage, color: color)
    }

    private var titleText: some View {
        Text(title)
            .foregroundStyle(.primary)
    }

    private var valueText: some View {
        Text(value)
            .foregroundStyle(.secondary)
    }
}
