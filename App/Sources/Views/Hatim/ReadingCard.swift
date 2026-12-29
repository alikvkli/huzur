import SwiftUI
import VakitKit

/// Sıradaki cüz: nereden başladığı, ne kadarının okunduğu ve tek ana eylem (CO-FR-001).
struct ReadingCard: View {
    let edition: QuranBundle.Edition
    let juz: Int
    let atmosphere: Atmosphere
    /// Grup ekranında cüz numarası kartın üstünde yazar.
    let showsJuz: Bool
    /// Okuma ekranı kapanınca kalınan yer yeniden okunur.
    let isReading: Bool
    let readIdentifier: String
    let open: () -> Void
    let markRead: () -> Void

    @Environment(\.isEnabled) private var isEnabled
    @State private var saved: VerseID?

    private struct Reload: Equatable { let juz: Int; let isReading: Bool }

    var body: some View {
        let first = edition.juz[juz - 1]
        let place = saved.flatMap { $0 != first && edition.contains($0, inJuz: juz) ? $0 : nil }
        let name = PanelText.string("\(juz). cüz", arguments: [.integer(juz)])
        let read = PanelText.string("\(juz). cüzü okudum", arguments: [.integer(juz)])
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                if showsJuz { Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(atmosphere.accent) }
                Text(verbatim: juzRange(juz, starts: edition.juz)).font(.title3.weight(.semibold))
            }
            if let place {
                let done = QuranIndex.ordinal(place) - QuranIndex.ordinal(first)
                ReadingProgress(fraction: Double(done) / Double(QuranIndex.size(ofJuz: juz, starts: edition.juz)),
                                height: 5, atmosphere: atmosphere)
                let label = QuranIndex.label(place)
                Text(PanelText.string("Kaldığınız yer: \(label)", arguments: [.text(label)]))
                    .font(.footnote)
                    .foregroundStyle(atmosphere.inkSecondary)
            }
            let action = place == nil ? PanelText.string("Okumaya başla") : PanelText.string("Okumaya devam et")
            Button(action: open) {
                Label(action, systemImage: "book").hatimAction(atmosphere)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(name + ", " + action)
            .accessibilityInputLabels([action])
            .accessibilityIdentifier("hatim.openReader")
            Button(action: markRead) {
                Label(read, systemImage: "checkmark")
                    .font(.body.weight(.medium))
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(atmosphere.accent)
            .accessibilityIdentifier(readIdentifier)
        }
        .padding([.horizontal, .top], 18)
        .padding(.bottom, 6)
        .background(atmosphere.panel, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .opacity(isEnabled ? 1 : 0.5)
        .onChange(of: Reload(juz: juz, isReading: isReading), initial: true) {
            saved = QuranReaderStore().load().positions[juz]
        }
    }
}

/// "İsrâ 1 – Kehf 74"
func juzRange(_ juz: Int, starts: [VerseID]) -> String {
    QuranIndex.label(starts[juz - 1]) + " – " + QuranIndex.label(QuranIndex.lastVerse(ofJuz: juz, starts: starts))
}

struct ReadingProgress: View {
    let fraction: Double
    let height: CGFloat
    let atmosphere: Atmosphere

    var body: some View {
        Capsule()
            .fill(atmosphere.ink.opacity(0.1))
            .overlay {
                GeometryReader { proxy in
                    Capsule().fill(atmosphere.accent).frame(width: proxy.size.width * min(1, max(0, fraction)))
                }
            }
            .frame(height: height)
            .accessibilityHidden(true)
    }
}
