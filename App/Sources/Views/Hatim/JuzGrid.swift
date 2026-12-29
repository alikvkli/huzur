import SwiftUI
import VakitKit

struct JuzGrid: View {
    let completed: Set<Int>
    let highlighted: Set<Int>
    let atmosphere: Atmosphere
    /// Vurgulu cüzün VoiceOver açıklaması ("bugünün cüzü" / "sıradaki").
    let highlightLabel: String
    var hint = ""
    let select: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let columns = size.isAccessibilitySize ? 4 : 6
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 44), spacing: 0), count: columns), spacing: 2) {
            ForEach(1...Hatim.juzCount, id: \.self) { n in
                let read = completed.contains(n)
                let current = highlighted.contains(n) && !read
                Button { select(n) } label: {
                    // iOS takviminin günleri gibi: yalnızca okunan dolar.
                    Text(verbatim: String(n))
                        .monospacedDigit()
                        .font(.callout.weight(read || current ? .semibold : .regular))
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .padding(4)
                        .frame(width: 42, height: 42)
                        .foregroundStyle(read ? atmosphere.onAccent : current ? atmosphere.accent : atmosphere.ink)
                        .background(read ? atmosphere.accent : .clear, in: Circle())
                        .overlay { if current { Circle().strokeBorder(atmosphere.accent, lineWidth: 2) } }
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(PanelText.string("\(n). cüz", arguments: [.integer(n)]))
                .accessibilityValue(read ? PanelText.string("okundu")
                    : current ? PanelText.string("okunmadı") + ", " + highlightLabel : PanelText.string("okunmadı"))
                .accessibilityHint(hint)
                .accessibilityIdentifier("hatim.juz.\(n)")
            }
        }
    }
}
