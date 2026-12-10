import Foundation
import VakitKit
import Testing

private func isolatedStore() throws -> (DhikrStore, UserDefaults, String) {
    let suite = "com.cloudkit.vakit.tests.dhikr.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    return (DhikrStore(defaults: defaults), defaults, suite)
}

// MARK: - ZK-T10

@Suite("ZK-T10 Dhikr: artır/azalt/sıfırla, hedef ve tur, doğrulama (ZK-FR-002, 021, 024)")
struct DhikrModelTests {
    @Test("AC-2: hedef 33'te 33. artış .targetReached döner, sayım 0'a, tur 1'e geçer")
    func targetReachedResetsCountAndAddsRound() {
        var dhikr = Dhikr(name: "Zikir", target: 33)
        for _ in 1...32 { #expect(dhikr.increment() == .counted) }
        #expect(dhikr.count == 32)
        #expect(dhikr.increment() == .targetReached)
        #expect(dhikr.count == 0)
        #expect(dhikr.rounds == 1)
        #expect(dhikr.increment() == .counted)
        #expect(dhikr.count == 1)
    }

    @Test("Hedefsiz zikir sınırsız sayar, tur artmaz")
    func noTargetCountsForever() {
        var dhikr = Dhikr(name: "Zikir")
        for _ in 0..<500 { #expect(dhikr.increment() == .counted) }
        #expect(dhikr.count == 500)
        #expect(dhikr.rounds == 0)
    }

    @Test("Hedef 1: her artış hedefe ulaşır")
    func targetOne() {
        var dhikr = Dhikr(name: "Zikir", target: 1)
        #expect(dhikr.increment() == .targetReached)
        #expect(dhikr.increment() == .targetReached)
        #expect(dhikr.count == 0)
        #expect(dhikr.rounds == 2)
    }

    @Test("AC-3: azaltma 0'da etkisiz; sıfırla sayım ve turu sıfırlar")
    func decrementAndReset() {
        var dhikr = Dhikr(name: "Zikir", target: 3)
        dhikr.decrement()
        #expect(dhikr.count == 0)
        dhikr.increment(); dhikr.increment()
        dhikr.decrement()
        #expect(dhikr.count == 1)
        dhikr.increment(); dhikr.increment()
        #expect(dhikr.rounds == 1)
        dhikr.increment()
        dhikr.reset()
        #expect(dhikr.count == 0)
        #expect(dhikr.rounds == 0)
    }

    @Test("ZK-FR-021: ad boş olamaz, en fazla 40 karakter; hedef 1…9999 ya da yok")
    func validation() throws {
        #expect(throws: DhikrValidationError.emptyName) { try Dhikr.validated(name: "   ", target: nil) }
        #expect(throws: DhikrValidationError.nameTooLong) {
            try Dhikr.validated(name: String(repeating: "a", count: 41), target: nil)
        }
        #expect(throws: DhikrValidationError.targetOutOfRange) { try Dhikr.validated(name: "Zikir", target: 0) }
        #expect(throws: DhikrValidationError.targetOutOfRange) { try Dhikr.validated(name: "Zikir", target: 10000) }

        let max = try Dhikr.validated(name: "  " + String(repeating: "ş", count: 40) + " ", target: 9999)
        #expect(max.name.count == 40)
        #expect(max.target == 9999)
        #expect(try Dhikr.validated(name: "Zikir", target: 1).target == 1)
        #expect(try Dhikr.validated(name: "Zikir", target: nil).target == nil)
    }
}

// MARK: - ZK-T11

@Suite("ZK-T11 DhikrStore: App Group anahtarı, Codable geri uyum, art arda mutate (ZK-FR-004, 032)")
struct DhikrStoreTests {
    @Test("Varsayılan anahtar dhikr.state.v1; boş depo boş durum döner")
    func emptyStoreLoadsDefaults() throws {
        let (store, defaults, suite) = try isolatedStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(DhikrStore.key == "dhikr.state.v1")
        let state = store.load()
        #expect(state.items.isEmpty)
        #expect(state.selectedID == nil)
        #expect(state.hapticsEnabled)
        #expect(state.didSeedDefaults == false)
    }

