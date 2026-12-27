import Foundation
import Observation
import VakitKit

/// Katılınan hatim grupları (spec 022). Grubu olmayan kullanıcıda hiçbir istek atmaz (HG-FR-062).
@MainActor
@Observable
final class HatimGroupModel {
    static let groupLimit = 10

    private(set) var state: HatimGroupState
    private(set) var offline: Set<String> = []
    /// Sunucuda artık bulunmayan grubun adı; bir kez gösterilir.
    var goneName: String?
    /// Çevrimdışı konan ama artık kullanıcıda olmayan cüzler (HG-FR-061).
    var lostJuz: [String: [Int]] = [:]

    @ObservationIgnored private let service: (any HatimGroupService)?
    @ObservationIgnored private let store: HatimGroupStore
    @ObservationIgnored private let credentialStore: any HatimGroupCredentialStore
    @ObservationIgnored private var credentials: [HatimGroupCredential]
    @ObservationIgnored private var sending: Set<String> = []
    /// Canlı bağlantısı açık gruplar.
    @ObservationIgnored private var live: Set<String> = []
    /// İstek yoldayken değişen kararın son hâli; hızlı "Geri al" kaybolmasın.
    @ObservationIgnored private var wanted: [String: [Int: Bool]] = [:]
    /// Hatırlatmalar grup değişince yeniden kurulur.
    @ObservationIgnored var didChange: () -> Void = {}

    init(service: (any HatimGroupService)?, store: HatimGroupStore, credentialStore: any HatimGroupCredentialStore) {
        self.service = service
        self.store = store
        self.credentialStore = credentialStore
        (state, credentials) = Self.load(store, credentialStore)
    }

    private static func load(
        _ store: HatimGroupStore, _ credentialStore: any HatimGroupCredentialStore
    ) -> (HatimGroupState, [HatimGroupCredential]) {
        var state = store.load()
        let credentials = credentialStore.load()
        let known = Set(credentials.map(\.id))
        state.entries.removeAll { !known.contains($0.id) }
        // Yeniden kurulumda anahtar kalabilir; rıza o anahtar alınırken verilmiştir.
        if !credentials.isEmpty { state.hasConsent = true }
        return (state, credentials)
    }

    var isConfigured: Bool { service != nil }
    var groups: [HatimGroup] { state.entries.map(\.visible) }
    var canAdd: Bool { credentials.count < Self.groupLimit }

    func entry(_ id: String) -> HatimGroupEntry? { state.entries.first { $0.id == id } }
    func group(_ id: String) -> HatimGroup? { entry(id)?.visible }
    func group(code: String) -> HatimGroup? { groups.first { $0.code == code } }

    // MARK: - Yenileme

    func refreshAll() async {
        // Telefon ilk kez açılmadan arka planda başlatıldıysa anahtarlar o an okunamamıştır.
        if credentials.isEmpty { (state, credentials) = Self.load(store, credentialStore) }
        for credential in credentials { await refresh(credential.id) }
    }

    func refresh(_ id: String) async {
        guard let service, let credential = credential(id) else { return }
        await sendPending(id)
        do {
            if let group = try await service.fetch(credential, version: entry(id)?.group.version) {
                receive(group)
            } else {
                update(id) { $0.fetchedAt = AppClock.now }
            }
            offline.remove(id)
        } catch {
            note(error, for: id)
        }
    }

    /// Grup ekranı açık kaldıkça güncel tutar (HG-FR-062); görev iptal edilince bağlantı kapanır.
    func watch(_ id: String) async {
        async let polling: Void = poll(id)
        async let listening: Void = listen(id)
        _ = await (polling, listening)
    }

    /// Bağlantı yokken 30 saniyede bir, varken kaçan haber olmasın diye iki dakikada bir.
    private func poll(_ id: String) async {
        var turn = 0
        while !Task.isCancelled, credential(id) != nil {
            if !live.contains(id) || turn % 4 == 0 { await refresh(id) }
            turn += 1
            try? await Task.sleep(for: .seconds(30))
        }
    }

