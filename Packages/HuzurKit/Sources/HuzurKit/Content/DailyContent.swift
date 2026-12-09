import Foundation

/// Ayet veya hadis. (FR-030…FR-033, Anayasa III)
public struct DailyItem: Codable, Sendable, Hashable, Identifiable {
    public enum Kind: String, Codable, Sendable { case ayet, hadis }

    public let id: String
    public let kind: Kind
    public let text: String
    /// Ayet için "Bakara 2:286", hadis için "Buhârî, Îmân 4" gibi künye. Zorunlu.
    public let reference: String
    /// İlmi kontrolden geçti mi? `false` ise asla gösterilmez. (FR-033)
    public let reviewed: Bool

    public init(id: String, kind: Kind, text: String, reference: String, reviewed: Bool) {
        self.id = id
        self.kind = kind
        self.text = text
        self.reference = reference
        self.reviewed = reviewed
    }

    public var title: String { kind == .ayet ? String(localized: "Günün Ayeti") : String(localized: "Günün Hadisi") }

    public var shareText: String { "\(text)\n\(reference)" }

    var isPublishable: Bool {
        reviewed && !reference.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// Metnin verilen karakter sınırına kesilmeden sığıp sığmadığını döner. (UX-FR-033)
    public func fits(maxCharacters: Int) -> Bool {
        text.count <= maxCharacters
    }
}

/// İçerik kaynağı. Yalnızca onaylı ve künyesi dolu öğeleri sunar.
public struct ContentRepository: Sendable {
    public let items: [DailyItem]

    public init(items: [DailyItem]) {
        self.items = items.filter(\.isPublishable)
    }

    /// Paket içindeki `content_tr.json` dosyasından yükler.
    public static func bundled() throws -> ContentRepository {
        guard let url = Bundle.module.url(forResource: "content_tr", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let data = try Data(contentsOf: url)
        return ContentRepository(items: try JSONDecoder().decode([DailyItem].self, from: data))
    }

    public func items(of kind: DailyItem.Kind) -> [DailyItem] {
        items.filter { $0.kind == kind }.sorted { $0.id < $1.id }
    }
}

/// Güne göre deterministik ve havuz boyunca tekrarsız seçim. (FR-030, AC-4)
///
/// Gün indeksi `d` için seçim `(d * stride + seed) mod n`'dir. `stride` ile `n` aralarında
/// asal olduğundan ardışık `n` gün boyunca her öğe tam bir kez seçilir.
public struct DailyContentSelector: Sendable {
    public let repository: ContentRepository
    /// Cihaza özel tuz; aynı gün farklı cihazlarda farklı içerik görülebilsin diye.
    public let seed: Int
    public let timeZone: TimeZone

    public init(repository: ContentRepository, seed: Int = 0, timeZone: TimeZone = .current) {
        self.repository = repository
        self.seed = seed
        self.timeZone = timeZone
    }

    public func item(_ kind: DailyItem.Kind, on date: Date) -> DailyItem? {
        let pool = repository.items(of: kind)
        guard !pool.isEmpty else { return nil }
        let n = pool.count
        let d = ((dayIndex(date) % n) + n) % n
        let s = ((seed % n) + n) % n
        let index = (d * Self.stride(for: n) + s) % n
        return pool[index]
    }

    func dayIndex(_ date: Date) -> Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let ymd = cal.dateComponents([.year, .month, .day], from: date)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let epoch = utc.date(from: DateComponents(year: 2000, month: 1, day: 1))!
        let target = utc.date(from: DateComponents(year: ymd.year, month: ymd.month, day: ymd.day))!
        return utc.dateComponents([.day], from: epoch, to: target).day!
    }

    static func stride(for n: Int) -> Int {
        var s = 97
        while gcd(s, n) != 1 { s += 1 }
        return s
    }

    private static func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
}
