import Foundation
import Synchronization
import Testing
import VakitKit
@testable import Vakit

/// HG-FR-062: açık grup ekranı canlı haberle hemen, bağlantı yokken aralıklı güncellenir.
@MainActor
@Suite("Hatim grubu: açık ekran")
struct HatimGroupWatchTests {
    private final class Service: HatimGroupService {
        struct State {
            var group: HatimGroup?
            var fetches = 0
            var live: AsyncStream<Int>.Continuation?
            var isClosed = false
            var isOffline = false
        }
        let state: Mutex<State>

        init(_ group: HatimGroup) { state = Mutex(State(group: group)) }

        func changes(_ credential: HatimGroupCredential) -> AsyncStream<Int> {
            AsyncStream { stream in
                stream.onTermination = { _ in self.state.withLock { $0.isClosed = true } }
                self.state.withLock { $0.live = stream }
            }
        }
        func fetch(_ credential: HatimGroupCredential, version: Int?) async throws(HatimGroupError) -> HatimGroup? {
            let (group, isOffline) = state.withLock { $0.fetches += 1; return ($0.group, $0.isOffline) }
            if isOffline { throw .offline }
            guard let group else { throw .gone }
            return group.version == version ? nil : group
        }
        func create(memberKey: String, name: String, nickname: String, startsOn: DayKey, term: HatimGroupTerm) async throws(HatimGroupError) -> HatimGroup { throw .server }
        func preview(code: String) async throws(HatimGroupError) -> HatimGroupPreview { throw .server }
        func join(memberKey: String, code: String, nickname: String) async throws(HatimGroupError) -> HatimGroup { throw .server }
        func perform(_ action: HatimGroupAction, _ credential: HatimGroupCredential) async throws(HatimGroupError) -> HatimGroup { throw .server }
        func leave(_ credential: HatimGroupCredential) async throws(HatimGroupError) {}
        func delete(_ credential: HatimGroupCredential) async throws(HatimGroupError) {}
        func report(_ reason: HatimGroupReportReason, _ credential: HatimGroupCredential) async throws(HatimGroupError) {}
    }

    private static func group(version: Int) -> HatimGroup {
        HatimGroup(id: "g", version: version, name: "Aile", code: "K7RM4XPA", round: 1, startsOn: DayKey(year: 2027, month: 1, day: 1),
                   term: .open, completedRounds: 0, me: "m1", founder: "m1", members: [.init(id: "m1", nickname: "Ayşe")],
                   juz: (1...30).map { HatimGroup.Juz(n: $0) })
    }

    private func until(_ condition: () -> Bool) async throws {
        for _ in 0..<500 where !condition() { try await Task.sleep(for: .milliseconds(10)) }
        try #require(condition())
    }

    @Test("Canlı haber durumu hemen getirir, aynı sürüm istek atmaz, üyelik bitince grup kalkar")
    func liveChanges() async throws {
        let service = Service(Self.group(version: 1))
        let defaults = try #require(UserDefaults(suiteName: "HatimGroupWatchTests-\(UUID().uuidString)"))
        let store = HatimGroupStore(defaults: defaults)
        store.save(HatimGroupState(entries: [HatimGroupEntry(group: Self.group(version: 1), fetchedAt: .now)], hasConsent: true))
        let model = HatimGroupModel(service: service, store: store,
                                    credentialStore: HatimGroupMemoryCredentials([HatimGroupCredential(id: "g", memberKey: "k")]))
        let screen = Task { await model.watch("g") }
        try await until { service.state.withLock { $0.fetches == 1 && $0.live != nil } }

        // Açılıştaki güncel sürüm yeni istek doğurmaz.
        service.state.withLock { _ = $0.live?.yield(1) }
        service.state.withLock { $0.group = Self.group(version: 2); _ = $0.live?.yield(2) }
        try await until { model.group("g")?.version == 2 }
        #expect(service.state.withLock { $0.fetches } == 2)

        // Çıkarılan üyenin bağlantısı kapanır, ekran bunu beklemeden öğrenir.
        service.state.withLock { $0.group = nil }
        service.state.withLock { $0.live }?.finish()
        try await until { model.group("g") == nil }
        #expect(model.goneName == "Aile")
        screen.cancel()
        await screen.value
    }

    @Test("Bağlantı geri gelince sürüm aynı olsa da çevrimdışı uyarısı hemen kalkar")
    func reconnecting() async throws {
        let service = Service(Self.group(version: 1))
        service.state.withLock { $0.isOffline = true }
        let defaults = try #require(UserDefaults(suiteName: "HatimGroupWatchTests-\(UUID().uuidString)"))
        let store = HatimGroupStore(defaults: defaults)
        store.save(HatimGroupState(entries: [HatimGroupEntry(group: Self.group(version: 1), fetchedAt: .now)], hasConsent: true))
        let model = HatimGroupModel(service: service, store: store,
                                    credentialStore: HatimGroupMemoryCredentials([HatimGroupCredential(id: "g", memberKey: "k")]))
        let screen = Task { await model.watch("g") }
        try await until { model.offline.contains("g") && service.state.withLock { $0.live != nil } }

        service.state.withLock { $0.isOffline = false; _ = $0.live?.yield(1) }
        try await until { !model.offline.contains("g") }
        #expect(service.state.withLock { $0.fetches } == 2)
        screen.cancel()
        await screen.value
    }

    @Test("Ekran kapanınca bağlantı bırakılır")
    func cancelling() async throws {
        let service = Service(Self.group(version: 1))
        let defaults = try #require(UserDefaults(suiteName: "HatimGroupWatchTests-\(UUID().uuidString)"))
        let model = HatimGroupModel(service: service, store: HatimGroupStore(defaults: defaults),
                                    credentialStore: HatimGroupMemoryCredentials([HatimGroupCredential(id: "g", memberKey: "k")]))
        let screen = Task { await model.watch("g") }
        try await until { service.state.withLock { $0.live != nil } }
        screen.cancel()
        await screen.value
        #expect(service.state.withLock { $0.isClosed })
    }
}
