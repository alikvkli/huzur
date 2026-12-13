import Foundation
import os

/// Zikirmatik durumu: liste, seçili zikir ve haptik tercihi. Eksik anahtarlar varsayılan alır.
public struct DhikrState: Codable, Sendable, Hashable {
    public var items: [Dhikr]
    /// Son kullanılan zikir; sayaç ekranı onunla açılır. (ZK-FR-023)
    public var selectedID: UUID?
    public var hapticsEnabled: Bool
    /// Gömülü başlangıç listesi daha önce kuruldu mu.
    public var didSeedDefaults: Bool
    public var hiddenBuiltInKeys: Set<String> = []

    public init(items: [Dhikr] = [], selectedID: UUID? = nil, hapticsEnabled: Bool = true, didSeedDefaults: Bool = false) {
        self.items = items
        self.selectedID = selectedID
        self.hapticsEnabled = hapticsEnabled
        self.didSeedDefaults = didSeedDefaults
    }

    /// Seçili zikir; seçim yoksa ya da silinmişse ilk zikir.
    public var selected: Dhikr? {
        items.first { $0.id == selectedID } ?? items.first
    }

    /// Seçili zikri değiştirir; zikir yoksa `nil` döner.
    @discardableResult
    public mutating func updateSelected<T>(_ body: (inout Dhikr) -> T) -> T? {
        guard let target = selected, let index = items.firstIndex(where: { $0.id == target.id }) else { return nil }
        return body(&items[index])
    }

    public mutating func removeItems(withIDs ids: Set<UUID>) {
        let removed = items.filter { ids.contains($0.id) }
        hiddenBuiltInKeys.formUnion(removed.compactMap(\.builtInKey))
        items.removeAll { ids.contains($0.id) }
        selectedID = selected?.id
    }

    private enum CodingKeys: String, CodingKey { case items, selectedID, hapticsEnabled, didSeedDefaults, hiddenBuiltInKeys }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        items = try c.decodeIfPresent([Dhikr].self, forKey: .items) ?? []
        selectedID = try c.decodeIfPresent(UUID.self, forKey: .selectedID)
        hapticsEnabled = try c.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? true
        didSeedDefaults = try c.decodeIfPresent(Bool.self, forKey: .didSeedDefaults) ?? false
        hiddenBuiltInKeys = try c.decodeIfPresent(Set<String>.self, forKey: .hiddenBuiltInKeys) ?? []
    }
}

/// App ve widget arasında App Group üzerinden paylaşılan zikir deposu. `UserSettings`'ten ayrı anahtar. (ZK-FR-004, 032)
public struct DhikrStore: @unchecked Sendable {
    public static let key = "dhikr.state.v1"
    private let defaults: UserDefaults
    public let historyStore: DhikrHistoryStore

    public init(
        defaults: UserDefaults? = UserDefaults(suiteName: SettingsStore.appGroup),
        historyStore: DhikrHistoryStore = DhikrHistoryStore()
    ) {
        self.defaults = defaults ?? .standard
        self.historyStore = historyStore
    }

    @discardableResult
    public func incrementSelected(at date: Date = .now, calendar: Calendar = .autoupdatingCurrent) -> DhikrEvent? {
        let increment = mutate { state in
            state.updateSelected { dhikr in
                let event = dhikr.increment()
                return (event, dhikr)
            }
        }
        guard let (event, dhikr) = increment else { return nil }
        do {
            try historyStore.record(dhikr, at: date, calendar: calendar)
        } catch {
            Logger(subsystem: SettingsStore.appGroup, category: "DhikrHistory")
                .error("Could not record a dhikr count: \(error.localizedDescription, privacy: .private)")
        }
        return event
    }

    public func load() -> DhikrState {
        guard let data = defaults.data(forKey: Self.key),
              let state = try? JSONDecoder().decode(DhikrState.self, from: data)
        else { return DhikrState() }
        return state
    }

    public func save(_ state: DhikrState) {
        if let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: Self.key)
        }
    }

    /// Kayıtlı durumu okur, değiştirir ve hemen yazar; uygulama ve widget aynı yolu kullanır.
    @discardableResult
    public func mutate<T>(_ body: (inout DhikrState) -> T) -> T {
        var state = load()
        let result = body(&state)
        save(state)
        return result
    }
}
