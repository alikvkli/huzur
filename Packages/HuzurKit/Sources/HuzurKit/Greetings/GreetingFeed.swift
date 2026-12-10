import Foundation

/// Akışın kategori seçimi (TB-FR-010, 011).
public enum GreetingFilter: Sendable, Hashable {
    case all
    case category(String)
    /// `GreetingFavoritesStore.load()` kimlikleri.
    case favorites(Set<String>)
}

/// Bugün görünür tebriklerin filtrelenmiş ve sıralanmış hâli (sözleşme §9.2).
public struct GreetingFeed: Sendable, Equatable {
    /// "Bugün" Türkiye yerel takvim günüdür.
    public static let timeZone = TimeZone(identifier: "Europe/Istanbul")!
    static let fridayCategory = "cuma"

    /// Menü sırasıyla; "Tümü" ve "Favoriler" uygulamaya aittir, burada yoktur.
    public let categories: [GreetingsBundle.Category]
    private let today: CivilDate
    private let visible: [Greeting]

    public init(bundle: GreetingsBundle?, today: CivilDate) {
        categories = bundle?.categories ?? []
        self.today = today
        visible = (bundle?.items ?? []).filter { $0.isVisible(on: today) }.sorted(by: Self.precedes)
    }

    public init(bundle: GreetingsBundle?, now: Date) {
        self.init(bundle: bundle, today: CivilDate(now, timeZone: Self.timeZone))
    }

    public func items(_ filter: GreetingFilter = .all) -> [Greeting] {
        switch filter {
        case .all: visible
        case .category(let key): visible.filter { $0.category == key }
        case .favorites(let ids): visible.filter { ids.contains($0.id) }
        }
    }

    /// Ana sayfa öneri satırının açacağı kategori (sözleşme §9.3); satır yoksa `nil`.
    /// Bugünün tarihiyle işaretli tebrik, cuma kategorisinden önce gelir. Bayrak denetimi çağırandadır.
    public var suggestedCategory: String? {
        if let dated = visible.first(where: { $0.date == today }) { return dated.category }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Self.timeZone
        let noon = DateComponents(year: today.year, month: today.month, day: today.day, hour: 12)
        guard let date = calendar.date(from: noon), calendar.component(.weekday, from: date) == 6,
              visible.contains(where: { $0.category == Self.fridayCategory })
        else { return nil }
        return Self.fridayCategory
    }

    /// `sortOrder` artan, sonra `date` yeniden eskiye (`date` olmayan sonda), sonra `id`.
    private static func precedes(_ a: Greeting, _ b: Greeting) -> Bool {
        if a.sortOrder != b.sortOrder { return a.sortOrder < b.sortOrder }
        switch (a.date, b.date) {
        case let (x?, y?) where x != y: return x > y
        case (_?, nil): return true
        case (nil, _?): return false
        default: return a.id < b.id
        }
    }
}

/// İstemci tarafı sayfalayıcı (TB-FR-005). Kategori ya da paket değişince yeniden kurulur.
public struct GreetingPager: Sendable, Equatable {
    public static let pageSize = 20

    private let all: [Greeting]
    private var count: Int

    public init(_ all: [Greeting]) {
        self.all = all
        count = min(Self.pageSize, all.count)
    }

    /// Şu ana kadar yüklenen sayfalar.
    public var items: ArraySlice<Greeting> { all[..<count] }
    public var hasMore: Bool { count < all.count }

    /// Görünen öğe yüklenenlerin sonuna `threshold` kadar yaklaştıysa sonraki sayfayı ekler.
    @discardableResult
    public mutating func loadMoreIfNeeded(visible id: String, threshold: Int = 5) -> Bool {
        guard hasMore, let index = items.firstIndex(where: { $0.id == id }), index >= count - threshold
        else { return false }
        count = min(count + Self.pageSize, all.count)
        return true
    }

    /// `id`'den sonraki öğeler (henüz yüklenmemiş sayfa dahil); `GreetingFileStore.prefetch` için.
    public func upcoming(after id: String) -> ArraySlice<Greeting> {
        guard let index = all.firstIndex(where: { $0.id == id }) else { return [] }
        return all[(index + 1)...]
    }
}