    @Test("Kaydet/yükle tur atar; ayar anahtarına yazmaz")
    func saveAndLoad() throws {
        let (store, defaults, suite) = try isolatedStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        let dhikr = Dhikr(name: "Zikir", target: 33, count: 12, rounds: 2, builtInKey: "x")
        var state = DhikrState(items: [dhikr], selectedID: dhikr.id, hapticsEnabled: false, didSeedDefaults: true)
        state.hiddenBuiltInKeys = ["gizli"]
        store.save(state)
        #expect(store.load() == state)
        #expect(defaults.data(forKey: DhikrStore.key) != nil)
        #expect(defaults.data(forKey: "vakit.settings.v1") == nil)
    }

    @Test("Eksik anahtarlar varsayılan alır (geri uyum)")
    func backwardCompatibleDecoding() throws {
        let (store, defaults, suite) = try isolatedStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        let id = UUID()
        defaults.set(Data(#"{"items":[{"id":"\#(id.uuidString)","name":"Eski"}]}"#.utf8), forKey: DhikrStore.key)
        let state = store.load()
        #expect(state.items.count == 1)
        #expect(state.items[0].id == id)
        #expect(state.items[0].count == 0)
        #expect(state.items[0].rounds == 0)
        #expect(state.items[0].target == nil)
        #expect(state.hapticsEnabled)
        #expect(state.selected?.id == id)
        #expect(state.hiddenBuiltInKeys.isEmpty)

        defaults.set(Data("{}".utf8), forKey: DhikrStore.key)
        #expect(store.load() == DhikrState())
    }

    @Test("Bozuk veri boş durum döner")
    func corruptDataFallsBack() throws {
        let (store, defaults, suite) = try isolatedStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data("bozuk".utf8), forKey: DhikrStore.key)
        #expect(store.load() == DhikrState())
    }

    @Test("AC-1: 100 art arda mutate sonrası sayım 100; yeni store örneği aynı değeri görür")
    func consecutiveMutatesLoseNothing() throws {
        let (store, defaults, suite) = try isolatedStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        let dhikr = Dhikr(name: "Zikir")
        store.save(DhikrState(items: [dhikr], selectedID: dhikr.id))
        for _ in 0..<100 {
            store.mutate { $0.updateSelected { $0.increment() } }
        }
        #expect(store.load().selected?.count == 100)
        // Widget ayrı süreçte kendi örneğini kurar.
        #expect(DhikrStore(defaults: defaults).load().selected?.count == 100)
    }

    @Test("mutate gövdenin sonucunu döner; seçili zikir yoksa nil")
    func mutateReturnsEvent() throws {
        let (store, defaults, suite) = try isolatedStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(store.mutate { $0.updateSelected { $0.increment() } } == nil)
        store.save(DhikrState(items: [Dhikr(name: "Zikir", target: 1)]))
        #expect(store.mutate { $0.updateSelected { $0.increment() } } == .targetReached)
    }

    @Test("Seçili zikir silinmişse ilk zikir seçilir")
    func selectedFallsBackToFirst() {
        let a = Dhikr(name: "A"), b = Dhikr(name: "B")
        #expect(DhikrState(items: [a, b], selectedID: b.id).selected == b)
        #expect(DhikrState(items: [a, b], selectedID: UUID()).selected == a)
        #expect(DhikrState().selected == nil)
    }
}

// MARK: - ZK-T12

@Suite("ZK-T12 DhikrCatalog: yalnızca reviewed: true, varsayılanları geri yükleme (ZK-FR-020, 022)")
struct DhikrCatalogTests {
    static let fixture = Data("""
    [
      {"key": "a", "name": "Birinci", "target": 33, "source": "kaynak", "reviewed": true},
      {"key": "b", "name": "İkinci", "target": null, "reviewed": true},
      {"key": "c", "name": "Onaysız", "target": 33, "reviewed": false},
      {"key": "d", "name": "", "target": 33, "reviewed": true},
      {"key": "e", "name": "Hedef aralık dışı", "target": 0, "reviewed": true},
      {"key": "a", "name": "Yinelenen anahtar", "target": 10, "reviewed": true}
    ]
    """.utf8)

