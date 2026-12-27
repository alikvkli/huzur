import Foundation
import Testing
import VakitKit

@Suite("Hatim Grubu Çekirdek Testleri (#230)")
struct HatimGroupTests {
    private let start = DayKey(year: 2027, month: 2, day: 8)
    private let zone = TimeZone(identifier: "Europe/Istanbul")!

    private func calendar(_ length: Int = 30) -> RamadanCalendar {
        let first = CivilDate(start)
        return RamadanCalendar(bundled: [
            RamadanPeriod(hijriYear: 1448, start: first, end: first.adding(days: length - 1), source: .remote)
        ])
    }

    private static func makeJuz(
        owners: [Int: String] = [:],
        read: Set<Int> = [],
        given: Set<Int> = []
    ) -> [HatimGroup.Juz] {
        (1...30).map { n in
            HatimGroup.Juz(n: n, memberId: owners[n], read: read.contains(n), given: given.contains(n))
        }
    }

    private func makeGroup(
        id: String = "g1",
        version: Int = 1,
        name: String = "Aile hatmi",
        code: String = "K7RM4XPA",
        round: Int = 1,
        term: HatimGroupTerm = .open,
        completedRounds: Int = 0,
        me: String = "m1",
        founder: String = "m1",
        members: [HatimGroup.Member] = [
            .init(id: "m1", nickname: "Ayşe"),
            .init(id: "m2", nickname: "Mehmet"),
        ],
        juz: [HatimGroup.Juz]? = nil
    ) -> HatimGroup {
        HatimGroup(
            id: id,
            version: version,
            name: name,
            code: code,
            round: round,
            startsOn: start,
            term: term,
            completedRounds: completedRounds,
            me: me,
            founder: founder,
            members: members,
            juz: juz ?? Self.makeJuz(owners: [1: "m1", 2: "m1", 3: "m2"], read: [1])
        )
    }

    // MARK: - 2. HatimGroupInvite

    @Test("Davet kodu normalize etme, Türkçe yerel, görüntüleme ve bağlantı")
    func inviteNormalizationAndURLs() throws {
        #expect(HatimGroupInvite.normalize("K7RM4XPA") == "K7RM4XPA")
        #expect(HatimGroupInvite.normalize("  k7rm - 4xpa \n\t") == "K7RM4XPA")
        #expect(HatimGroupInvite.display("k7rm4xpa") == "K7RM 4XPA")

        // Alfabe: ABCDEFGHJKMNPQRSTUVWXYZ23456789 (0, 1, I, L, O yok)
        #expect(HatimGroupInvite.normalize("ABCDEFGH") == "ABCDEFGH")
        #expect(HatimGroupInvite.normalize("JKMNPQRS") == "JKMNPQRS")
        #expect(HatimGroupInvite.normalize("TUVWXYZ2") == "TUVWXYZ2")
        #expect(HatimGroupInvite.normalize("3456789A") == "3456789A")

        // Türkçe yerel ve yasaklı karakterler: i, ı, İ, I, l, L, o, O, 0, 1
        for bad in [
            "", "K7RM4XP", "K7RM4XPAA",
            "K7RM4XP0", "K7RM4XP1", "K7RM4XPI", "K7RM4XPL", "K7RM4XPO",
            "k7rm4xpi", "k7rm4xpı", "K7RM4XPİ", "k7rm4xpl", "k7rm4xpo",
            "K7RM_4XP", "#K7RM4XPA",
        ] {
            #expect(HatimGroupInvite.normalize(bad) == nil, "Reddedilmeli: \(bad)")
        }

        // Bağlantı üretimi ve çözümü
        let generated = HatimGroupInvite.url(code: "K7RM4XPA")
        #expect(generated.absoluteString == "https://app.huzur.cloudkit.com.tr/hatim/#K7RM4XPA")
        #expect(HatimGroupInvite.code(from: generated) == "K7RM4XPA")

        for validURL in [
            "https://app.huzur.cloudkit.com.tr/hatim/#K7RM4XPA",
            "https://app.huzur.cloudkit.com.tr/hatim#k7rm-4xpa",
            "HTTPS://APP.HUZUR.CLOUDKIT.COM.TR/hatim/#k7rm4xpa",
            "  https://app.huzur.cloudkit.com.tr/hatim/#K7RM%204XPA  ",
        ] {
            #expect(HatimGroupInvite.normalize(validURL) == "K7RM4XPA", "Kabul edilmeli: \(validURL)")
        }

        for invalidURL in [
            "http://app.huzur.cloudkit.com.tr/hatim/#K7RM4XPA",
            "vakit://app.huzur.cloudkit.com.tr/hatim/#K7RM4XPA",
            "https://huzur.cloudkit.com.tr/hatim/#K7RM4XPA",
            "https://evil.example.com/hatim/#K7RM4XPA",
            "https://app.huzur.cloudkit.com.tr:8443/hatim/#K7RM4XPA",
            "https://user@app.huzur.cloudkit.com.tr/hatim/#K7RM4XPA",
            "https://app.huzur.cloudkit.com.tr/gizlilik/#K7RM4XPA",
            "https://app.huzur.cloudkit.com.tr/hatim/detay#K7RM4XPA",
            "https://app.huzur.cloudkit.com.tr/hatim/K7RM4XPA",
            "https://app.huzur.cloudkit.com.tr/hatim/?code=K7RM4XPA",
            "https://app.huzur.cloudkit.com.tr/hatim/",
            "https://app.huzur.cloudkit.com.tr/hatim/#K7RM4XPI",
        ] {
            #expect(HatimGroupInvite.normalize(invalidURL) == nil, "Reddedilmeli: \(invalidURL)")
            if let parsed = URL(string: invalidURL.trimmingCharacters(in: .whitespaces)) {
                #expect(HatimGroupInvite.code(from: parsed) == nil, "code(from:) reddetmeli: \(invalidURL)")
            }
        }
    }

