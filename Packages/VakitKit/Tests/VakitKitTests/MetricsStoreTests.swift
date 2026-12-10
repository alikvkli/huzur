import Foundation
import VakitKit
import Testing

@Suite("Metrik: izin listesi, yerel gün ve MetricsStore (RC-T20)")
struct MetricsStoreTests {
    static let istanbul = TimeZone(identifier: "Europe/Istanbul")!

    static func day(_ raw: String) -> MetricsDay {
        MetricsDay(rawValue: raw)!
    }

    // MARK: - İzin listesi (RC-FR-050)

    @Test("İzin listesi tam olarak sözleşme §4'teki beş anahtardır")
    func allowlistMatchesContract() {
        let keys = Set(MetricsCounter.allCases.map(\.rawValue))
        #expect(keys == ["app_open", "notif_permission_on", "ramadan_mode_on", "widget_installed", "qibla_open"])
    }

    @Test("Listede olmayan anahtar sayaca dönüşmez")
    func unknownKeyIsRejected() {
        #expect(MetricsCounter(rawValue: "city") == nil)
        #expect(MetricsCounter(rawValue: "device_id") == nil)
    }

    @Test("Durum sayaçları ile olay sayaçları ayrılır")
    func counterKinds() {
        #expect(MetricsCounter.appOpen.isState == false)
        #expect(MetricsCounter.qiblaOpen.isState == false)
        #expect(MetricsCounter.notifPermissionOn.isState)
        #expect(MetricsCounter.ramadanModeOn.isState)
        #expect(MetricsCounter.widgetInstalled.isState)
    }

    // MARK: - Yerel gün (RC-FR-051, RC-FR-073)

    @Test("Gün, cihazın yerel takvim gününe göre YYYY-MM-DD biçimindedir")
    func localDayFormatting() throws {
        // 2027-02-07T22:30:00Z → İstanbul'da 2027-02-08 01:30
        let date = try #require(ISO8601DateFormatter().date(from: "2027-02-07T22:30:00Z"))
        #expect(MetricsDay(date: date, timeZone: Self.istanbul).rawValue == "2027-02-08")
        #expect(MetricsDay(date: date, timeZone: TimeZone(identifier: "UTC")!).rawValue == "2027-02-07")
    }

    @Test("Biçim dışı gün dizgileri reddedilir", arguments: ["2027-2-8", "2027-02-30", "27-02-08", "2027/02/08", "2027-02-08T00:00:00Z", ""])
    func invalidDayStrings(raw: String) {
        #expect(MetricsDay(rawValue: raw) == nil)
    }

    @Test("Gün aritmetiği ay ve yıl sınırını geçer")
    func dayArithmetic() {
        #expect(Self.day("2027-03-01").adding(days: -1).rawValue == "2027-02-28")
        #expect(Self.day("2026-12-31").adding(days: 1).rawValue == "2027-01-01")
        #expect(Self.day("2026-12-08").adding(days: -7).rawValue == "2026-12-01")
        #expect(Self.day("2026-12-01") < Self.day("2026-12-08"))
    }

    // MARK: - Sayım ve kırpma (RC-FR-051, RC-AC-11)

    @Test("Olay sayacı artar; 1000'de kırpılır")
    func incrementClamps() {
        var store = MetricsStore()
        let today = Self.day("2026-12-08")
        store.increment(.appOpen, on: today)
        store.increment(.appOpen, on: today)
        #expect(store.counters(for: today)[.appOpen] == 2)

        store.increment(.qiblaOpen, by: 1500, on: today)
        #expect(store.counters(for: today)[.qiblaOpen] == 1000)
        store.increment(.qiblaOpen, on: today)
        #expect(store.counters(for: today)[.qiblaOpen] == 1000)

        store.increment(.appOpen, by: -50, on: today)
        #expect(store.counters(for: today)[.appOpen] == 2, "Negatif artış yok sayılır")
    }

