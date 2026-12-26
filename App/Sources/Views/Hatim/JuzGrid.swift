import SwiftUI
import VakitKit

struct JuzGrid: View {
    let completed: Set<Int>
    let highlighted: Set<Int>
    let atmosphere: Atmosphere
    let select: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let columns = size.isAccessibilitySize ? 3 : 5
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 44), spacing: 8), count: columns), spacing: 8) {
            ForEach(1...Hatim.juzCount, id: \.self) { n in
                let read = completed.contains(n)
                let current = highlighted.contains(n) && !read
                let shape = RoundedRectangle(cornerRadius: 15)
                Button { select(n) } label: {
                    HStack(spacing: 3) {
                        if read { Image(systemName: "checkmark").font(.caption2.bold()) }
                        Text(verbatim: String(n)).monospacedDigit()
                    }
                    .font(.callout.weight(read || current ? .semibold : .regular))
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .foregroundStyle(read ? atmosphere.onAccent : atmosphere.ink)
                    .background(read ? atmosphere.accent : atmosphere.ink.opacity(0.07), in: shape)
                    .overlay { if current { shape.strokeBorder(atmosphere.accent, lineWidth: 2) } }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(PanelText.string("\(n). cüz", arguments: [.integer(n)]))
                .accessibilityValue(read ? PanelText.string("okundu") : PanelText.string("okunmadı"))
                .accessibilityIdentifier("hatim.juz.\(n)")
            }
        }
    }
}
