import Foundation

/// Gömülü başlangıç zikri. Yalnızca `reviewed: true` olanlar kullanıcıya sunulur. (ZK-FR-020)
public struct DhikrCatalogEntry: Codable, Sendable, Hashable {
    public let key: String
    public let name: String
    public let target: Int?
    public let source: String?
    public let reviewed: Bool

    public init(key: String, name: String, target: Int?, source: String? = nil, reviewed: Bool) {
        self.key = key
        self.name = name
        self.target = target
        self.source = source
        self.reviewed = reviewed
    }
}

/// Gömülü zikir kataloğu. Onaysız, adı geçersiz ya da hedefi aralık dışı kayıtları eler.
public struct DhikrCatalog: Sendable {
    public let entries: [DhikrCatalogEntry]

    public init(entries: [DhikrCatalogEntry]) {
        var seen = Set<String>()
        self.entries = entries.filter { entry in
            entry.reviewed
                && (try? Dhikr.validateName(entry.name)) != nil
                && (try? Dhikr.validateTarget(entry.target)) != nil
                && seen.insert(entry.key).inserted
        }
    }

    public init(data: Data) throws {
        self.init(entries: try JSONDecoder().decode([DhikrCatalogEntry].self, from: data))
    }

    /// Katalogdaki zikirler, sıfır sayımla.
    public func makeDefaults() -> [Dhikr] {
        entries.map { Dhikr(name: $0.name, target: $0.target, builtInKey: $0.key) }
    }

    /// İlk açılışta başlangıç listesini bir kez kurar; kullanıcının sildikleri sonra geri gelmez.
    public func seedIfNeeded(_ state: inout DhikrState) {
        guard !state.didSeedDefaults else { return }
        restoreDefaults(in: &state)
        state.didSeedDefaults = true
    }

    /// Panel zikirlerini katalog sırasıyla eşler ve kullanıcı zikirlerini korur.
    public func sync(into state: inout DhikrState) {
        var existing: [String: Dhikr] = [:]
        for item in state.items {
            if let key = item.builtInKey, existing[key] == nil {
                existing[key] = item
            }
        }

        let visibleEntries = entries.filter { !state.hiddenBuiltInKeys.contains($0.key) }
        var builtIns = visibleEntries.map { entry in
            var item = existing[entry.key] ?? Dhikr(name: entry.name, builtInKey: entry.key)
            item.name = entry.name
            item.target = entry.target
            return item
        }[...]

        // Panel zikirlerini mevcut panel yuvalarına yerleştirerek kullanıcı sırasını koru.
        let items = state.items.compactMap { item in
            item.builtInKey == nil ? item : builtIns.popFirst()
        }
        state.items = items + builtIns
        state.selectedID = state.selected?.id
        state.didSeedDefaults = true
    }

    /// Eksik gömülü zikirleri sona ekler; var olanlara ve kullanıcı zikirlerine dokunmaz. (ZK-FR-022)
    public func restoreDefaults(in state: inout DhikrState) {
        state.hiddenBuiltInKeys.removeAll()
        let present = Set(state.items.compactMap(\.builtInKey))
        state.items += makeDefaults().filter { !present.contains($0.builtInKey ?? "") }
        if state.selectedID == nil || !state.items.contains(where: { $0.id == state.selectedID }) {
            state.selectedID = state.items.first?.id
        }
    }
}
