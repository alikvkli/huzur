import VakitKit
import SwiftUI

extension View {
    /// Bölüm zemini; atmosferin üstünde hafif bir katmandır.
    func worshipPanel(_ atmosphere: Atmosphere) -> some View {
        padding(.horizontal, 18)
            .padding(.top, 2)
            .padding(.bottom, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(atmosphere.panel, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

/// Kendi zemini olan bölüm: özelliğin ekranını açan başlık ve içerik.
struct WorshipSection<Accessory: View, Content: View>: View {
    let route: WorshipRoute
    let title: String
    var detail: String?
    let atmosphere: Atmosphere
    var hasAccessory = false
    @ViewBuilder let accessory: Accessory
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let layout = isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 8))
        let header = isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 8))
        VStack(alignment: .leading, spacing: 2) {
            header {
                NavigationLink(value: route) {
                    HStack(spacing: 8) {
                        layout {
                            Text(title)
                                .font(.headline)
                                .foregroundStyle(atmosphere.ink)
                            if !isLarge, !hasAccessory { Spacer(minLength: 4) }
                            if let detail {
                                Text(detail)
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(atmosphere.inkSecondary)
                                    .replayMasked()
                            }
                        }
                        .frame(maxWidth: hasAccessory ? nil : .infinity, alignment: .leading)
                        Image(systemName: "chevron.forward")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(atmosphere.inkSecondary)
                            .accessibilityHidden(true)
                    }
                    // Sağda ayrı bir eylem varsa ok başlığın yanında durur.
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("worship.\(route.name)")
                accessory
            }
            content
        }
        .worshipPanel(atmosphere)
    }
}

extension WorshipSection where Accessory == EmptyView {
    init(route: WorshipRoute, title: String, detail: String? = nil, atmosphere: Atmosphere, @ViewBuilder content: () -> Content) {
        self.init(route: route, title: title, detail: detail, atmosphere: atmosphere, accessory: { EmptyView() }, content: content)
    }
}

/// Özelliğin adını ve durumunu gösteren, bütünü ekranını açan küçük kart.
struct WorshipTile: View {
    let route: WorshipRoute
    let title: String
    let icon: Image
    var value: String?
    var caption: String?
    let atmosphere: Atmosphere

    var body: some View {
        NavigationLink(value: route) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    icon
                        .font(.body.weight(.medium))
                        .foregroundStyle(atmosphere.accent)
                        .accessibilityHidden(true)
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(atmosphere.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(atmosphere.inkSecondary)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    if let value {
                        Text(value)
                            .font(.title3.weight(.semibold).monospacedDigit())
                            .foregroundStyle(atmosphere.ink)
                    }
                    if let caption {
                        Text(caption)
                            .font(.subheadline)
                            .foregroundStyle(atmosphere.inkSecondary)
                            .lineLimit(2)
                    }
                }
                .multilineTextAlignment(.leading)
                .replayMasked()
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(atmosphere.panel, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue([value, caption].compactMap { $0 }.joined(separator: ", "))
        .accessibilityIdentifier("worship.\(route.name)")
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
        style: WorshipPill.Style = .soft,
        perform: @escaping () -> Void
    ) {
        self.init(title: title, caption: caption, atmosphere: atmosphere) {
            WorshipPillButton(
                title: button, label: buttonLabel ?? button, identifier: identifier, atmosphere: atmosphere, style: style, action: perform
            )
        }
    }
}

struct WorshipPillButton: View {
    let title: String
    let label: String
    let identifier: String
    let atmosphere: Atmosphere
    var style = WorshipPill.Style.soft
    let action: () -> Void

    var body: some View {
        Button(action: action) { WorshipPill(title: title, atmosphere: atmosphere, style: style) }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .accessibilityInputLabels([title, label])
            .accessibilityIdentifier(identifier)
    }
}

struct WorshipPill: View {
    /// `plain` geri alma gibi ikincil eylemler içindir.
    enum Style { case soft, plain }

    let title: String
    let atmosphere: Atmosphere
    var style = Style.soft

    var body: some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .minimumScaleFactor(0.8)
            .foregroundStyle(style == .plain ? atmosphere.accent : atmosphere.ink)
            .padding(.leading, style == .plain ? 12 : 18)
            // Dolgusuz metin sağ kenara oturur.
            .padding(.trailing, style == .plain ? 0 : 18)
            .padding(.vertical, 6)
            .frame(minHeight: 44)
            .background(background, in: Capsule())
            .contentShape(Capsule())
    }