    @Test("Durum sayaçları 0/1 değerlidir ve günün son durumunu yansıtır")
    func stateCounters() {
        var store = MetricsStore()
        let today = Self.day("2026-12-08")
        store.setState(.notifPermissionOn, true, on: today)
        store.setState(.notifPermissionOn, true, on: today)
        #expect(store.counters(for: today)[.notifPermissionOn] == 1)
        store.setState(.notifPermissionOn, false, on: today)
        #expect(store.counters(for: today)[.notifPermissionOn] == 0)

        // Durum sayacı artırılamaz; olay sayacı durum olarak ayarlanamaz.
        store.increment(.widgetInstalled, by: 5, on: today)
        #expect(store.counters(for: today)[.widgetInstalled] == 0)
        store.setState(.appOpen, true, on: today)
        #expect(store.counters(for: today)[.appOpen] == 0)
    }

    @Test("Yeni gün, bilinen son durumları devralır")
    func newDayCarriesStates() {
        var store = MetricsStore()
        store.setState(.ramadanModeOn, true, on: Self.day("2026-12-07"))
        store.increment(.appOpen, on: Self.day("2026-12-08"))
        let counters = store.counters(for: Self.day("2026-12-08"))
        #expect(counters[.ramadanModeOn] == 1)
        #expect(counters[.appOpen] == 1)
    }

    @Test("Gün sayaçları her zaman izin listesinin tamamını içerir")
    func countersAreComplete() {
        var store = MetricsStore()
        let today = Self.day("2026-12-08")
        store.increment(.appOpen, on: today)
        #expect(Set(store.counters(for: today).keys) == Set(MetricsCounter.allCases))
    }

    // MARK: - Yerel 7 gün penceresi ve bekleyen günler (RC-FR-053)

    @Test("Bugünden 7 günden eski günler atılır")
    func trimsOldDays() {
        var store = MetricsStore()
        for raw in ["2026-11-30", "2026-12-01", "2026-12-05", "2026-12-08"] {
            store.increment(.appOpen, on: Self.day(raw))
        }
        store.trim(today: Self.day("2026-12-08"))
        #expect(store.recordedDays == [Self.day("2026-12-01"), Self.day("2026-12-05"), Self.day("2026-12-08")])
    }

    @Test("Bekleyen günler yalnızca tamamlanmış günlerdir, eskiden yeniye sıralı")
    func pendingDaysExcludeToday() {
        var store = MetricsStore()
        for raw in ["2026-12-08", "2026-12-06", "2026-12-07"] {
            store.increment(.appOpen, on: Self.day(raw))
        }
        #expect(store.pendingDays(before: Self.day("2026-12-08")) == [Self.day("2026-12-06"), Self.day("2026-12-07")])
    }

    @Test("Gün silme ve tümünü temizleme")
    func removeAndClear() {
        var store = MetricsStore()
        store.setState(.widgetInstalled, true, on: Self.day("2026-12-07"))
        store.increment(.appOpen, on: Self.day("2026-12-08"))
        store.remove(Self.day("2026-12-07"))
        #expect(store.recordedDays == [Self.day("2026-12-08")])

        store.markAttempt(on: Self.day("2026-12-08"))
        store.clear()
        #expect(store.recordedDays.isEmpty)
        #expect(store.lastAttemptDay == nil)
        // Temizlik bilinen durumları da unutur.
        store.increment(.appOpen, on: Self.day("2026-12-09"))
        #expect(store.counters(for: Self.day("2026-12-09"))[.widgetInstalled] == 0)
    }

    @Test("Codable gidiş-dönüş durumu korur")
    func codableRoundTrip() throws {
        var store = MetricsStore()
        store.increment(.appOpen, by: 3, on: Self.day("2026-12-07"))
        store.setState(.ramadanModeOn, true, on: Self.day("2026-12-08"))
        store.markAttempt(on: Self.day("2026-12-08"))
        let data = try JSONEncoder().encode(store)
        let decoded = try JSONDecoder().decode(MetricsStore.self, from: data)
        #expect(decoded == store)
    }

    @Test("UserDefaults kalıcılığı gidiş-dönüş yapar; bozuk veri boş depo verir")
    func userDefaultsPersistence() throws {
        let suite = "vakit.metrics.test.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let persistence = UserDefaultsMetricsPersistence(defaults: defaults)

        #expect(persistence.load() == MetricsStore())
        var store = MetricsStore()
        store.increment(.qiblaOpen, on: Self.day("2026-12-08"))
        persistence.save(store)
        #expect(persistence.load() == store)

        defaults.set(Data("bozuk".utf8), forKey: UserDefaultsMetricsPersistence.defaultKey)
        #expect(persistence.load() == MetricsStore())
    }
}
