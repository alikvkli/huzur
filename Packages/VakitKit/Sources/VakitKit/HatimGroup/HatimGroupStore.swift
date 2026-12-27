import Foundation

public struct HatimGroupPendingRead: Codable, Equatable, Sendable {
    public let round: Int
    public let juz: Int
    public let read: Bool

    public init(round: Int, juz: Int, read: Bool) {
        self.round = round
        self.juz = juz
        self.read = read
    }
}

public struct HatimGroupEntry: Codable, Equatable, Identifiable, Sendable {
    /// Sunucudan son gelen durum.
    public var group: HatimGroup
    public var fetchedAt: Date
    /// Sırası korunur, cüz başına en çok 1 kayıt bulunur.
    public private(set) var pending: [HatimGroupPendingRead]

    public var id: String { group.id }

    /// Bekleyen çevrimdışı okuma işaretleri uygulanmış görünür durum; `completedRounds` tutarlıdır.
    public var visible: HatimGroup {
        guard !pending.isEmpty else { return group }
        var copy = group
        let wasComplete = copy.isComplete
        for item in pending where item.round == copy.round {
            guard let index = copy.juz.firstIndex(where: { $0.n == item.juz }),
                  copy.juz[index].memberId == copy.me
            else { continue }
            copy.juz[index].read = item.read
        }
        let nowComplete = copy.isComplete
        if wasComplete != nowComplete {
            let priorRounds = max(0, copy.completedRounds - (wasComplete ? 1 : 0))
            copy.completedRounds = priorRounds + (nowComplete ? 1 : 0)
        }
        return copy
    }

    public init(group: HatimGroup, fetchedAt: Date) {
        self.group = group
        self.fetchedAt = fetchedAt
        self.pending = []
    }

    private enum CodingKeys: String, CodingKey {
        case group, fetchedAt, pending
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decodedGroup = try c.decode(HatimGroup.self, forKey: .group)
        guard decodedGroup.hasValidServerInvariants else {
            throw DecodingError.dataCorruptedError(
                forKey: .group,
                in: c,
                debugDescription: "Geçersiz grup durumu"
            )
        }
        let decodedDate = try c.decode(Date.self, forKey: .fetchedAt)
        let rawPending = (try? c.decode([LossyElement<HatimGroupPendingRead>].self, forKey: .pending))?.compactMap(\.value) ?? []

        self.group = decodedGroup
        self.fetchedAt = decodedDate
        self.pending = []
        for item in rawPending where item.round == decodedGroup.round {
            queueRead(item.read, juz: item.juz)
        }
    }

    /// Yalnızca kendi cüzünü kuyruğa alır; sunucudaki hâle dönerse kuyruktan düşer.
    public mutating func queueRead(_ read: Bool, juz: Int) {
        guard let serverJuz = group.juz.first(where: { $0.n == juz }),
              serverJuz.memberId == group.me
        else { return }

        if read == serverJuz.read {
            pending.removeAll { $0.juz == juz }
            return
        }

        let item = HatimGroupPendingRead(round: group.round, juz: juz, read: read)
        if let existing = pending.firstIndex(where: { $0.juz == juz }) {
            pending[existing] = item
        } else {
            pending.append(item)
        }
    }

    /// Yeni durumu alır; tur değişmiş ya da cüz artık kendisinde değilse o kayıt düşer. Düşen cüzleri döner (HG-FR-061).
    public mutating func receive(_ incoming: HatimGroup, at date: Date) -> [Int] {
        guard incoming.id == group.id, incoming.version >= group.version else {
            return []
        }
        group = incoming
        fetchedAt = date

        guard !pending.isEmpty else { return [] }
        var kept: [HatimGroupPendingRead] = []
        var dropped: [Int] = []
        for item in pending {
            guard item.round == incoming.round,
                  let serverJuz = incoming.juz.first(where: { $0.n == item.juz }),
                  serverJuz.memberId == incoming.me
            else {
                dropped.append(item.juz)
                continue
            }
            if serverJuz.read != item.read {
                kept.append(item)
            }
        }
        pending = kept
        return dropped
    }

    /// Sunucuya başarıyla gönderilen okuma kaydını kuyruktan düşürür.
    public mutating func confirm(_ read: HatimGroupPendingRead) {
        pending.removeAll { $0 == read }
    }
}

public struct HatimGroupState: Codable, Equatable, Sendable {
    public var entries: [HatimGroupEntry]
    public var hasConsent: Bool

    public init(entries: [HatimGroupEntry] = [], hasConsent: Bool = false) {
        var seen = Set<String>()
        self.entries = entries.filter { seen.insert($0.id).inserted }
        self.hasConsent = hasConsent
    }

    private enum CodingKeys: String, CodingKey {
        case entries, hasConsent
    }

    /// Bozuk öğe diğer kayıtları etkilemez.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decodedEntries = (try? c.decode([LossyElement<HatimGroupEntry>].self, forKey: .entries))?.compactMap(\.value) ?? []
        let consent = (try? c.decode(Bool.self, forKey: .hasConsent)) ?? false
        self.init(entries: decodedEntries, hasConsent: consent)
    }
}

public struct HatimGroupStore: @unchecked Sendable {
    public static let key = "hatim.groups.v1"
    private let defaults: UserDefaults?

    public init(defaults: UserDefaults? = UserDefaults(suiteName: SettingsStore.appGroup)) {
        self.defaults = defaults
    }

    public func load() -> HatimGroupState {
        guard let data = defaults?.data(forKey: Self.key),
              let state = try? JSONDecoder().decode(HatimGroupState.self, from: data)
        else {
            return HatimGroupState()
        }
        return state
    }

    public func save(_ state: HatimGroupState) {
        if let data = try? JSONEncoder().encode(state) {
            defaults?.set(data, forKey: Self.key)
        }
    }
}

extension HatimGroup {
    var hasValidServerInvariants: Bool {
        juz.count == Hatim.juzCount
            && juz.enumerated().allSatisfy { index, item in item.n == index + 1 }
            && members.contains { $0.id == me }
    }
}
