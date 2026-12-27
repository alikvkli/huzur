import Foundation

/// Sunucudaki grup durumu (sözleşme §11.2).
public struct HatimGroup: Codable, Equatable, Identifiable, Sendable {
    public struct Member: Codable, Equatable, Identifiable, Sendable {
        public let id: String
        public var nickname: String

        public init(id: String, nickname: String) {
            self.id = id
            self.nickname = nickname
        }
    }

    public struct Juz: Codable, Equatable, Identifiable, Sendable {
        public let n: Int
        public var memberId: String?
        public var read: Bool
        public var given: Bool
        public var id: Int { n }
        /// Ayrılmış üyenin okuduğu cüz sahipsizdir ama boş değildir.
        public var isFree: Bool { memberId == nil && !read }

        public init(n: Int, memberId: String? = nil, read: Bool = false, given: Bool = false) {
            self.n = n
            self.memberId = memberId
            self.read = read
            self.given = given
        }
    }

    public let id: String
    public var version: Int
    public var name: String
    public var code: String
    public var round: Int
    public var startsOn: DayKey
    public var term: HatimGroupTerm
    public var completedRounds: Int
    public var me: String
    public var founder: String
    public var members: [Member]
    public var juz: [Juz]

    public init(
        id: String, version: Int, name: String, code: String, round: Int, startsOn: DayKey, term: HatimGroupTerm,
        completedRounds: Int, me: String, founder: String, members: [Member], juz: [Juz]
    ) {
        self.id = id
        self.version = version
        self.name = name
        self.code = code
        self.round = round
        self.startsOn = startsOn
        self.term = term
        self.completedRounds = completedRounds
        self.me = me
        self.founder = founder
        self.members = members
        self.juz = juz
    }

    public var isFounder: Bool { me == founder }
    public var readCount: Int { juz.count(where: \.read) }
    public var isComplete: Bool { readCount == Hatim.juzCount }
    public var freeJuz: [Int] { juz.filter(\.isFree).map(\.n) }
    public func juz(of member: String) -> [Juz] { juz.filter { $0.memberId == member } }
    public func unread(of member: String) -> [Int] { juz(of: member).filter { !$0.read }.map(\.n) }
    public func nickname(of member: String) -> String? { members.first { $0.id == member }?.nickname }
}

/// Turun süresi. Haftalık ve aylık istemcide `until`'e çevrilir.
public enum HatimGroupTerm: Equatable, Sendable {
    case ramadan(hijriYear: Int)
    case until(DayKey)
    case open
}

public struct HatimGroupPreview: Codable, Equatable, Sendable {
    public let name: String
    public let startsOn: DayKey
    public let term: HatimGroupTerm
    public let memberCount: Int

    public init(name: String, startsOn: DayKey, term: HatimGroupTerm, memberCount: Int) {
        self.name = name
        self.startsOn = startsOn
        self.term = term
        self.memberCount = memberCount
    }
}

/// Grubun cihazdaki kimliği: adres ve yalnızca o gruba ait anahtar. Anahtar Zinciri'nde durur (HG-NFR-003).
public struct HatimGroupCredential: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let memberKey: String

    public init(id: String, memberKey: String) {
        self.id = id
        self.memberKey = memberKey
    }
}

public enum HatimGroupError: Error, Equatable, Sendable {
    /// Grup silinmiş ya da kullanıcı çıkarılmış; ikisi ayırt edilemez.
    case gone
    case invalidCode
    case founderOnly
    case ownerOnly
    case juzTaken([Int], HatimGroup)
    case juzRead(HatimGroup)
    case staleRound(HatimGroup)
    case nicknameTaken
    case groupFull
    /// Bu cihaz en fazla grup sayısına ulaştı; istek gönderilmez.
    case tooManyGroups
    case founderMustTransfer
    case roundActive
    /// `name` ya da `nickname` kabul edilmedi.
    case textRejected(field: String)
    case rateLimited(retryAfter: Int?)
    case offline
    /// Beklenmeyen yanıt ya da sunucu hatası.
    case server
}

public enum HatimGroupReportReason: String, Codable, CaseIterable, Sendable {
    case name, nickname, other
}

/// Sözleşme §11.3 uçları. Her değişiklik güncel durumu döner.
public protocol HatimGroupService: Sendable {
    func create(memberKey: String, name: String, nickname: String, startsOn: DayKey, term: HatimGroupTerm) async throws(HatimGroupError) -> HatimGroup
    func preview(code: String) async throws(HatimGroupError) -> HatimGroupPreview
    func join(memberKey: String, code: String, nickname: String) async throws(HatimGroupError) -> HatimGroup
    /// `version` güncelse `nil`.
    func fetch(_ credential: HatimGroupCredential, version: Int?) async throws(HatimGroupError) -> HatimGroup?
    func perform(_ action: HatimGroupAction, _ credential: HatimGroupCredential) async throws(HatimGroupError) -> HatimGroup
    func leave(_ credential: HatimGroupCredential) async throws(HatimGroupError)
    func delete(_ credential: HatimGroupCredential) async throws(HatimGroupError)
    func report(_ reason: HatimGroupReportReason, _ credential: HatimGroupCredential) async throws(HatimGroupError)
    /// Grup her değiştiğinde yeni sürüm (sözleşme §11.10). Bağlantı kurulamaz ya da koparsa akış biter.
    func changes(_ credential: HatimGroupCredential) -> AsyncStream<Int>
}

public enum HatimGroupAction: Equatable, Sendable {
    /// `member` `nil` ise kullanıcının kendisi.
    case claim(juz: [Int], member: String?, round: Int)
    case transfer(juz: Int, member: String, round: Int)
    case release(juz: Int, round: Int)
    case setRead(Bool, juz: Int, round: Int)
    case startRound(from: Int, startsOn: DayKey, term: HatimGroupTerm)
    /// `nil` alan değişmez.
    case edit(name: String?, term: HatimGroupTerm?)
    case renewCode
    case rename(String)
    case remove(member: String)
    case transferFounder(member: String)
}

extension HatimGroupTerm: Codable {
    private enum CodingKeys: String, CodingKey { case kind, endsOn, hijriYear }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        switch try c.decode(String.self, forKey: .kind) {
        case "ramadan": self = .ramadan(hijriYear: try c.decode(Int.self, forKey: .hijriYear))
        case "until": self = .until(try c.decode(DayKey.self, forKey: .endsOn))
        case "open": self = .open
        case let kind: throw DecodingError.dataCorruptedError(forKey: .kind, in: c, debugDescription: "Bilinmeyen süre: \(kind)")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .ramadan(let year):
            try c.encode("ramadan", forKey: .kind)
            try c.encode(year, forKey: .hijriYear)
        case .until(let end):
            try c.encode("until", forKey: .kind)
            try c.encode(end, forKey: .endsOn)
        case .open:
            try c.encode("open", forKey: .kind)
        }
    }
}
