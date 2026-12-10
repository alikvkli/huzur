import Foundation

/// Favori tebrik kimlikleri. Yalnızca cihazda tutulur; sunucuya hiçbir şey gönderilmez (TB-FR-030).
@MainActor
public struct GreetingFavoritesStore {
    private static let key = "greetings.favorites.v1"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults? = UserDefaults(suiteName: SettingsStore.appGroup)) {
        self.defaults = defaults ?? .standard
    }

    public func load() -> Set<String> {
        Set(defaults.stringArray(forKey: Self.key) ?? [])
    }

    @discardableResult
    public func setFavorite(_ id: String, isFavorite: Bool) -> Set<String> {
        var ids = load()
        if isFavorite { ids.insert(id) } else { ids.remove(id) }
        save(ids)
        return ids
    }

    /// Paketten kalkan kimlikleri düşürür (TB-FR-031). Paket yokken çağrılmaz; favoriler korunur.
    @discardableResult
    public func prune(keeping bundle: GreetingsBundle) -> Set<String> {
        let ids = load()
        let kept = ids.intersection(bundle.packageIDs)
        if kept != ids { save(kept) }
        return kept
    }

    private func save(_ ids: Set<String>) {
        defaults.set(ids.sorted(), forKey: Self.key)
    }
}
