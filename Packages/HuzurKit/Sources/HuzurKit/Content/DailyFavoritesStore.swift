import Foundation

/// Favoriler, günlük içerik havuzu değişse de kaydedildikleri metin ve künye ile açılır.
@MainActor
public struct DailyFavoritesStore {
    private static let key = "daily.favorites.v1"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults? = UserDefaults(suiteName: SettingsStore.appGroup)) {
        self.defaults = defaults ?? .standard
    }

    public func load() -> [DailyItem] {
        guard let data = defaults.data(forKey: Self.key),
              let items = try? JSONDecoder().decode([DailyItem].self, from: data)
        else { return [] }
        return items.filter(\.isPublishable)
    }

    public static func contains(_ item: DailyItem, in items: [DailyItem]) -> Bool {
        index(of: item, in: items) != nil
    }

    public func setFavorite(_ item: DailyItem, isFavorite: Bool) -> [DailyItem] {
        let stored = load()
        var items = stored
        if isFavorite {
            guard item.isPublishable, !Self.contains(item, in: items) else { return stored }
            items.insert(item, at: 0)
        } else {
            guard let index = Self.index(of: item, in: items) else { return stored }
            items.remove(at: index)
        }
        guard let data = try? JSONEncoder().encode(items) else { return stored }
        defaults.set(data, forKey: Self.key)
        return items
    }

    private static func index(of item: DailyItem, in items: [DailyItem]) -> Int? {
        items.firstIndex { $0.kind == item.kind && $0.id == item.id }
    }
}
