import VakitKit
import SwiftUI

/// Üst çizgi, özelliğin ekranını açan başlık ve içerik.
struct WorshipSection<Content: View>: View {
    let route: WorshipRoute
    let title: String
    var detail: String?
    let atmosphere: Atmosphere
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let layout = isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 8))
        VStack(alignment: .leading, spacing: 2) {
            Rectangle()
                .fill(atmosphere.separator)
                .frame(height: 0.5)
                .accessibilityHidden(true)
            NavigationLink(value: route) {
                HStack(spacing: 8) {
                    layout {
                        Text(title)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(atmosphere.ink)
                        if !isLarge { Spacer(minLength: 8) }
                        if let detail {
                            Text(detail)
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(atmosphere.inkSecondary)
                                .replayMasked()
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(atmosphere.inkSecondary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("worship.\(route.rawValue)")

            content
        }
        .padding(.bottom, 12)
    }
}

/// Tek cümle, isteğe bağlı alt satır ve eylem. Büyük yazıda eylem metnin altına iner.
struct WorshipRow<Action: View>: View {
    let title: String
    var caption: String?
    let atmosphere: Atmosphere
    @ViewBuilder let action: Action

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(VakitFont.rowName)
                    .foregroundStyle(atmosphere.ink)
                if let caption {
                    Text(caption)
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(atmosphere.inkSecondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .replayMasked()
            .accessibilityElement(children: .combine)
            action
        }
        .frame(minHeight: 44)
    }
}

extension WorshipRow where Action == EmptyView {
    init(title: String, atmosphere: Atmosphere) {
        self.init(title: title, atmosphere: atmosphere) { EmptyView() }
    }
}

extension WorshipRow where Action == WorshipPillButton {
    init(
        title: String,
        caption: String? = nil,
        button: String,
        buttonLabel: String? = nil,
        identifier: String,
        atmosphere: Atmosphere,
        perform: @escaping () -> Void
    ) {
        self.init(title: title, caption: caption, atmosphere: atmosphere) {
            WorshipPillButton(
                title: button, label: buttonLabel ?? button, identifier: identifier, atmosphere: atmosphere, action: perform
            )
        }
    }
}

struct WorshipPillButton: View {
    let title: String
    let label: String
    let identifier: String
    let atmosphere: Atmosphere
    let action: () -> Void

    var body: some View {
        Button(action: action) { WorshipPill(title: title, atmosphere: atmosphere) }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .accessibilityInputLabels([title, label])
            .accessibilityIdentifier(identifier)
    }
}

struct WorshipPill: View {
    let title: String
    let atmosphere: Atmosphere

    var body: some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(atmosphere.accent)
            .padding(.horizontal, 18)
            .padding(.vertical, 6)
            .frame(minHeight: 44)
            .background(atmosphere.accent.opacity(0.13), in: Capsule())
            .contentShape(Capsule())
    }
}

struct WorshipProgressLine: View {
    let fraction: Double
    let atmosphere: Atmosphere

    var body: some View {
        Capsule()
            .fill(atmosphere.ink.opacity(0.12))
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(atmosphere.accent)
                        .frame(width: proxy.size.width * min(max(fraction, 0), 1))
                }
            }
            .frame(height: 4)
            .replayMasked()
            .accessibilityHidden(true)
    }
}

/// Pasif vakitte sistemin ek soldurmasını uygulamaz; ad okunur kalır.
private struct WorshipMarkStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Vakit adı altında işaret dairesi; büyük yazıda satır olur.
struct WorshipPrayerMark: View {
    let prayer: ObligatoryPrayer
    let isMarked: Bool
    let canMark: Bool
    let atmosphere: Atmosphere
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var scaledDiameter: CGFloat = 34
    @State private var lastTap = Date.distantPast

    var body: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let name = prayer.trackingName
        Button {
            // Hızlı ikinci dokunuş yeni işareti silmesin.
            guard Date.now.timeIntervalSince(lastTap) > 0.5 else { return }
            lastTap = .now
            action()
        } label: {
            Group {
                if isLarge {
                    HStack {
                        Text(name)
                        Spacer()
                        circle
                    }
                    .font(VakitFont.rowName)
                } else {
                    VStack(spacing: 6) {
                        circle
                        Text(name)
                            .font(.footnote)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
            }
            .foregroundStyle(canMark ? atmosphere.ink : atmosphere.inkSecondary)
            .frame(maxWidth: .infinity, minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(WorshipMarkStyle())
        .disabled(!canMark)
        .accessibilityLabel(isMarked
            ? PanelText.string("\(name), kılındı", arguments: [.text(name)])
            : PanelText.string("\(name), kılınmadı", arguments: [.text(name)]))
        .accessibilityIdentifier("worship.prayer.\(prayer.rawValue)")
    }

    private var circle: some View {
        // Yan yana beş daire standart düzende sığmalı; yalnızca satır düzeninde büyür.
        let diameter = dynamicTypeSize.isAccessibilitySize ? min(max(scaledDiameter, 34), 56) : 34
        return Circle()
            .fill(isMarked ? atmosphere.accent : .clear)
            .overlay {
                if isMarked {
                    Image(systemName: "checkmark")
                        .font(.system(size: diameter * 0.41, weight: .bold))
                        .foregroundStyle(atmosphere.onAccent)
                } else {
                    Circle().strokeBorder(canMark ? atmosphere.inkSecondary : atmosphere.separator, lineWidth: 1.5)
                }
            }
            .frame(width: diameter, height: diameter)
            .replayMasked()
    }
}
