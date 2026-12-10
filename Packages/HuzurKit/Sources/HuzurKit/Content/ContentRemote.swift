extension ContentRepository {
    public init(bundle: ContentBundle?) {
        var seen = Set<String>()
        let items = bundle?.items ?? []
        self.init(items: items.filter { seen.insert($0.id).inserted }.map(\.dailyItem))
    }
}