    private func listen(_ id: String) async {
        var delay = 2.0
        while !Task.isCancelled, let service, let credential = credential(id) {
            for await version in service.changes(credential) {
                live.insert(id)
                delay = 2
                // Bağlantı döndüyse grup değişmese de "bağlantı yok" uyarısı kalkar, bekleyen işaretler gider.
                if version > entry(id)?.group.version ?? 0 || offline.contains(id) { await refresh(id) }
            }
            let wasLive = live.remove(id) != nil
            if Task.isCancelled { return }
            // Gruptan çıkarılınca sunucu bağlantıyı kapatır; ekran bunu hemen öğrenir.
            if wasLive { await refresh(id) }
            // Sunucu yeniden başlayınca bütün telefonlar aynı anda dönmesin.
            try? await Task.sleep(for: .seconds(delay * .random(in: 0.7...1.3)))
            delay = min(delay * 2, 60)
        }
    }

    // MARK: - Kurma ve katılma

    func create(memberKey: String, name: String, nickname: String, startsOn: DayKey, term: HatimGroupTerm) async throws(HatimGroupError) -> String {
        guard let service else { throw .server }
        guard canAdd else { throw .tooManyGroups }
        state.hasConsent = true
        return add(try await service.create(memberKey: memberKey, name: name, nickname: nickname, startsOn: startsOn, term: term), memberKey)
    }

    func preview(code: String) async throws(HatimGroupError) -> HatimGroupPreview {
        guard let service else { throw .server }
        return try await service.preview(code: code)
    }

    func join(memberKey: String, code: String, nickname: String) async throws(HatimGroupError) -> String {
        guard let service else { throw .server }
        guard canAdd else { throw .tooManyGroups }
        state.hasConsent = true
        return add(try await service.join(memberKey: memberKey, code: code, nickname: nickname), memberKey)
    }

    private func add(_ group: HatimGroup, _ memberKey: String) -> String {
        credentials.removeAll { $0.id == group.id }
        credentials.append(HatimGroupCredential(id: group.id, memberKey: memberKey))
        credentialStore.save(credentials)
        receive(group)
        return group.id
    }

    // MARK: - Eylemler

    /// Kendi cüzünün işareti hemen görünür, bağlantı yoksa sonra gönderilir.
    func setRead(_ read: Bool, juz: Int, in id: String) {
        update(id) { $0.queueRead(read, juz: juz) }
        wanted[id, default: [:]][juz] = read
        Task { await sendPending(id) }
    }

    /// Hata yoksa `nil`. Hatayla gelen güncel durum da işlenir.
    @discardableResult
    func perform(_ action: HatimGroupAction, in id: String) async -> HatimGroupError? {
        guard let service, let credential = credential(id) else { return .gone }
        do {
            receive(try await service.perform(action, credential))
            offline.remove(id)
            return nil
        } catch {
            note(error, for: id)
            return error
        }
    }

    func leave(_ id: String, deleting: Bool) async -> HatimGroupError? {
        guard let service, let credential = credential(id) else { return .gone }
        do {
            if deleting { try await service.delete(credential) } else { try await service.leave(credential) }
        } catch .gone {
            // Zaten yok; yerel kayıt da kalkar.
        } catch {
            return error
        }
        forget(id)
        return nil
    }

    func report(_ reason: HatimGroupReportReason, in id: String) async -> HatimGroupError? {
        guard let service, let credential = credential(id) else { return .gone }
        do { try await service.report(reason, credential) } catch { return error }
        return nil
    }

    // MARK: - İç işler

    private func credential(_ id: String) -> HatimGroupCredential? { credentials.first { $0.id == id } }

    private func sendPending(_ id: String) async {
        guard let service, let credential = credential(id), sending.insert(id).inserted else { return }
        defer { sending.remove(id) }
        while let next = entry(id)?.pending.first {
            do {
                let group = try await service.perform(.setRead(next.read, juz: next.juz, round: next.round), credential)
                update(id) { $0.confirm(next) }
                receive(group)
                offline.remove(id)
            } catch .ownerOnly, .juzTaken, .staleRound, .juzRead {
                update(id) { $0.confirm(next) }
                if next.read { lostJuz[id, default: []].append(next.juz) }
                wanted[id]?[next.juz] = nil
                continue
            } catch {
                note(error, for: id)
                return
            }
            if let last = wanted[id]?[next.juz], last != next.read {
                update(id) { $0.queueRead(last, juz: next.juz) }
            } else {
                wanted[id]?[next.juz] = nil
            }
        }
    }

