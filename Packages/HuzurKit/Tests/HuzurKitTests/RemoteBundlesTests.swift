import Foundation
import HuzurKit
import Testing

private func json(_ string: String) -> Data { Data(string.utf8) }

// MARK: - RC-T10 config

@Suite("RC-T10 ConfigBundle: bayraklar, minSupportedAppVersion, updateMessage (RC-FR-030, 031)")
struct ConfigBundleTests {
    let defaults = FeatureFlags(ramadanMode: true, liveActivity: true, qibla: true, metrics: false)

    @Test("Bilinen bayraklar uygulanır; eksik bayrak gömülü varsayılanı, bilinmeyen bayrak ve alan yok sayılır")
    func flagsResolveOverDefaults() throws {
        let bundle = try ConfigBundle.decode(json("""
        {"flags": {"qibla": false, "metrics": true, "yeniBayrak": true},
         "minSupportedAppVersion": "1.0.0", "updateMessage": null, "gelecekAlan": 1}
        """))
        let flags = bundle.flags.resolved(over: defaults)
        #expect(flags == FeatureFlags(ramadanMode: true, liveActivity: true, qibla: false, metrics: true))
    }

    @Test("Eksik zorunlu alan, tip uyuşmazlığı ya da geçersiz sürüm paketi reddeder (RC-FR-011)")
    func invalidBundlesAreRejected() {
        #expect(throws: (any Error).self) { try ConfigBundle.decode(json(#"{"flags": {}}"#)) }
        #expect(throws: (any Error).self) { try ConfigBundle.decode(json(#"{"minSupportedAppVersion": "1.0.0"}"#)) }
        #expect(throws: (any Error).self) {
            try ConfigBundle.decode(json(#"{"flags": {"qibla": "evet"}, "minSupportedAppVersion": "1.0.0"}"#))
        }
        #expect(throws: (any Error).self) {
            try ConfigBundle.decode(json(#"{"flags": {}, "minSupportedAppVersion": "bir"}"#))
        }
        #expect(throws: (any Error).self) { try ConfigBundle.decode(json("{")) }
    }

    @Test("minSupportedAppVersion uygulama sürümünden büyükse güncelleme notu döner; değilse nil (RC-FR-031)")
    func updateNoticeOnlyWhenOutdated() throws {
        let bundle = try ConfigBundle.decode(json("""
        {"flags": {}, "minSupportedAppVersion": "1.2",
         "updateMessage": {"title": "Yeni sürüm", "body": "Güncelleyebilirsiniz.", "url": "https://apps.apple.com/app/id1"}}
        """))
        let notice = try #require(bundle.updateNotice(for: AppVersion("1.1.9")!))
        #expect(notice.title == "Yeni sürüm")
        #expect(notice.body == "Güncelleyebilirsiniz.")
        #expect(notice.url == URL(string: "https://apps.apple.com/app/id1"))
        #expect(bundle.updateNotice(for: AppVersion("1.2.0")!) == nil)
        #expect(bundle.updateNotice(for: AppVersion("2.0")!) == nil)
    }

    @Test("updateMessage yoksa not yine döner, metin yerel nötr metne bırakılır; App Store dışı url açılmaz")
    func updateNoticeFallbacks() throws {
        let noMessage = try ConfigBundle.decode(json(#"{"flags": {}, "minSupportedAppVersion": "9.0.0"}"#))
        let neutral = try #require(noMessage.updateNotice(for: AppVersion("1.0.0")!))
        #expect(neutral.title == nil && neutral.body == nil && neutral.url == nil)

        let foreignURL = try ConfigBundle.decode(json("""
        {"flags": {}, "minSupportedAppVersion": "9.0.0",
         "updateMessage": {"title": "T", "body": "B", "url": "https://ornek.com/indir"}}
        """))
        let notice = try #require(foreignURL.updateNotice(for: AppVersion("1.0.0")!))
        #expect(notice.body == "B")
        #expect(notice.url == nil)

        let brokenMessage = try ConfigBundle.decode(json("""
        {"flags": {"qibla": false}, "minSupportedAppVersion": "9.0.0", "updateMessage": {"title": "T"}}
        """))
        #expect(brokenMessage.updateMessage == nil)
        #expect(brokenMessage.flags.qibla == false)
    }
}

// MARK: - RC-T11 content

@Suite("RC-T11 ContentBundle + ContentRepository.merged (RC-FR-013, 032, RC-AC-8)")
struct ContentBundleTests {
    static let embedded = ContentRepository(items: [
        DailyItem(id: "a001", kind: .ayet, text: "Gömülü 1", reference: "Bakara 2:286", reviewed: true),
        DailyItem(id: "a002", kind: .ayet, text: "Gömülü 2", reference: "İnşirâh 94:5-6", reviewed: true),
        DailyItem(id: "h001", kind: .hadis, text: "Gömülü hadis", reference: "Buhârî, Îmân 4", reviewed: true),
    ])

    static let bundleJSON = """
    {"items": [
      {"id": "a002", "kind": "ayet", "text": "Uzak 2", "reference": "İnşirâh 94:5-6", "source": "Diyanet Meali", "reviewed": true, "reviewedAt": "2026-12-08T10:00:00Z", "yeniAlan": 1},
      {"id": "a900", "kind": "ayet", "text": "Uzak yeni", "reference": "Ra'd 13:28", "source": "Diyanet Meali", "reviewed": true, "reviewedAt": "2026-12-08T10:00:00Z"},
      {"id": "a901", "kind": "ayet", "text": "Onaysız", "reference": "Fâtiha 1:1", "source": "Diyanet Meali", "reviewed": false},
      {"id": "a001", "kind": "ayet", "text": "Onaysız değişiklik", "reference": "Bakara 2:286", "source": "Diyanet Meali", "reviewed": false},
      {"id": "a902", "kind": "ayet", "text": "Künyesiz", "reference": " ", "source": "Diyanet Meali", "reviewed": true},
      {"id": "a903", "kind": "ayet", "text": "Kaynaksız", "reference": "Fâtiha 1:2", "source": "", "reviewed": true},
      {"id": "a904", "kind": "ayet", "text": "Kaynak alanı yok", "reference": "Fâtiha 1:3", "reviewed": true},
      {"id": "d001", "kind": "dua", "text": "Bilinmeyen tür", "reference": "X", "source": "Y", "reviewed": true},
      {"id": "a905", "kind": "ayet", "text": "Zaman damgası Z'siz", "reference": "Fâtiha 1:4", "source": "Y", "reviewed": true, "reviewedAt": "2026-12-08T10:00:00+03:00"},
      {"id": "h900", "kind": "hadis", "text": "Uzak hadis", "reference": "Müslim, Birr 32", "source": "Sahîh-i Müslim", "reviewed": true}
    ]}
    """

    @Test("Yalnızca reviewed: true ve künyesi dolu, biçimi geçerli öğeler alınır")
    func onlyReviewedAndReferencedItems() throws {
        let bundle = try ContentBundle.decode(json(Self.bundleJSON))
        #expect(bundle.items.map(\.id) == ["a002", "a900", "h900"])
        #expect(bundle.items.allSatisfy { $0.reviewed })
    }

    @Test("RC-AC-8: aynı id uzak sürümle değişir, yeni id eklenir, onaysız uzak öğe gömülüyü bozmaz")
    func mergeReplacesAndAdds() throws {
        let merged = Self.embedded.merged(with: try ContentBundle.decode(json(Self.bundleJSON)))
        #expect(merged.items(of: .ayet).map(\.id) == ["a001", "a002", "a900"])
        #expect(merged.items(of: .ayet).map(\.text) == ["Gömülü 1", "Uzak 2", "Uzak yeni"])
        #expect(merged.items(of: .hadis).map(\.id) == ["h001", "h900"])
    }

    @Test("RC-AC-8: birleşik havuzda seçici aynı tarih için deterministik kalır")
    func selectorDeterministicOnMergedPool() throws {
        let merged = Self.embedded.merged(with: try ContentBundle.decode(json(Self.bundleJSON)))
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let tz = TimeZone(identifier: "Europe/Istanbul")!
        let a = DailyContentSelector(repository: merged, seed: 7, timeZone: tz).item(.ayet, on: date)
        let b = DailyContentSelector(repository: merged, seed: 7, timeZone: tz).item(.ayet, on: date)
        #expect(a != nil && a == b)
    }

    @Test("items alanı yoksa ya da JSON bozuksa paket reddedilir")
    func invalidBundleRejected() {
        #expect(throws: (any Error).self) { try ContentBundle.decode(json(#"{"ogeler": []}"#)) }
        #expect(throws: (any Error).self) { try ContentBundle.decode(json(#"{"items": {}}"#)) }
    }
}

// MARK: - RC-T12 ramadan

@Suite("RC-T12 RamadanBundle + takvim birleştirme (RC-FR-033, 073, RC-AC-9, RC-AC-15)")
struct RamadanBundleTests {
    static let embedded = [
        RamadanPeriod(hijriYear: 1448, start: CivilDate(year: 2027, month: 2, day: 8),
                      end: CivilDate(year: 2027, month: 3, day: 8), source: .bundled),
    ]

    @Test("RC-AC-9: uzak onaylı kayıt aynı hicri yılın gömülü kaydının yerine geçer; end Bayram günüdür")
    func remoteReviewedRecordReplacesEmbedded() throws {
        let bundle = try RamadanBundle.decode(json("""
        {"years": [
          {"hijriYear": 1448, "start": "2027-02-09", "end": "2027-03-10",
           "specialDays": [{"date": "2027-03-06", "key": "kadir"}, {"date": "2027-03-10", "key": "bayram"}, {"date": "2027-03-01", "key": "asure"}],
           "reviewed": true, "yeniAlan": "x"},
          {"hijriYear": 1449, "start": "2028-01-28", "end": "2028-02-26", "reviewed": true}
        ]}
        """))
        let merged = RamadanCalendar.mergedPeriods(embedded: Self.embedded, remote: bundle)
        let calendar = RamadanCalendar(bundled: merged)

        let p1448 = calendar.period(hijriYear: 1448)
        #expect(p1448.start == CivilDate(year: 2027, month: 2, day: 9))
        #expect(p1448.end == CivilDate(year: 2027, month: 3, day: 9))
        #expect(p1448.dayCount == 29)
        #expect(p1448.source == .remote)
        #expect(!p1448.isEstimated)

        let p1449 = calendar.period(hijriYear: 1449)
        #expect(p1449.dayCount == 29 && p1449.source == .remote)

        let year = try #require(bundle.years.first { $0.hijriYear == 1448 })
        #expect(year.specialDays == [
            CivilDate(year: 2027, month: 3, day: 6): .kadir,
            CivilDate(year: 2027, month: 3, day: 10): .bayram,
        ])
    }

    @Test("Onaysız, geçersiz süreli ya da YYYY-MM-DD dışı kayıt reddedilir; gömülü kayıt kalır (RC-AC-15)")
    func invalidRecordsRejected() throws {
        let bundle = try RamadanBundle.decode(json("""
        {"years": [
          {"hijriYear": 1448, "start": "2027-02-09", "end": "2027-03-10", "reviewed": false},
          {"hijriYear": 1448, "start": "2027-02-09", "end": "2027-03-01", "reviewed": true},
          {"hijriYear": 1448, "start": "2027-02-09", "end": "2027-03-12", "reviewed": true},
          {"hijriYear": 1448, "start": "2027-03-10", "end": "2027-02-09", "reviewed": true},
          {"hijriYear": 1448, "start": "2027-2-9", "end": "2027-03-10", "reviewed": true},
          {"hijriYear": 1448, "start": "2027-02-09", "end": "2027-02-30", "reviewed": true},
          {"hijriYear": 1448, "start": "2027-02-09", "end": "2027-03-10", "specialDays": [{"date": "2027-3-6", "key": "kadir"}], "reviewed": true},
          {"hijriYear": 1448, "start": "2027-02-09", "end": "2027-03-10", "specialDays": [{"date": "2027-04-06", "key": "kadir"}], "reviewed": true},
          {"hijriYear": 1448, "end": "2027-03-10", "reviewed": true}
        ]}
        """))
        #expect(bundle.years.isEmpty)
        let merged = RamadanCalendar.mergedPeriods(embedded: Self.embedded, remote: bundle)
        #expect(merged == Self.embedded)
    }

    @Test("30 günlük Ramazan: end − start = 30 kabul edilir")
    func thirtyDayRamadan() throws {
        let bundle = try RamadanBundle.decode(json("""
        {"years": [{"hijriYear": 1450, "start": "2029-01-16", "end": "2029-02-15", "reviewed": true}]}
        """))
        let period = try #require(bundle.years.first?.period)
        #expect(period.dayCount == 30)
        #expect(period.end == CivilDate(year: 2029, month: 2, day: 14))
    }

    @Test("Takvim kaydı yoksa tahmin yolu aynen kalır; years alanı yoksa paket reddedilir")
    func fallbackAndRejection() throws {
        let empty = try RamadanBundle.decode(json(#"{"years": []}"#))
        #expect(RamadanCalendar.mergedPeriods(embedded: [], remote: empty).isEmpty)
        #expect(RamadanCalendar(bundled: []).period(hijriYear: 1451).isEstimated)
        #expect(throws: (any Error).self) { try RamadanBundle.decode(json("{}")) }
    }
}

// MARK: - RC-T13 copy

@Suite("RC-T13 CopyBundle + RamadanCopy onay kapısı (RC-FR-034, RC-AC-9)")
struct CopyBundleTests {
    static let bundleJSON = """
    {"strings": {
      "bayramGreeting": {"tr": "Ramazan bayramınız mübarek olsun", "reviewed": true, "yeniAlan": 1},
      "dayOrdinal": {"tr": "Ramazan'ın günü", "reviewed": false},
      "specialDays": {"reviewed": true},
      "sahurEndsAtImsak": {"tr": "", "reviewed": true},
      "tanimsizAnahtar": {"tr": "x", "reviewed": true}
    }}
    """

    @Test("RC-AC-9: gömülü onaysız anahtar uzak reviewed: true ile açılır, reviewed: false ile açılmaz")
    func remoteApprovalUnlocks() throws {
        let bundle = try CopyBundle.decode(json(Self.bundleJSON))
        #expect(bundle.reviewedStrings == [
            "bayramGreeting": "Ramazan bayramınız mübarek olsun",
            "tanimsizAnahtar": "x",
        ])
        let copy = RamadanCopy.shipped.merged(with: bundle)
        #expect(copy.isReviewed(.bayramGreeting))
        #expect(!copy.isReviewed(.dayOrdinal))
        #expect(!copy.isReviewed(.specialDays))
        #expect(!copy.isReviewed(.sahurEndsAtImsak))
        #expect(copy.bayramGreeting == "Ramazan bayramınız mübarek olsun")
    }

    @Test("Uzak paket gömülü onaylı anahtarı kapatamaz (Açık soru 5)")
    func remoteCannotLock() throws {
        let shipped = RamadanCopy(reviewedKeys: [.dayOrdinal])
        let copy = shipped.merged(with: try CopyBundle.decode(json(Self.bundleJSON)))
        #expect(copy.isReviewed(.dayOrdinal))
        #expect(copy.reviewedKeys == [.dayOrdinal, .bayramGreeting])
    }

    @Test("strings alanı yoksa paket reddedilir")
    func invalidBundleRejected() {
        #expect(throws: (any Error).self) { try CopyBundle.decode(json(#"{"strings": []}"#)) }
        #expect(throws: (any Error).self) { try CopyBundle.decode(json("{}")) }
    }
}

// MARK: - RC-T14 announcements

@Suite("RC-T14 AnnouncementsBundle + AnnouncementPicker (RC-FR-035, 073)")
struct AnnouncementsBundleTests {
    static let bundleJSON = """
    {"items": [
      {"id": "eski", "text": "Bitti", "startsAt": "2026-12-01T00:00:00Z", "endsAt": "2026-12-02T00:00:00Z", "minAppVersion": "1.0.0", "reviewed": true},
      {"id": "onaysiz", "text": "Onaysız", "startsAt": "2026-12-01T00:00:00Z", "endsAt": "2027-01-01T00:00:00Z", "minAppVersion": "1.0.0", "reviewed": false},
      {"id": "zsiz", "text": "Z'siz", "startsAt": "2026-12-01T00:00:00+03:00", "endsAt": "2027-01-01T00:00:00Z", "minAppVersion": "1.0.0", "reviewed": true},
      {"id": "ters", "text": "Ters aralık", "startsAt": "2027-01-01T00:00:00Z", "endsAt": "2026-12-01T00:00:00Z", "minAppVersion": "1.0.0", "reviewed": true},
      {"id": "surumsuz", "text": "Sürüm yok", "startsAt": "2026-12-01T00:00:00Z", "endsAt": "2027-01-01T00:00:00Z", "reviewed": true},
      {"id": "yeni-surum", "text": "Yeni sürüme", "startsAt": "2026-12-01T00:00:00Z", "endsAt": "2027-01-01T00:00:00Z", "minAppVersion": "2.0", "reviewed": true},
      {"id": "kadir", "text": "Kadir gecesi bu akşam", "startsAt": "2026-12-08T00:00:00Z", "endsAt": "2026-12-09T00:00:00Z", "minAppVersion": "1.0.0", "reviewed": true, "yeniAlan": 1},
      {"id": "ikinci", "text": "İkinci", "startsAt": "2026-12-01T00:00:00.5Z", "endsAt": "2027-01-01T00:00:00Z", "minAppVersion": "1.0", "reviewed": true}
    ]}
    """

    static func utc(_ s: String) -> Date { RFC3339Timestamp.parseUTC(s)! }

    @Test("Z ile bitmeyen, ters aralıklı, sürümsüz ya da onaysız öğe reddedilir")
    func validation() throws {
        let bundle = try AnnouncementsBundle.decode(json(Self.bundleJSON))
        #expect(bundle.items.map(\.id) == ["eski", "yeni-surum", "kadir", "ikinci"])
    }

    @Test("startsAt ≤ şimdi < endsAt, sürümü uygun ve kapatılmamış ilk öğe seçilir")
    func picker() throws {
        let picker = AnnouncementPicker(bundle: try AnnouncementsBundle.decode(json(Self.bundleJSON)))
        let v1 = AppVersion("1.0.0")!

        #expect(picker.current(at: Self.utc("2026-12-08T12:00:00Z"), appVersion: v1, dismissed: [])?.id == "kadir")
        #expect(picker.current(at: Self.utc("2026-12-08T12:00:00Z"), appVersion: AppVersion("2.0.0")!, dismissed: [])?.id == "yeni-surum")
        #expect(picker.current(at: Self.utc("2026-12-08T12:00:00Z"), appVersion: v1, dismissed: ["kadir"])?.id == "ikinci")
        // Başlangıç dahil, bitiş hariç.
        #expect(picker.current(at: Self.utc("2026-12-08T00:00:00Z"), appVersion: v1, dismissed: [])?.id == "kadir")
        #expect(picker.current(at: Self.utc("2026-12-09T00:00:00Z"), appVersion: v1, dismissed: [])?.id == "ikinci")
        #expect(picker.current(at: Self.utc("2027-02-01T00:00:00Z"), appVersion: v1, dismissed: []) == nil)
    }

    @Test("items alanı yoksa paket reddedilir")
    func invalidBundleRejected() {
        #expect(throws: (any Error).self) { try AnnouncementsBundle.decode(json("{}")) }
    }
}

// MARK: - RC-T15 cities

@Suite("RC-T15 CitiesBundle + CityOverrides aralık doğrulaması (RC-FR-036, RC-AC-10)")
struct CitiesBundleTests {
    static let bundleJSON = """
    {"overrides": [
      {"plateCode": 34, "latitude": 41.01, "longitude": 28.97, "elevation": 39, "yeniAlan": true},
      {"plateCode": 6, "latitude": 60.0, "longitude": 32.85, "elevation": 938},
      {"plateCode": 82, "latitude": 40.0, "longitude": 30.0, "elevation": 0},
      {"plateCode": 0, "latitude": 40.0, "longitude": 30.0, "elevation": 0},
      {"plateCode": 35, "latitude": 38.42, "longitude": 45.5, "elevation": 0},
      {"plateCode": 7, "latitude": 36.9, "longitude": 30.7, "elevation": 5001},
      {"plateCode": 1, "latitude": 37.0, "longitude": 35.3, "elevation": -51},
      {"plateCode": 16, "latitude": 40.18, "longitude": 29.06},
      {"plateCode": 42, "latitude": 35.5, "longitude": 25.5, "elevation": -50},
      {"plateCode": 81, "latitude": 42.5, "longitude": 45.0, "elevation": 5000}
    ]}
    """

    @Test("RC-AC-10: plaka 34 düzeltmesi uygulanır; enlemi 60 olan ve aralık dışı kayıtlar reddedilir; sınırlar dahildir")
    func rangeValidation() throws {
        let overrides = CityOverrides(bundle: try CitiesBundle.decode(json(Self.bundleJSON)))
        #expect(overrides.plateCodes == [34, 42, 81])
        #expect(overrides.coordinates(forPlate: 34) == Coordinates(latitude: 41.01, longitude: 28.97, elevation: 39))
        #expect(overrides.coordinates(forPlate: 6) == nil)
    }

    @Test("apply: düzeltmesi olan plaka değişir, olmayan aynen kalır")
    func apply() throws {
        let overrides = CityOverrides(bundle: try CitiesBundle.decode(json(Self.bundleJSON)))
        let istanbul = Coordinates(latitude: 41.0082, longitude: 28.9784, elevation: 0)
        let ankara = Coordinates(latitude: 39.9334, longitude: 32.8597, elevation: 0)
        #expect(overrides.apply(to: istanbul, plateCode: 34) == Coordinates(latitude: 41.01, longitude: 28.97, elevation: 39))
        #expect(overrides.apply(to: ankara, plateCode: 6) == ankara)
        #expect(overrides.affects(plateCode: 34) && !overrides.affects(plateCode: 6))
        #expect(CityOverrides.none.apply(to: istanbul, plateCode: 34) == istanbul)
    }

    @Test("overrides alanı yoksa paket reddedilir")
    func invalidBundleRejected() {
        #expect(throws: (any Error).self) { try CitiesBundle.decode(json("{}")) }
    }
}

// MARK: - Ortak biçim

@Suite("RC-FR-073 takvim günü biçimi")
struct CalendarDayFormatTests {
    @Test("Yalnızca YYYY-MM-DD ve gerçek takvim günü kabul edilir")
    func strictCalendarDay() {
        #expect(CivilDate(strictISO: "2027-02-08") == CivilDate(year: 2027, month: 2, day: 8))
        #expect(CivilDate(strictISO: "2028-02-29") != nil)
        for bad in ["2027-2-8", "2027-02-8", "27-02-08", "2027-02-29", "2027-13-01", "2027-00-10",
                    "2027-02-08T00:00:00Z", "2027/02/08", " 2027-02-08", "2027-02-0a", "+2027-02-08"] {
            #expect(CivilDate(strictISO: bad) == nil, "\(bad)")
        }
    }
}