    @Test("Üye anahtarı 32 rastgele bayt, 43 karakter dolgusuz base64url")
    func memberKeyGeneration() throws {
        let first = HatimGroupInvite.makeMemberKey()
        let second = HatimGroupInvite.makeMemberKey()
        #expect(first != second)
        for key in [first, second] {
            #expect(key.count == 43)
            #expect(key.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") })
            let base64 = key
                .replacingOccurrences(of: "-", with: "+")
                .replacingOccurrences(of: "_", with: "/") + "="
            let decoded = try #require(Data(base64Encoded: base64))
            #expect(decoded.count == 32)
        }
    }

    // MARK: - 3. HatimGroupText

    @Test("Metin temizleme ve doğrulama (§11.1)")
    func textCleaningAndValidation() {
        #expect(HatimGroupText.nameLimit == 40)
        #expect(HatimGroupText.nicknameLimit == 20)

        // Boşluk daraltma ve NFC dönüşümü
        #expect(HatimGroupText.clean("  Aile   hatmi \n ", limit: HatimGroupText.nameLimit) == "Aile hatmi")
        let decomposed = "Ays\u{0327}e’nin   1.  Hatmi"
        let cleaned = HatimGroupText.clean(decomposed, limit: HatimGroupText.nameLimit)
        #expect(cleaned == "Ayşe’nin 1. Hatmi")
        #expect(cleaned?.unicodeScalars.contains("\u{015F}") == true)

        // İzinli noktalama: . , ' ’ - & ( )
        #expect(
            HatimGroupText.clean("1. Tur (Ayşe'nin & Ali’nin) - A, B.", limit: HatimGroupText.nameLimit)
                == "1. Tur (Ayşe'nin & Ali’nin) - A, B."
        )

        // Uzunluk sınırları (kesmez, nil döner)
        let exact40 = String(repeating: "ş", count: 40)
        let over41 = String(repeating: "ş", count: 41)
        #expect(HatimGroupText.clean(exact40, limit: HatimGroupText.nameLimit) == exact40)
        #expect(HatimGroupText.clean(over41, limit: HatimGroupText.nameLimit) == nil)

