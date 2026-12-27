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

/// Yarım genişlikteki bölümün içeriği: büyük sayı ya da cümle, alta yaslı tek eylem.
struct WorshipTile<Action: View>: View {
    /// `number` metnin içinde geçiyorsa büyük yazılır; ekran okuyucu metni bütün okur.
    let text: String
    var number: String?
    var caption: String?
    let atmosphere: Atmosphere
    @ViewBuilder let action: Action

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text(styled)
                    .foregroundStyle(atmosphere.ink)
                    .lineLimit(number == nil ? 3 : 1)
                    .minimumScaleFactor(0.6)
                if let caption {
                    Text(caption)
                        .font(.subheadline)
                        .foregroundStyle(atmosphere.inkSecondary)
                        .lineLimit(1)
                }
            }
            .replayMasked()
            .accessibilityElement(children: .combine)
            Spacer(minLength: 10)
            action
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var styled: AttributedString {
        var value = AttributedString(text)
        value.font = number == nil ? VakitFont.rowName : .subheadline
        guard let number, let range = value.range(of: number) else { return value }
        value[range].font = .system(.largeTitle, weight: .light).monospacedDigit()
        return value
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
    var fills = false
    let action: () -> Void

    var body: some View {
        Button(action: action) { WorshipPill(title: title, atmosphere: atmosphere, style: style, fills: fills) }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .accessibilityInputLabels([title, label])
            .accessibilityIdentifier(identifier)
    }
}

struct WorshipPill: View {
    /// `solid` ekrandaki tek birincil eylem içindir; `plain` geri alma gibi ikincil eylemler içindir.
    enum Style { case solid, soft, plain }

    let title: String
    let atmosphere: Atmosphere
    var style = Style.soft
    var fills = false

    var body: some View {
        Text(title)
            .font(style == .solid ? .headline : .subheadline.weight(.semibold))
            .lineLimit(fills ? 1 : nil)
            .minimumScaleFactor(0.8)
            .foregroundStyle(style == .solid ? atmosphere.onAccent : style == .plain ? atmosphere.accent : atmosphere.ink)
            .padding(.leading, style == .solid ? 24 : style == .plain ? 12 : 18)
            // Dolgusuz metin sağ kenara oturur.
            .padding(.trailing, style == .solid ? 24 : style == .plain ? (fills ? 12 : 0) : 18)
            .padding(.vertical, 6)
            .frame(maxWidth: fills ? .infinity : nil, minHeight: style == .solid ? 48 : 44)
            .background(background, in: Capsule())
            .contentShape(Capsule())
    }

    private var background: Color {
        switch style {
        case .solid: atmosphere.accent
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

/// Beş vakti günün akışındaki bir yay üzerinde gösterir; büyük yazıda satır listesi olur.
struct WorshipPrayerArc: View {
    let marks: [Mark]
    /// İçinde bulunulan vaktin sırası; henüz vakit girmediyse `nil`.
    let current: Int?
    /// Güneş doğduktan sonra sabah vakti çıkmıştır; işaretlenebilir ama vurgulanmaz.
    var isCurrentOpen = true
    let atmosphere: Atmosphere
    let toggle: (ObligatoryPrayer) -> Void

    struct Mark: Identifiable {
        let prayer: ObligatoryPrayer
        let isMarked: Bool
        let canMark: Bool
        var id: String { prayer.rawValue }
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    nonisolated static let diameter: CGFloat = 38
    nonisolated static let rise: CGFloat = 28

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 0) { buttons }
        } else {
            HStack(alignment: .top, spacing: 0) { buttons }
                .background {
                    ForEach(1..<max(marks.count, 1), id: \.self) { index in
                        ArcSegment(index: index, count: marks.count)
                            .stroke(index <= (current ?? -1) ? atmosphere.accent : atmosphere.separator,
                                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    }
                    .accessibilityHidden(true)
                }
        }
    }

    private var buttons: some View {
        ForEach(Array(marks.enumerated()), id: \.element.id) { index, mark in
            WorshipPrayerMark(prayer: mark.prayer, isMarked: mark.isMarked, canMark: mark.canMark,
                              isCurrent: index == current && isCurrentOpen, atmosphere: atmosphere) { toggle(mark.prayer) }
                .padding(.top, dynamicTypeSize.isAccessibilitySize ? 0 : Self.drop(at: Double(index), count: marks.count))
        }
    }

    /// Ortadaki vakit en yukarıdadır; uçlara doğru daire bu kadar iner.
    nonisolated static func drop(at position: Double, count: Int) -> CGFloat {
        let half = Double(max(count - 1, 1)) / 2
        return rise * pow((position - half) / half, 2)
    }

    /// İki daire arasındaki çizgi; dairelere değmeden biter.
    private struct ArcSegment: Shape {
        let index: Int
        let count: Int

        func path(in rect: CGRect) -> Path {
            let step = rect.width / CGFloat(count)
            let gap = Double((WorshipPrayerArc.diameter / 2 + 5) / step)
            var path = Path()
            let start = Double(index - 1) + gap, end = Double(index) - gap
            guard start < end else { return path }
            for part in 0...8 {
                let position = start + (end - start) * Double(part) / 8
                let point = CGPoint(x: rect.minX + step * (position + 0.5),
                                    y: rect.minY + WorshipPrayerArc.drop(at: position, count: count) + WorshipPrayerArc.diameter / 2)
                if part == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            return path
        }
    }
}

/// Vakit adı altında işaret dairesi; büyük yazıda satır olur.
struct WorshipPrayerMark: View {
    let prayer: ObligatoryPrayer
    let isMarked: Bool
    let canMark: Bool
    var isCurrent = false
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
                            .font(.footnote.weight(isCurrent ? .semibold : .regular))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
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
        .accessibilityValue(isCurrent ? PanelText.string("Şu anki vakit") : "")
        .accessibilityIdentifier("worship.prayer.\(prayer.rawValue)")
    }

    private var circle: some View {
        // Yan yana beş daire standart düzende sığmalı; yalnızca satır düzeninde büyür.
        let diameter = dynamicTypeSize.isAccessibilitySize ? min(max(scaledDiameter, 34), 56) : WorshipPrayerArc.diameter
        return Circle()
            .fill(isMarked ? atmosphere.accent : .clear)
            .overlay {
                if isMarked {
                    Image(systemName: "checkmark")
                        .font(.system(size: diameter * 0.41, weight: .bold))
                        .foregroundStyle(atmosphere.onAccent)
                } else {
                    Circle().strokeBorder(isCurrent ? atmosphere.accent : canMark ? atmosphere.inkSecondary : atmosphere.separator,
                                          lineWidth: isCurrent ? 2.5 : 1.5)
                }
            }
            .background {
                if isCurrent, !isMarked { Circle().stroke(atmosphere.accent.opacity(0.18), lineWidth: 10) }
            }
            .frame(width: diameter, height: diameter)
            .replayMasked()
    }
}
