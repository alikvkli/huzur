import SwiftUI
import VakitKit

@MainActor
@Observable
final class FeatureTour {
    enum Step: String, Hashable {
        case city, qibla, tracking, worship, dhikr, explore, notifications, appearance, countdown

        var tab: MainTab {
            switch self {
            case .city, .qibla, .tracking: .times
            case .explore: .greetings
            case .worship, .dhikr: .worship
            case .notifications, .appearance, .countdown: .settings
            }
        }

        var isCapsule: Bool {
            switch self {
            case .city, .qibla, .tracking, .explore: true
            case .worship, .dhikr, .notifications, .appearance, .countdown: false
            }
        }

        var title: String {
            switch self {
            case .city: PanelText.string("Şehir seçimi")
            case .qibla: PanelText.string("Kıble")
            case .tracking: PanelText.string("Namaz takibi")
            case .explore: PanelText.string("Keşfet")
            case .worship: PanelText.string("İbadet")
            case .dhikr: PanelText.string("Zikirmatik")
            case .notifications: PanelText.string("Bildirimler")
            case .appearance: PanelText.string("Görünüm")
            case .countdown: PanelText.string("Vakit geri sayımı")
            }
        }

        var hint: String {
            switch self {
            case .city:
                PanelText.string("Başka bir şehrin vakitlerini görmek için şehir adına dokunun.")
            case .qibla:
                PanelText.string("Kıble yönünü bulmak için bu pusulaya dokunun.")
            case .tracking:
                PanelText.string("Vakti giren namazları kıldığınızda buradaki daireye dokunarak işaretleyebilirsiniz.")
            case .explore:
                PanelText.string("Buradan bir kategori seçin. Tebrik kartları arasında geçmek için yukarı kaydırın.")
            case .worship:
                PanelText.string("Takipleriniz bu sekmede. Günlük işaretleri buradan yapabilir, ayrıntılar için başlığa dokunabilirsiniz.")
            case .dhikr:
                PanelText.string("Sayacı açmak ve kaldığınız yerden sürdürmek için buraya dokunun.")
            case .notifications:
                PanelText.string("Her vakit için bildirimi, hatırlatmayı ve sesi ayrı ayarlayabilirsiniz.")
            case .appearance:
                PanelText.string("Uygulama temasını Sistem, Açık veya Koyu olarak değiştirebilirsiniz.")
            case .countdown:
                PanelText.string("Sıradaki vakte kalan süreyi kilit ekranında görmek için bu özelliği buradan açabilirsiniz.")
            }
        }
    }

    private(set) var steps: [Step] = []
    private(set) var index = 0
    var target: CGRect?
    var current: Step? { steps.indices.contains(index) ? steps[index] : nil }

    func start(model: AppModel) {
        let flags = model.remote.flags
        steps = [.city]
        if flags.qibla { steps.append(.qibla) }
        if flags.tracking, model.tracking.enabled { steps.append(.tracking) }
        let sections = model.worshipSections
        if sections.contains(where: { $0 != .dhikr }) { steps.append(.worship) }
        if sections.contains(.dhikr) { steps.append(.dhikr) }
        if flags.greetings { steps.append(.explore) }
        steps.append(.notifications)
        steps.append(.appearance)
        if flags.liveActivity { steps.append(.countdown) }
        index = 0
    }

    func advance(skip: Bool) {
        target = nil
        index = skip ? steps.count : index + 1
    }
}

extension View {
    @ViewBuilder
    func tourTarget(_ step: FeatureTour.Step?) -> some View {
        if let step {
            background(TourTarget(step: step))
        } else {
            self
        }
    }
}

private struct TourTarget: View {
    @Environment(FeatureTour.self) private var tour: FeatureTour?
    let step: FeatureTour.Step

    var body: some View {
        if let tour, tour.current == step {
            Color.clear
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                    guard tour.current == step, !frame.isEmpty else { return }
                    tour.target = frame
                }
        }
    }
}

struct FeatureTourOverlay: View {
    let tour: FeatureTour
    let step: FeatureTour.Step
    let advance: (Bool) -> Void
    @AccessibilityFocusState private var focused: Bool

    var body: some View {
        GeometryReader { proxy in
            let bounds = proxy.frame(in: .global)
            let pad: CGFloat = step.isCapsule ? -5 : -8
            let rect = tour.target?.offsetBy(dx: -bounds.minX, dy: -bounds.minY)
                .insetBy(dx: pad, dy: pad) ?? .zero
            let above = rect.midY > bounds.height / 2
            let gap = max(0, above ? bounds.height - rect.minY : rect.maxY) + 18
            let cutoutShape = step.isCapsule
                ? AnyShape(Capsule())
                : AnyShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            ZStack {
                ZStack {
                    Color.black.opacity(0.64).ignoresSafeArea()
                    if !rect.isEmpty {
                        cutoutShape
                            .blendMode(.destinationOut)
                            .overlay(cutoutShape.stroke(.white, lineWidth: 2))
                            .frame(width: rect.width, height: rect.height)
                            .position(x: rect.midX, y: rect.midY)
                    }
                }
                .compositingGroup()
                .accessibilityHidden(true)

                ViewThatFits(in: .vertical) {
                    tip
                    ScrollView { tip }
                }
                .frame(maxWidth: 350)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: above ? .bottom : .top)
                .padding(above ? .bottom : .top, min(gap, bounds.height * 0.48))
                .padding(.vertical, 8)
            }
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { advance(true) }
        .task(id: step) { focused = true }
    }

    private var tip: some View {
        let last = tour.index + 1 == tour.steps.count
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(step.title).font(.title3.bold())
                    .accessibilityIdentifier(tour.target == nil ? "tour.loading" : "tour.\(step.rawValue)")
                    .accessibilityFocused($focused)
                Spacer()
                Text("\(tour.index + 1) / \(tour.steps.count)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Text(step.hint).font(.body).fixedSize(horizontal: false, vertical: true)
            HStack {
                if !last {
                    Button(PanelText.string("Turu atla")) { advance(true) }
                        .foregroundStyle(.secondary)
                        .frame(minHeight: 44)
                }
                Spacer()
                Button(last ? PanelText.string("Bitir") : PanelText.string("İleri")) { advance(false) }
                    .foregroundStyle(Color(.systemBackground))
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .accessibilityIdentifier("tour.next")
            }
            .padding(.top, 4)
        }
        .padding(20)
    }
}