    private var background: Color {
        switch style {
        case .soft: atmosphere.accent.opacity(AtmospherePalette.softFillOpacity)
        case .plain: .clear
        }
    }
}

/// Pasif vakitte sistemin ek soldurmasını uygulamaz; ad okunur kalır.
private struct WorshipMarkStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Beş vakit yan yana: ad, işaret dairesi ve saat; büyük yazıda satır listesi olur.
struct WorshipPrayerColumns: View {
    let marks: [Mark]
    /// İçinde bulunulan vaktin sırası; henüz vakit girmediyse `nil`.
    let current: Int?
    /// Güneş doğduktan sonra sabah vakti çıkmıştır; işaretlenebilir ama vurgulanmaz.
    var isCurrentOpen = true
    let atmosphere: Atmosphere
    let toggle: (ObligatoryPrayer) -> Void

    struct Mark: Identifiable {
        let prayer: ObligatoryPrayer
        let time: String
        let isMarked: Bool
        let canMark: Bool
        var id: String { prayer.rawValue }
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 2))
        layout {
            ForEach(Array(marks.enumerated()), id: \.element.id) { index, mark in
                WorshipPrayerMark(mark: mark, isCurrent: index == current && isCurrentOpen, atmosphere: atmosphere) { toggle(mark.prayer) }
            }
        }
    }
}

/// Tek vaktin sütunu; büyük yazıda satır olur.
struct WorshipPrayerMark: View {
    let mark: WorshipPrayerColumns.Mark
    var isCurrent = false
    let atmosphere: Atmosphere
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var scaledDiameter: CGFloat = 34
    @State private var lastTap = Date.distantPast

    var body: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let name = mark.prayer.trackingName, canMark = mark.canMark, isMarked = mark.isMarked
        Button {
            // Hızlı ikinci dokunuş yeni işareti silmesin.
            guard Date.now.timeIntervalSince(lastTap) > 0.5 else { return }
            lastTap = .now
            action()
        } label: {
            Group {
                if isLarge {
                    HStack {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(name).font(VakitFont.rowName)
                            time
                        }
                        Spacer()
                        circle
                    }
                } else {
                    VStack(spacing: 7) {
                        Text(name)
                            .font(.footnote.weight(isCurrent ? .semibold : .regular))
                        circle
                        time
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .background {
                        if isCurrent {
                            RoundedRectangle(cornerRadius: 18, style: .continuous).fill(atmosphere.accent.opacity(0.1))
                        }
                    }
                }
            }
            .foregroundStyle(canMark ? atmosphere.ink : atmosphere.inkSecondary)
            .frame(maxWidth: .infinity, minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(WorshipMarkStyle())
        .disabled(!canMark)
        .accessibilityLabel(!canMark
            ? PanelText.string("\(name), vakti girmedi", arguments: [.text(name)])
            : isMarked
            ? PanelText.string("\(name), kılındı", arguments: [.text(name)])
            : PanelText.string("\(name), kılınmadı", arguments: [.text(name)]))
        .accessibilityValue(isCurrent ? "\(mark.time), " + PanelText.string("Şu anki vakit") : mark.time)
        .accessibilityIdentifier("worship.prayer.\(mark.prayer.rawValue)")
    }

    private var time: some View {
        Text(verbatim: mark.time)
            .font(.footnote.monospacedDigit())
            .foregroundStyle(isCurrent ? atmosphere.ink : atmosphere.inkSecondary)
    }

    private var circle: some View {
        let isMarked = mark.isMarked
        // Yan yana beş daire standart düzende sığmalı; yalnızca satır düzeninde büyür.
        let diameter = dynamicTypeSize.isAccessibilitySize ? min(max(scaledDiameter, 34), 56) : 36
        return Circle()
            .fill(isMarked ? atmosphere.accent : .clear)
            .overlay {
                if isMarked {
                    Image(systemName: "checkmark")
                        .font(.system(size: diameter * 0.41, weight: .bold))
                        .foregroundStyle(atmosphere.onAccent)
                } else {
                    Circle().strokeBorder(isCurrent ? atmosphere.accent : mark.canMark ? atmosphere.inkSecondary : atmosphere.separator,
                                          lineWidth: isCurrent ? 2.5 : 1.5)
                }
            }
            .frame(width: diameter, height: diameter)
            .replayMasked()
    }
}
