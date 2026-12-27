#if DEBUG
import Foundation
import VakitKit

/// UI testleri ve ekran görüntüleri için bellekte duran sunucu; ağ isteği atmaz.
/// `-uiTestHatimGroup founder|member|complete|expired` hazır grup verir, `-uiTestHatimGroupOffline` bağlantıyı keser.
actor HatimGroupFixture: HatimGroupService {
    static let service = HatimGroupFixture()
    static let inviteCode = "EKF7K2M9"
    static let sample = HatimGroupCredential(id: "00000000-0000-0000-0000-000000000022", memberKey: String(repeating: "A", count: 43))

    private static func argument(_ name: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: name), args.indices.contains(index + 1) else { return nil }
        return args[index + 1]
    }

    private static let scenario = argument("-uiTestHatimGroup")
    private static let isOffline = ProcessInfo.processInfo.arguments.contains("-uiTestHatimGroupOffline")

    static var credentials: HatimGroupMemoryCredentials {
        HatimGroupMemoryCredentials(scenario == nil ? [] : [sample])
    }

    /// Kayıtlı durum; çevrimdışı senaryoda ekran bununla açılır.
    static func seed(_ store: HatimGroupStore) {
        guard scenario != nil else { return }
        store.save(HatimGroupState(entries: [HatimGroupEntry(group: makeSample(), fetchedAt: AppClock.now)], hasConsent: true))
    }

    private var group: HatimGroup? = scenario == nil ? nil : makeSample()

    private static func makeSample() -> HatimGroup {
        let members = [("m1", "Ayşe"), ("m2", "Mehmet"), ("m3", "Zeynep"), ("m4", "Hasan"), ("m5", "Fatma"), ("m6", "Ömer")]
        let owners: [String: ClosedRange<Int>] = ["m2": 1...6, "m3": 7...12, "m1": 13...16, "m4": 17...21, "m5": 22...25]
        let complete = scenario == "complete"
        let juz = (1...30).map { n -> HatimGroup.Juz in
            let owner = owners.first { $0.value.contains(n) }?.key ?? (complete ? "m6" : nil)
            return HatimGroup.Juz(n: n, memberId: owner, read: complete || n <= 13 && n != 6 && n != 11, given: n == 15)
        }
        let today = DayKey(date: AppClock.now, timeZone: TimeZone(identifier: "Europe/Istanbul") ?? .current)
        return HatimGroup(
            id: sample.id, version: 1, name: "Aile hatmi", code: inviteCode, round: complete ? 2 : 1,
            startsOn: today.adding(days: -11), term: .until(today.adding(days: scenario == "expired" ? -1 : 18)),
            completedRounds: complete ? 2 : 0, me: "m1", founder: scenario == "member" ? "m2" : "m1",
            members: members.map { .init(id: $0.0, nickname: $0.1) }, juz: juz)
    }

    private func current() throws(HatimGroupError) -> HatimGroup {
        if Self.isOffline { throw .offline }
        guard let group else { throw .gone }
        return group
    }

    private func store(_ value: HatimGroup) -> HatimGroup {
        var value = value
        value.version += 1
        group = value
        return value
    }

    func create(memberKey: String, name: String, nickname: String, startsOn: DayKey, term: HatimGroupTerm) async throws(HatimGroupError) -> HatimGroup {
        if Self.isOffline { throw .offline }
        return store(HatimGroup(
            id: Self.sample.id, version: 0, name: name, code: Self.inviteCode, round: 1, startsOn: startsOn, term: term,
            completedRounds: 0, me: "m1", founder: "m1", members: [.init(id: "m1", nickname: nickname)],
            juz: (1...30).map { HatimGroup.Juz(n: $0) }))
    }

    func preview(code: String) async throws(HatimGroupError) -> HatimGroupPreview {
        if Self.isOffline { throw .offline }
        guard code == Self.inviteCode else { throw .invalidCode }
        let sample = group ?? Self.makeSample()
        return HatimGroupPreview(name: sample.name, startsOn: sample.startsOn, term: sample.term, memberCount: sample.members.count)
    }

    func join(memberKey: String, code: String, nickname: String) async throws(HatimGroupError) -> HatimGroup {
        _ = try await preview(code: code)
        var value = group ?? Self.makeSample()
        if value.members.contains(where: { $0.nickname.lowercased() == nickname.lowercased() }) { throw .nicknameTaken }
        value.members.append(.init(id: "m9", nickname: nickname))
        value.me = "m9"
        return store(value)
    }

    func fetch(_ credential: HatimGroupCredential, version: Int?) async throws(HatimGroupError) -> HatimGroup? {
        let value = try current()
        return value.version == version ? nil : value
    }

    func perform(_ action: HatimGroupAction, _ credential: HatimGroupCredential) async throws(HatimGroupError) -> HatimGroup {
        var value = try current()
        let me = value.me
        func edit(_ n: Int, _ change: (inout HatimGroup.Juz) -> Void) { change(&value.juz[n - 1]) }
        switch action {
        case .claim(let juz, let member, _):
            let taken = juz.filter { !value.juz[$0 - 1].isFree }
            if !taken.isEmpty { throw .juzTaken(taken, value) }
            for n in juz { edit(n) { $0.memberId = member ?? me; $0.given = member != nil } }
        case .transfer(let n, let member, _): edit(n) { $0.memberId = member; $0.given = true }
        case .release(let n, _): edit(n) { $0.memberId = nil; $0.given = false }
        case .setRead(let read, let n, _): edit(n) { $0.read = read }
        case .startRound(_, let startsOn, let term):
            value.round += 1
            value.startsOn = startsOn
            value.term = term
            value.juz = (1...30).map { HatimGroup.Juz(n: $0) }
        case .edit(let name, let term):
            if let name { value.name = name }
            if let term { value.term = term }
        case .renewCode: value.code = "YENG7K2M"
        case .rename(let name): value.members = value.members.map { $0.id == value.me ? .init(id: $0.id, nickname: name) : $0 }
        case .remove(let member):
            value.members.removeAll { $0.id == member }
            for n in 1...30 where value.juz[n - 1].memberId == member { edit(n) { $0.memberId = nil; $0.given = false } }
        case .transferFounder(let member): value.founder = member
        }
        if value.isComplete, case .setRead = action { value.completedRounds += 1 }
        return store(value)
    }

    func leave(_ credential: HatimGroupCredential) async throws(HatimGroupError) { _ = try current(); group = nil }
    func delete(_ credential: HatimGroupCredential) async throws(HatimGroupError) { _ = try current(); group = nil }
    func report(_ reason: HatimGroupReportReason, _ credential: HatimGroupCredential) async throws(HatimGroupError) { _ = try current() }
    nonisolated func changes(_ credential: HatimGroupCredential) -> AsyncStream<Int> { AsyncStream { $0.finish() } }
}
#endif