    @Test("AC-5: reviewed: false kayıt listede görünmez; geçersiz ve yinelenen kayıtlar elenir")
    func onlyReviewedEntries() throws {
        let catalog = try DhikrCatalog(data: Self.fixture)
        #expect(catalog.entries.map(\.key) == ["a", "b"])
        let defaults = catalog.makeDefaults()
        #expect(defaults.map(\.name) == ["Birinci", "İkinci"])
        #expect(defaults.map(\.target) == [33, nil])
        #expect(defaults.map(\.builtInKey) == ["a", "b"])
        let allZero = defaults.allSatisfy { $0.count == 0 && $0.rounds == 0 }
        #expect(allZero)
    }

    @Test("Gömülü dhikr_tr.json yüklenir; onaysız kayıtlar sunulmaz (Anayasa III)")
    func bundledCatalogLoadsAndGatesReview() throws {
        let catalog = try DhikrBundle.decode(RemoteFixture.data(.dhikr)).catalog
        // Boş katalogda `allSatisfy` doğru döner; kayıtların elenmediğini ayrıca doğrula.
        #expect(catalog.entries.count == 5)
        let allReviewed = catalog.entries.allSatisfy { $0.reviewed }
        #expect(allReviewed)
    }

    @Test("#157: künyesi boş ya da eksik panel zikirleri uygulanır, yerleşikler silinmez")
    func syncKeepsPanelItemsWithoutSource() throws {
        let catalog = try DhikrBundle.decode(Data("""
        {"items": [
          {"key":"a","name":"Panel adı","target":33,"source":"","sortOrder":0},
          {"key":"b","name":"Panelde yeni","target":0,"sortOrder":1}
        ]}
        """.utf8)).catalog
        let counted = Dhikr(name: "Eski ad", target: 33, count: 12, rounds: 2, builtInKey: "a")
        let custom = Dhikr(name: "Benim zikrim", count: 7)
        var state = DhikrState(items: [counted, custom], selectedID: counted.id, didSeedDefaults: true)

        catalog.sync(into: &state)

        #expect(state.items.map(\.name) == ["Panel adı", "Benim zikrim", "Panelde yeni"])
        #expect(state.items.first?.id == counted.id)
        #expect(state.items.first?.count == 12)
        #expect(state.selectedID == counted.id)
    }

    @Test("İlk kurulum bir kez yapılır; silinen gömülü zikir kendiliğinden geri gelmez")
    func seedOnce() throws {
        let catalog = try DhikrCatalog(data: Self.fixture)
        var state = DhikrState()
        catalog.seedIfNeeded(&state)
        #expect(state.items.map(\.builtInKey) == ["a", "b"])
        #expect(state.selectedID == state.items.first?.id)
        #expect(state.didSeedDefaults)

        state.items.removeAll { $0.builtInKey == "a" }
        catalog.seedIfNeeded(&state)
        #expect(state.items.map(\.builtInKey) == ["b"])
    }

    @Test("Panel değişiklikleri uygulanır; sayaçlar, kimlik ve kullanıcı zikirleri korunur")
    func syncUpdatesPanelItemsInSortOrder() throws {
        let catalog = try DhikrBundle.decode(Data("""
        {"items": [
          {"key":"a","name":"Yeni ad","target":5,"source":"kaynak","sortOrder":20},
          {"key":"b","name":"Yeni zikir","target":0,"source":"kaynak","sortOrder":10}
        ]}
        """.utf8)).catalog
        let updated = Dhikr(name: "Eski ad", target: 33, count: 12, rounds: 2, builtInKey: "a")
        let removed = Dhikr(name: "Kaldırılan", builtInKey: "c")
        let custom = Dhikr(name: "Benim zikrim", count: 7)
        let otherCustom = Dhikr(name: "Diğer zikrim", target: 99, count: 14, rounds: 1)
        var state = DhikrState(items: [updated, custom, removed, otherCustom], selectedID: removed.id,
                               didSeedDefaults: true)

        catalog.sync(into: &state)

        #expect(state.items.map(\.builtInKey) == ["b", nil, "a", nil])
        #expect(state.items.filter { $0.builtInKey == nil } == [custom, otherCustom])
        let added = try #require(state.items.first)
        #expect(added.name == "Yeni zikir")
        #expect(added.target == nil)
        #expect(added.count == 0)
        #expect(added.rounds == 0)
        #expect(state.selectedID == added.id)
        let kept = try #require(state.items.first { $0.builtInKey == "a" })
        #expect(kept.id == updated.id)
        #expect(kept.name == "Yeni ad")
        #expect(kept.target == 5)
        #expect(kept.count == updated.count)
        #expect(kept.rounds == updated.rounds)

        let synced = state
        catalog.sync(into: &state)
        #expect(state == synced)
    }