    private func receive(_ group: HatimGroup) {
        if entry(group.id) == nil {
            state.entries.append(HatimGroupEntry(group: group, fetchedAt: AppClock.now))
            save()
        } else {
            var lost: [Int] = []
            update(group.id) { lost = $0.receive(group, at: AppClock.now) }
            if !lost.isEmpty { lostJuz[group.id, default: []] += lost }
        }
    }

    private func note(_ error: HatimGroupError, for id: String) {
        switch error {
        case .gone:
            goneName = entry(id)?.group.name
            forget(id)
        case .juzTaken(_, let group), .juzRead(let group), .staleRound(let group):
            receive(group)
        case .offline:
            offline.insert(id)
        default:
            break
        }
    }

    private func forget(_ id: String) {
        credentials.removeAll { $0.id == id }
        credentialStore.save(credentials)
        state.entries.removeAll { $0.id == id }
        // Son gruptan ayrılmak rızayı geri alır; sonraki grupta açıklama yeniden görünür (HG-NFR-002).
        if credentials.isEmpty { state.hasConsent = false }
        offline.remove(id)
        wanted[id] = nil
        save()
    }

    private func update(_ id: String, _ edit: (inout HatimGroupEntry) -> Void) {
        guard let index = state.entries.firstIndex(where: { $0.id == id }) else { return }
        var entry = state.entries[index]
        edit(&entry)
        let old = state.entries[index]
        guard entry != old else { return }
        state.entries[index] = entry
        // Yalnızca "son güncelleme" değiştiyse bildirimler yeniden kurulmaz.
        save(planChanged: entry.visible != old.visible)
    }

    private func save(planChanged: Bool = true) {
        store.save(state)
        if planChanged { didChange() }
    }
}

extension HatimGroupError {
    /// Kullanıcıya gösterilen tek cümle. `group`, cüzü kimin aldığını yazmak içindir (HG-FR-011).
    var message: String {
        switch self {
        case .gone: return PanelText.string("Bu grup artık yok ya da gruptan çıkarıldınız.")
        case .invalidCode: return PanelText.string("Bu davet kodu geçerli değil. Yeni bir davet isteyin.")
        case .founderOnly: return PanelText.string("Bunu yalnızca kurucu yapabilir.")
        case .ownerOnly: return PanelText.string("Bu cüz artık sizde değil.")
        case .juzTaken(let taken, let group):
            if taken.count == 1, let juz = taken.first,
               let owner = group.juz.first(where: { $0.n == juz })?.memberId, let name = group.nickname(of: owner) {
                return PanelText.string("\(juz). cüzü az önce \(name) aldı.", arguments: [.integer(juz), .text(name)])
            }
            let list = taken.hatimList
            return PanelText.string("\(list). cüz az önce alındı.", arguments: [.text(list)])
        case .juzRead: return PanelText.string("Bu cüz az önce okundu.")
        case .staleRound: return PanelText.string("Yeni tur başladı. Liste güncellendi.")
        case .nicknameTaken: return PanelText.string("Bu ad grupta kullanılıyor. Başka bir ad yazın.")
        case .groupFull: return PanelText.string("Grup dolu. En fazla 100 kişi katılabilir.")
        case .tooManyGroups: return PanelText.string("En fazla 10 grupta olabilirsiniz. Yeni bir grup için önce birinden ayrılın.")
        case .founderMustTransfer: return PanelText.string("Ayrılmadan önce kuruculuğu devredin.")
        case .roundActive: return PanelText.string("Bu tur henüz bitmedi.")
        case .textRejected: return PanelText.string("Bu ad kullanılamıyor. Yalnızca harf, rakam ve boşluk deneyin.")
        case .rateLimited: return PanelText.string("Çok fazla deneme yapıldı. Biraz sonra yeniden deneyin.")
        case .offline: return PanelText.string("Bağlantı yok. İnternete bağlanıp yeniden deneyin.")
        case .server: return PanelText.string("Bir sorun oluştu. Yeniden deneyin.")
        }
    }
}

extension Collection where Element == Int {
    /// "7 ve 15"; ardına ". cüz" gelir.
    var hatimList: String { ListFormatter.localizedString(byJoining: sorted().map(String.init)) }
}
