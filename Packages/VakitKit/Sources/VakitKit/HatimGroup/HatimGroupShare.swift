import Foundation

public extension HatimGroup {
    func shareText() -> String {
        let header = PanelText.string(
            "\(name), \(readCount) / 30 okundu",
            arguments: [.text(name), .integer(readCount)]
        )

        var lines: [String] = []
        for member in members {
            let items = juz(of: member.id).sorted { $0.n < $1.n }
            guard !items.isEmpty else { continue }
            let list = Self.formatJuzList(items)
            lines.append("\(member.nickname): \(list)")
        }

        let departed = juz.filter { $0.memberId == nil && $0.read }.sorted { $0.n < $1.n }
        if !departed.isEmpty {
            let list = Self.formatJuzList(departed)
            lines.append(PanelText.string("Ayrılan üye: \(list)", arguments: [.text(list)]))
        }

        let free = juz.filter(\.isFree).sorted { $0.n < $1.n }
        if !free.isEmpty {
            let list = free.map { String($0.n) }.joined(separator: ", ")
            lines.append(PanelText.string("Boş: \(list)", arguments: [.text(list)]))
        }

        guard !lines.isEmpty else { return header }
        return header + "\n\n" + lines.joined(separator: "\n")
    }

    private static func formatJuzList(_ items: [Juz]) -> String {
        items.map { $0.read ? "\($0.n) ✓" : "\($0.n)" }.joined(separator: ", ")
    }
}
