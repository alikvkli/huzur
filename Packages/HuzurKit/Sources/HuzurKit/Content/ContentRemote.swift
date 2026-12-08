import Foundation

extension ContentRepository {
    /// Gömülü havuzla uzak `content` paketini `id` üzerinden birleştirir: aynı `id` uzak sürümle değişir, yeni `id`
    /// eklenir. Uzak paket öğe silemez. Yalnızca onaylı ve künyesi dolu öğeler alınır. (RC-FR-013, 032)
    public func merged(with bundle: ContentBundle?) -> ContentRepository {
        guard let bundle else { return self }
        var order: [String] = []
        var byId: [String: DailyItem] = [:]
        for item in items where byId[item.id] == nil {
            order.append(item.id)
            byId[item.id] = item
        }
        var replaced = Set<String>()
        for remote in bundle.items where remote.reviewed && !replaced.contains(remote.id) {
            if byId[remote.id] == nil { order.append(remote.id) }
            byId[remote.id] = remote.dailyItem
            replaced.insert(remote.id)
        }
        return ContentRepository(items: order.compactMap { byId[$0] })
    }
}
