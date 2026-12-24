import VakitKit
import SwiftUI

struct PrayerMarkButton: View {
    static let hitSize: CGFloat = 44

    @ScaledMetric(relativeTo: .caption2) private var checkmarkSize: CGFloat = 11

    let prayer: ObligatoryPrayer
    let isMarked: Bool
    let canMark: Bool
    let atmosphere: Atmosphere
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Circle()
                .fill(isMarked ? atmosphere.accent : .clear)
                .overlay {
                    if isMarked {
                        Image(systemName: "checkmark")
                            .font(.system(size: min(checkmarkSize, 16), weight: .semibold))
                            .accessibilityHidden(true)
                            .foregroundStyle(atmosphere.onAccent)
                    } else {
                        Circle().strokeBorder(atmosphere.inkSecondary, lineWidth: 1)
                    }
                }
                .frame(width: 22, height: 22)
                .replayMasked()
                .frame(width: Self.hitSize, height: Self.hitSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!canMark)
        .opacity(canMark ? 1 : 0.3)
        .accessibilityLabel(isMarked ? Text(PanelText.string("\(prayer.trackingName), kılındı", arguments: [.text("\(prayer.trackingName)")])) : Text(PanelText.string("\(prayer.trackingName), kılınmadı", arguments: [.text("\(prayer.trackingName)")])))
    }
}

struct PrayerTrackingLinkLabel: View {
    let title: String
    let atmosphere: Atmosphere

    var body: some View {
        HStack(spacing: 5) {
            Text(title)
            Image(systemName: "chevron.forward")
                .font(.caption.weight(.semibold))
                .accessibilityHidden(true)
        }
        .font(VakitFont.rowName)
        .foregroundStyle(atmosphere.accent)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

extension ObligatoryPrayer {
    var trackingName: String {
        switch self {
        case .sabah: PanelText.string("Sabah")
        case .ogle: PanelText.string("Öğle")
        case .ikindi: PanelText.string("İkindi")
        case .aksam: PanelText.string("Akşam")
        case .yatsi: PanelText.string("Yatsı")
        }
    }
}