        let exact20 = String(repeating: "ğ", count: 20)
        let over21 = String(repeating: "ğ", count: 21)
        #expect(HatimGroupText.clean(exact20, limit: HatimGroupText.nicknameLimit) == exact20)
        #expect(HatimGroupText.clean(over21, limit: HatimGroupText.nicknameLimit) == nil)

        // Adres engeli: noktadan hemen sonra harf ya da rakam gelemez
        for urlLike in ["huzur.com", "app.tr", "1.cüz", "192.168", "A.Ş.", ".com", ".\u{0301}com"] {
            #expect(HatimGroupText.clean(urlLike, limit: HatimGroupText.nameLimit) == nil, "Reddedilmeli: \(urlLike)")
        }

        // Boş ve izin verilmeyen karakterler
        for invalid in ["", "   ", "Hatim!", "Hatim?", "a@b", "a/b", "a:b", "a#b", "a_b", "Hatim 🕌", "Ayşe 😀"] {
            #expect(HatimGroupText.clean(invalid, limit: HatimGroupText.nameLimit) == nil, "Reddedilmeli: \(invalid)")
        }
    }

    // MARK: - 4. HatimGroupPlan

    @Test("Grup son günü, süre dolması ve yeni tur koşulları (29 ve 30 günlük Ramazan)")
    func groupPlanAndRamadanLengths() {
        let openGroup = makeGroup(term: .open)
        #expect(openGroup.lastDay(calendar: calendar(30)) == nil)
        #expect(!openGroup.isExpired(on: start.adding(days: 500), calendar: calendar(30)))
        #expect(openGroup.canStartRound(on: start, calendar: calendar(30)))

        let end = start.adding(days: 6)
        let untilGroup = makeGroup(term: .until(end))
        #expect(untilGroup.lastDay(calendar: calendar(30)) == end)
        #expect(!untilGroup.isExpired(on: end, calendar: calendar(30)))
        #expect(!untilGroup.canStartRound(on: end, calendar: calendar(30)))
        #expect(untilGroup.isExpired(on: end.adding(days: 1), calendar: calendar(30)))
        #expect(untilGroup.canStartRound(on: end.adding(days: 1), calendar: calendar(30)))

        // 30 cüz okununca süre dolmadan da yeni tur başlatılabilir
        let completedUntil = makeGroup(
            term: .until(end),
            completedRounds: 1,
            juz: Self.makeJuz(owners: Dictionary(uniqueKeysWithValues: (1...30).map { ($0, "m1") }), read: Set(1...30))
        )
        #expect(completedUntil.isComplete)
        #expect(!completedUntil.isExpired(on: start, calendar: calendar(30)))
        #expect(completedUntil.canStartRound(on: start, calendar: calendar(30)))

        // 29 ve 30 günlük Ramazan
        let ramadanGroup = makeGroup(term: .ramadan(hijriYear: 1448))
        let last29 = start.adding(days: 28) // 2027-03-08
        let last30 = start.adding(days: 29) // 2027-03-09
        #expect(ramadanGroup.lastDay(calendar: calendar(29)) == last29)
        #expect(ramadanGroup.lastDay(calendar: calendar(30)) == last30)
        #expect(!ramadanGroup.isExpired(on: last29, calendar: calendar(29)))
        #expect(ramadanGroup.isExpired(on: last30, calendar: calendar(29)))
        #expect(!ramadanGroup.isExpired(on: last30, calendar: calendar(30)))
        #expect(ramadanGroup.isExpired(on: last30.adding(days: 1), calendar: calendar(30)))
    }

    // MARK: - 5. HatimGroupStore

    @Test("Çevrimdışı okuma kuyruğu: kendi cüzü, sıra korunması, birleşme, completedRounds tutarlılığı")
    func offlineQueueAndVisibleState() {
        // Sunucuda 29/30 okunmuş, yalnızca 2. cüz (m1'in) okunmamış, önceki 2 tur tamamlanmış
        var owners = Dictionary(uniqueKeysWithValues: (1...30).map { ($0, $0 == 3 ? "m2" : "m1") })
        owners[30] = nil // ayrılan üyenin okuduğu cüz
        var readSet = Set(1...30)
        readSet.remove(2)
        readSet.remove(4)
        let base = makeGroup(
            version: 10,
            completedRounds: 2,
            juz: Self.makeJuz(owners: owners, read: readSet)
        )
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        var entry = HatimGroupEntry(group: base, fetchedAt: t0)
        #expect(entry.id == "g1")
        #expect(entry.visible == base)

        // Başkasının (3), sahipsiz (30) veya geçersiz (0, 31) cüz kuyruğa girmez
        entry.queueRead(false, juz: 3)
        entry.queueRead(false, juz: 30)
        entry.queueRead(true, juz: 0)
        entry.queueRead(true, juz: 31)
        // Sunucudaki hâli zaten true olan cüzü true yapmak kuyruğa girmez
        entry.queueRead(true, juz: 1)
        #expect(entry.pending.isEmpty)

        // Sıra korunur, cüz başına en çok 1 kayıt
        entry.queueRead(true, juz: 4)
        entry.queueRead(true, juz: 2)
        entry.queueRead(true, juz: 4) // tekrar aynı değer sırayı bozmaz
        #expect(entry.pending == [
            HatimGroupPendingRead(round: 1, juz: 4, read: true),
            HatimGroupPendingRead(round: 1, juz: 2, read: true),
        ])

        // 30/30 tamamlanınca visible.completedRounds 1 artar
        #expect(entry.visible.isComplete)
        #expect(entry.visible.completedRounds == 3)

        // Sunucudaki hâle dönünce (4 -> false) kuyruktan düşer, sıra korunur
        entry.queueRead(false, juz: 4)
        #expect(entry.pending == [HatimGroupPendingRead(round: 1, juz: 2, read: true)])
        #expect(!entry.visible.isComplete)
        #expect(entry.visible.completedRounds == 2)

        // Sunucuda 30/30 tamamlanmış grupta işaret kaldırılırsa visible.completedRounds 1 azalır
        let serverComplete = makeGroup(
            version: 11,
            completedRounds: 3,
            juz: Self.makeJuz(owners: owners, read: Set(1...30))
        )
        var completeEntry = HatimGroupEntry(group: serverComplete, fetchedAt: t0)
        completeEntry.queueRead(false, juz: 1)
        #expect(!completeEntry.visible.isComplete)
        #expect(completeEntry.visible.completedRounds == 2)
    }

    @Test("receive ve confirm: geç gelen eski sürüm, cüz devri, tur değişimi")
    func receiveAndConfirmSemantics() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        let t1 = t0.addingTimeInterval(30)
        let t2 = t0.addingTimeInterval(60)
        let t3 = t0.addingTimeInterval(90)

        let initial = makeGroup(
            version: 5,
            juz: Self.makeJuz(owners: [1: "m1", 2: "m1", 3: "m1", 4: "m2"], read: [])
        )
        var entry = HatimGroupEntry(group: initial, fetchedAt: t0)
        entry.queueRead(true, juz: 1)
        entry.queueRead(true, juz: 2)
        entry.queueRead(true, juz: 3)

        // Daha düşük version'lı gecikmiş yanıt yeniyi ezmez
        let staleVersion = makeGroup(
            version: 4,
            round: 2,
            juz: Self.makeJuz(owners: [:], read: [])
        )
        #expect(entry.receive(staleVersion, at: t1) == [])
        #expect(entry.group.version == 5)
        #expect(entry.fetchedAt == t0)
        #expect(entry.pending.count == 3)

        // Cüz 2 başkasına aktarıldı, cüz 1 ve 3 hâlâ m1'de
        let v6 = makeGroup(
            version: 6,
            juz: Self.makeJuz(owners: [1: "m1", 2: "m2", 3: "m1", 4: "m2"], read: [])
        )
        #expect(entry.receive(v6, at: t1) == [2])
        #expect(entry.fetchedAt == t1)
        #expect(entry.pending.map(\.juz) == [1, 3])

        // confirm yalnızca eşleşen kaydı siler; kullanıcı bu sırada tersine çevirdiyse silmez
        let sent1 = HatimGroupPendingRead(round: 1, juz: 1, read: true)
        entry.queueRead(false, juz: 1) // sunucu hâline döndü -> zaten düştü
        entry.queueRead(true, juz: 1)
        entry.confirm(HatimGroupPendingRead(round: 1, juz: 1, read: false)) // eşleşmez
        #expect(entry.pending.contains(sent1))
        entry.confirm(sent1)
        #expect(entry.pending.map(\.juz) == [3])

        // Tur değişince kalan bekleyen kayıtlar düşer ve düşen cüz döner
        let nextRound = makeGroup(
            version: 7,
            round: 2,
            juz: Self.makeJuz(owners: [3: "m1"], read: [])
        )
        #expect(entry.receive(nextRound, at: t2) == [3])
        #expect(entry.pending.isEmpty)
        #expect(entry.fetchedAt == t2)

        // Sunucuda zaten aynı okuma durumuna gelmiş kendi cüzü düşen çakışma sayılmaz
        entry.queueRead(true, juz: 3)
        let syncedByServer = makeGroup(
            version: 8,
            round: 2,
            juz: Self.makeJuz(owners: [3: "m1"], read: [3])
        )
        #expect(entry.receive(syncedByServer, at: t3) == [])
        #expect(entry.pending.isEmpty)
    }

    @Test("HatimGroupStore kalıcılığı ve bozuk öğe dayanıklılığı")
    func storePersistenceAndCorruptElements() throws {
        let suite = "test.hatim.groups.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = HatimGroupStore(defaults: defaults)
        #expect(store.load() == HatimGroupState())

        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        var e1 = HatimGroupEntry(group: makeGroup(id: "g1"), fetchedAt: t0)
        e1.queueRead(true, juz: 2)
        let e2 = HatimGroupEntry(group: makeGroup(id: "g2", name: "Arkadaşlar"), fetchedAt: t0)
        let saved = HatimGroupState(entries: [e1, e2], hasConsent: true)
        store.save(saved)

        // App Group anahtarı tam olarak "hatim.groups.v1" olmalı
        let rawData = try #require(defaults.data(forKey: "hatim.groups.v1"))
        #expect(store.load() == saved)

        // Bozuk öğe diğerlerini ve hasConsent değerini etkilemez
        var root = try #require(JSONSerialization.jsonObject(with: rawData) as? [String: Any])
        var entries = try #require(root["entries"] as? [Any])
        var brokenJuzEntry = try #require(entries.first as? [String: Any])
        if var g = brokenJuzEntry["group"] as? [String: Any] {
            g["id"] = "broken-juz"
            g["juz"] = [["n": 1, "read": false, "given": false]]
            brokenJuzEntry["group"] = g
        }
        entries.insert(NSNull(), at: 0)
        entries.insert(["group": "bozuk"], at: 2)
        entries.append(brokenJuzEntry)
        root["entries"] = entries
        defaults.set(try JSONSerialization.data(withJSONObject: root), forKey: "hatim.groups.v1")

        let recovered = store.load()
        #expect(recovered.hasConsent == true)
        #expect(recovered.entries == [e1, e2])

        // Tümden bozuk veri varsayılan boş duruma döner
        defaults.set(Data("bozuk".utf8), forKey: "hatim.groups.v1")
        #expect(store.load() == HatimGroupState())
    }

    // MARK: - 6. HatimGroupKeychain

    @Test("Bellek içi ve Anahtar Zinciri kimlik depoları")
    func credentialStores() {
        let c1 = HatimGroupCredential(id: "g1", memberKey: HatimGroupInvite.makeMemberKey())
        let c2 = HatimGroupCredential(id: "g2", memberKey: HatimGroupInvite.makeMemberKey())

        let memory = HatimGroupMemoryCredentials()
        #expect(memory.load().isEmpty)
        #expect(memory.save([c1, c2]))
        #expect(memory.load() == [c1, c2])
        #expect(memory.save([]))
        #expect(memory.load().isEmpty)

        let seeded = HatimGroupMemoryCredentials([c1])
        #expect(seeded.load() == [c1])

        // Anahtar Zinciri testi: imzasız CLI test ortamında erişim yoksa atlanabilir
        let service = "com.cloudkit.vakit.tests.hatim-groups.\(UUID().uuidString)"
        let keychain = HatimGroupKeychain(service: service)
        defer { _ = keychain.save([]) }

        if keychain.save([c1]) {
            #expect(keychain.load() == [c1])
            #expect(keychain.save([c1, c2]))
            #expect(keychain.load() == [c1, c2])
            #expect(keychain.save([]))
            #expect(keychain.load().isEmpty)
        } else {
            withKnownIssue("swift test CLI ortamında Anahtar Zinciri yazma izni yok") {
                Issue.record("SecItemAdd/SecItemUpdate imzasız test ortamında reddedildi")
            }
        }
    }

    // MARK: - 7. HatimReminders (grup katkısı ve 5 tavanı)

    @Test("Grup son gün hatırlatmaları: tekilleştirme, metin gizliliği ve 5 hatırlatma tavanı")
    func groupRemindersAndCap() {
        let now = CivilDate(start).noon(in: zone)
        let cal = calendar(30) // son gün: 2027-03-09

        // 1) Kullanıcının okunmamış cüzü olan süreli grup son günü ekler; okunmamışı olmayan, open ve süresi geçmiş eklemez
        let activeUntil = makeGroup(
            id: "g-until",
            name: "Gizli Grup",
            term: .until(start.adding(days: 5)), // 2027-02-13
            juz: Self.makeJuz(owners: [12: "m1"], read: [])
        )
        let activeToday = makeGroup(
            id: "g-today",
            term: .until(start), // bugün 2027-02-08 (saat 12:00, hatırlatma 21:00 -> gelecekte)
            juz: Self.makeJuz(owners: [3: "m1"], read: [])
        )
        let noUnreadForMe = makeGroup(
            id: "g-done-me",
            term: .until(start.adding(days: 4)),
            juz: Self.makeJuz(owners: [1: "m1", 2: "m2"], read: [1])
        )
        let expiredGroup = makeGroup(
            id: "g-expired",
            term: .until(start.adding(days: -1)),
            juz: Self.makeJuz(owners: [5: "m1"], read: [])
        )
        let openGroup = makeGroup(
            id: "g-open",
            term: .open,
            juz: Self.makeJuz(owners: [6: "m1"], read: [])
        )

        var state = HatimState(enabled: true, reminderEnabled: true)
        let onlyGroups = HatimReminders.make(
            state: state,
            now: now,
            calendar: cal,
            timeZone: zone,
            groups: [activeUntil, activeToday, noUnreadForMe, expiredGroup, openGroup]
        )
        #expect(onlyGroups.map(\.id) == ["hatim-last-2027-02-08", "hatim-last-2027-02-13"])
        #expect(onlyGroups.allSatisfy { item in
            let text = item.title + " " + item.body
            return !text.contains("Gizli") && !text.contains("Ayşe") && !text.contains(where: \.isNumber)
        })

        // enabled ve reminderEnabled kapalıysa grup bildirimi de üretilmez
        state.reminderEnabled = false
        #expect(HatimReminders.make(state: state, now: now, calendar: cal, timeZone: zone, groups: [activeUntil]).isEmpty)
        state.reminderEnabled = true
        state.enabled = false
        #expect(HatimReminders.make(state: state, now: now, calendar: cal, timeZone: zone, groups: [activeUntil]).isEmpty)
        state.enabled = true

        // 2) Kişisel hatimle aynı son gün tek bildirimde birleşir; o gün günlük bildirim de çıkmaz
        let personalOpen = Hatim(startedOn: start, term: .open)
        let personalRamadan = Hatim(startedOn: start, term: .ramadan(hijriYear: 1448))
        let groupRamadan = makeGroup(
            id: "g-ramadan",
            term: .ramadan(hijriYear: 1448), // aynı 2027-03-09
            juz: Self.makeJuz(owners: [8: "m1"], read: [])
        )
        state = HatimState(enabled: true, reminderEnabled: true, active: [personalOpen, personalRamadan])
        let merged = HatimReminders.make(
            state: state,
            now: now,
            calendar: cal,
            timeZone: zone,
            groups: [activeToday, activeUntil, groupRamadan]
        )
        // Son günler: 2027-02-08, 2027-02-13, 2027-03-09 (3 adet).
        // Günlükler: 02-08 son gün olduğu için atlanır; 02-09 ve 02-10 eklenir -> toplam 5!
        #expect(merged.map(\.id) == [
            "hatim-last-2027-02-08",
            "hatim-last-2027-02-13",
            "hatim-last-2027-03-09",
            "hatim-daily-2027-02-09",
            "hatim-daily-2027-02-10",
        ])

        // 3) Sıkışınca önce günlükler, sonra en uzak son günler düşer (toplam en çok 5)
        let manyGroups = [3, 5, 7, 9, 11, 13, 15].map { offset in
            makeGroup(
                id: "g-\(offset)",
                term: .until(start.adding(days: offset)),
                juz: Self.makeJuz(owners: [1: "m1"], read: [])
            )
        }
        // 4 son gün + 3 günlük aday -> 4 son gün + en yakın 1 günlük = 5
        let fourLastDays = HatimReminders.make(
            state: HatimState(enabled: true, reminderEnabled: true, active: [personalOpen]),
            now: now,
            calendar: cal,
            timeZone: zone,
            groups: Array(manyGroups.prefix(4))
        )
        #expect(fourLastDays.map(\.id) == [
            "hatim-last-2027-02-11",
            "hatim-last-2027-02-13",
            "hatim-last-2027-02-15",
            "hatim-last-2027-02-17",
            "hatim-daily-2027-02-08",
        ])

        // 7 son gün + 3 günlük aday -> tüm günlükler ve en uzak 2 son gün düşer, en yakın 5 son gün kalır
        let sevenLastDays = HatimReminders.make(
            state: HatimState(enabled: true, reminderEnabled: true, active: [personalOpen]),
            now: now,
            calendar: cal,
            timeZone: zone,
            groups: manyGroups
        )
        #expect(sevenLastDays.map(\.id) == [
            "hatim-last-2027-02-11",
            "hatim-last-2027-02-13",
            "hatim-last-2027-02-15",
            "hatim-last-2027-02-17",
            "hatim-last-2027-02-19",
        ])
    }

    // MARK: - 8. HatimGroupShare

    @Test("Paylaşım metni biçimi ve PanelText anahtarları")
    func shareTextFormatting() throws {
        defer { PanelText.update(RemoteCopy(bundle: nil)) }
        PanelText.update(RemoteCopy(bundle: nil))

        // 11 okundu: Ayşe (1 ✓, 2 ✓, 14, 30), Zeynep (cüzü yok -> yazılmaz), Mehmet (3 ✓, 5, 6 ✓, 8 ✓, 9 ✓, 10 ✓, 11 ✓, 12 ✓),
        // Ayrılan üye (4 ✓, 20 ✓ -> 11 okundu için ayarlayalım), Boş (geri kalanlar)
        var owners: [Int: String] = [
            1: "m1", 2: "m1", 14: "m1", 30: "m1",
            3: "m3", 5: "m3", 6: "m3", 8: "m3", 9: "m3", 10: "m3", 11: "m3", 12: "m3", 13: "m3",
        ]
        for n in 16...29 { owners[n] = "m3" } // 7 ve 15 boş, 4 ayrılan üye (okunmuş)
        let read: Set<Int> = [1, 2, 4, 6, 8, 9, 10, 11, 12, 13, 16] // toplam 11 okundu
        let members: [HatimGroup.Member] = [
            .init(id: "m1", nickname: "Ayşe"),
            .init(id: "m2", nickname: "Zeynep"), // cüzü yok
            .init(id: "m3", nickname: "Mehmet"),
        ]

        // Yalın örnek: tam olarak prompt'taki satır yapısını doğrula
        let promptJuz: [HatimGroup.Juz] = [
            .init(n: 1, memberId: "m1", read: true),
            .init(n: 2, memberId: "m1", read: true),
            .init(n: 4, memberId: nil, read: true),
            .init(n: 7, memberId: nil, read: false),
            .init(n: 14, memberId: "m1", read: false),
            .init(n: 15, memberId: nil, read: false),
            .init(n: 30, memberId: "m1", read: false),
        ] + [3, 5, 6, 8, 9, 10, 11, 12].map { HatimGroup.Juz(n: $0, memberId: "m3", read: true) }
          + (Array(16...29) + [13]).map { HatimGroup.Juz(n: $0, memberId: "m3", read: false) }

        let group = makeGroup(
            name: "Aile hatmi",
            members: members,
            juz: promptJuz.sorted { $0.n < $1.n }
        )
        #expect(group.readCount == 11)
        let expected = """
        Aile hatmi, 11 / 30 okundu

        Ayşe: 1 ✓, 2 ✓, 14, 30
        Mehmet: 3 ✓, 5 ✓, 6 ✓, 8 ✓, 9 ✓, 10 ✓, 11 ✓, 12 ✓, 13, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29
        Ayrılan üye: 4 ✓
        Boş: 7, 15
        """
        #expect(group.shareText() == expected)

        // Ayrılan üye ve boş cüz yoksa o satırlar yazılmaz
        let fullOwned = makeGroup(
            name: "Tam Dağıtım",
            members: [.init(id: "m1", nickname: "Ayşe")],
            juz: Self.makeJuz(owners: Dictionary(uniqueKeysWithValues: (1...30).map { ($0, "m1") }), read: Set(1...30))
        )
        #expect(!fullOwned.shareText().contains("Ayrılan üye"))
        #expect(!fullOwned.shareText().contains("Boş"))
        #expect(fullOwned.shareText().hasPrefix("Tam Dağıtım, 30 / 30 okundu\n\nAyşe: 1 ✓"))

        // PanelText uzaktan metin geçersiz kılma doğrulaması
        let copyJSON = Data(#"""
        {"strings":{
          "%@, %lld / 30 okundu":{"tr":"%1$@ (%2$lld/30)","group":"HatimGroup"},
          "Ayrılan üye: %@":{"tr":"Eski üye: %@","group":"HatimGroup"},
          "Boş: %@":{"tr":"Sahipsiz: %@","group":"HatimGroup"}
        }}
        """#.utf8)
        PanelText.update(RemoteCopy(bundle: try CopyBundle.decode(copyJSON)))
        let overridden = group.shareText()
        #expect(overridden.hasPrefix("Aile hatmi (11/30)\n\nAyşe: 1 ✓, 2 ✓, 14, 30\n"))
        #expect(overridden.contains("\nEski üye: 4 ✓\n"))
        #expect(overridden.hasSuffix("\nSahipsiz: 7, 15"))
        _ = read
    }

    // MARK: - 9. flags.hatimGroups

    @Test("flags.hatimGroups varsayılanı false ve paket çözümlemesi")
    func hatimGroupsFeatureFlag() throws {
        #expect(EffectiveRemoteConfig.fallbackFlags.hatimGroups == false)
        #expect(EffectiveRemoteConfig.empty.flags.hatimGroups == false)

        let omitted = try ConfigBundle.decode(Data(#"{"flags":{},"minSupportedAppVersion":"1.0.0"}"#.utf8))
        #expect(omitted.flags.hatimGroups == nil)
        #expect(omitted.flags.resolved(over: EffectiveRemoteConfig.fallbackFlags).hatimGroups == false)

        let enabled = try ConfigBundle.decode(Data(#"{"flags":{"hatimGroups":true},"minSupportedAppVersion":"1.0.0"}"#.utf8))
        #expect(enabled.flags.hatimGroups == true)
        #expect(enabled.flags.resolved(over: EffectiveRemoteConfig.fallbackFlags).hatimGroups == true)

        let disabled = try ConfigBundle.decode(Data(#"{"flags":{"hatimGroups":false},"minSupportedAppVersion":"1.0.0"}"#.utf8))
        let trueDefaults = FeatureFlags(ramadanMode: true, liveActivity: true, qibla: true, metrics: false, hatimGroups: true)
        #expect(disabled.flags.resolved(over: trueDefaults).hatimGroups == false)
    }
}