    @Test("Silinen panel zikri katalog yeniden yayınlansa da geri yüklemeye kadar gizli kalır")
    func syncRespectsHiddenKeysUntilRestore() throws {
        let catalog = try DhikrCatalog(data: Self.fixture)
        var state = DhikrState()
        catalog.sync(into: &state)
        let first = try #require(state.items.first)
        let custom = Dhikr(name: "Benim zikrim")
        state.items.append(custom)
        state.removeItems(withIDs: [first.id, custom.id])
        #expect(state.hiddenBuiltInKeys == ["a"])
        #expect(state.selectedID == state.items.first?.id)

        DhikrCatalog(entries: []).sync(into: &state)
        #expect(state.items.isEmpty)
        #expect(state.selectedID == nil)
        #expect(state.hiddenBuiltInKeys == ["a"])
        catalog.sync(into: &state)
        #expect(state.items.map(\.builtInKey) == ["b"])

        catalog.restoreDefaults(in: &state)
        #expect(state.hiddenBuiltInKeys.isEmpty)
        catalog.sync(into: &state)
        #expect(state.items.map(\.builtInKey) == ["a", "b"])
        #expect(state.selectedID == state.items.last?.id)
    }

    @Test("ZK-FR-022: geri yükleme yalnızca eksik builtInKey'leri ekler; var olanlara ve kullanıcı zikrine dokunmaz")
    func restoreAddsOnlyMissing() throws {
        let catalog = try DhikrCatalog(data: Self.fixture)
        var kept = Dhikr(name: "Yeniden adlandırıldı", target: 99, builtInKey: "b")
        kept.increment()
        let custom = Dhikr(name: "Benim zikrim")
        var state = DhikrState(items: [custom, kept], selectedID: custom.id)

        catalog.restoreDefaults(in: &state)
        #expect(state.items.map(\.builtInKey) == [nil, "b", "a"])
        #expect(state.items[1] == kept)
        #expect(state.selectedID == custom.id)

        catalog.restoreDefaults(in: &state)
        #expect(state.items.count == 3)
    }
}

// MARK: - ZK-T13

@Suite("ZK-T13 FeatureFlags.dhikr (ZK-FR-042)")
struct DhikrFlagTests {
    @Test("Gömülü varsayılan açık; eksik bayrak varsayılanı alır")
    func defaultsOn() throws {
        #expect(EffectiveRemoteConfig.fallbackFlags.dhikr)
        let bundle = try ConfigBundle.decode(Data(#"{"flags": {"qibla": false}, "minSupportedAppVersion": "1.0.0"}"#.utf8))
        #expect(bundle.flags.dhikr == nil)
        #expect(bundle.flags.resolved(over: EffectiveRemoteConfig.fallbackFlags).dhikr)
    }

    @Test("config.flags.dhikr = false bayrağı kapatır")
    func remoteOff() throws {
        let bundle = try ConfigBundle.decode(Data(#"{"flags": {"dhikr": false}, "minSupportedAppVersion": "1.0.0"}"#.utf8))
        #expect(bundle.flags.dhikr == false)
        let flags = bundle.flags.resolved(over: EffectiveRemoteConfig.fallbackFlags)
        #expect(flags.dhikr == false)
        #expect(flags.qibla)
    }

    @Test("dhikr anahtarı olmayan eski FeatureFlags kaydı açık çözülür")
    func legacyCodable() throws {
        let data = Data(#"{"ramadanMode":true,"liveActivity":true,"qibla":true,"metrics":false}"#.utf8)
        let flags = try JSONDecoder().decode(FeatureFlags.self, from: data)
        #expect(flags.dhikr)
        let roundTrip = try JSONDecoder().decode(FeatureFlags.self, from: JSONEncoder().encode(FeatureFlags(
            ramadanMode: true, liveActivity: true, qibla: true, metrics: false, dhikr: false)))
        #expect(roundTrip.dhikr == false)
    }
}
