import Foundation
import VakitKit
import Synchronization
import Testing

/// Test için bellek içi kalıcılık.
final class InMemoryMetricsPersistence: MetricsPersistence {
    private let stored: Mutex<MetricsStore>
    init(_ store: MetricsStore = MetricsStore()) { stored = Mutex(store) }
    func load() -> MetricsStore { stored.withLock { $0 } }
    func save(_ store: MetricsStore) { stored.withLock { $0 = store } }
}

@Suite("Metrik: MetricsClient.flushIfDue (RC-T21)")
struct MetricsClientTests {
    static let istanbul = TimeZone(identifier: "Europe/Istanbul")!

    /// İstanbul saatiyle 2026-12-08 12:00.
    static let today = Date(timeIntervalSince1970: 1_796_720_400)
    static let yesterday = today.addingTimeInterval(-86_400)
    static let tomorrow = today.addingTimeInterval(86_400)

    static func day(_ raw: String) -> MetricsDay { MetricsDay(rawValue: raw)! }

    struct Fixture {
        let stub: MetricsStubURLProtocol.Stub
        let persistence: InMemoryMetricsPersistence
        let client: MetricsClient
    }

    static func makeFixture(replies: [MetricsStubURLProtocol.Reply] = [.status(204)], store: MetricsStore = MetricsStore()) -> Fixture {
        let stub = MetricsStubURLProtocol.register(replies: replies)
        let persistence = InMemoryMetricsPersistence(store)
        let client = MetricsClient(
            apiBaseURL: stub.baseURL,
            appVersion: AppVersion(major: 1, minor: 2, patch: 0),
            osMajor: 18,
            session: MetricsStubURLProtocol.makeSession(),
            persistence: persistence
        )
        return Fixture(stub: stub, persistence: persistence, client: client)
    }

    /// Dünden sayaçları olan bir fikstür.
    static func makeFixtureWithYesterday(replies: [MetricsStubURLProtocol.Reply] = [.status(204)]) async -> Fixture {
        let fixture = makeFixture(replies: replies)
        await fixture.client.record(.appOpen, now: yesterday, enabled: true, flagEnabled: true)
        await fixture.client.record(.appOpen, now: yesterday, enabled: true, flagEnabled: true)
        await fixture.client.setState(.notifPermissionOn, true, now: yesterday, enabled: true, flagEnabled: true)
        return fixture
    }

    @Test("Saat sabiti İstanbul'da 2026-12-08'dir")
    func fixtureSanity() {
        #expect(MetricsDay(date: Self.today, timeZone: Self.istanbul).rawValue == "2026-12-08")
    }

    // MARK: - Gövde şeması (RC-FR-052, RC-AC-11)

    @Test("İstek: POST /public/v1/metrics, gövde anahtarları tam olarak sözleşme şeması, tanımlayıcı yok")
    func payloadMatchesContractSchema() async throws {
        let fixture = await Self.makeFixtureWithYesterday()
        let outcome = await fixture.client.flushIfDue(now: Self.today, enabled: true, flagEnabled: true, isConstrained: false)
        #expect(outcome == .sent(Self.day("2026-12-07")))

        let recorded = try #require(fixture.stub.requests.first)
        #expect(fixture.stub.requests.count == 1)
        #expect(recorded.request.httpMethod == "POST")
        let url = try #require(recorded.request.url)
        #expect(url.path() == "/public/v1/metrics")
        #expect(url.query() == nil, "Sorgu parametresi yok")
        #expect(url.host() == fixture.stub.baseURL.host())

        // Başlıklar: yalnızca içerik türü; çerez/kimlik/ETag yok (RC-FR-002).
        let headers = recorded.request.allHTTPHeaderFields ?? [:]
        #expect(headers["Content-Type"] == "application/json")
        for forbidden in ["Cookie", "Authorization", "If-None-Match", "X-Device-Id"] {
            #expect(headers[forbidden] == nil)
        }
        #expect(recorded.request.allowsConstrainedNetworkAccess == false)

        let json = try recorded.jsonObject()
        #expect(Set(json.keys) == ["day", "appVersion", "osMajor", "platform", "counters"])
        #expect(json["day"] as? String == "2026-12-07")
        #expect(json["appVersion"] as? String == "1.2.0")
        #expect(json["osMajor"] as? Int == 18)
        #expect(json["platform"] as? String == "ios")
        let counters = try #require(json["counters"] as? [String: Int])
        #expect(counters == [
            "app_open": 2,
            "notif_permission_on": 1,
            "ramadan_mode_on": 0,
            "widget_installed": 0,
            "qibla_open": 0,
        ])
    }

    @Test("Gövde, 1500 değerini 1000'e kırpılmış gönderir")
    func payloadClampsValues() async throws {
        let fixture = Self.makeFixture()
        for _ in 0..<1500 {
            await fixture.client.record(.qiblaOpen, now: Self.yesterday, enabled: true, flagEnabled: true)
        }
        _ = await fixture.client.flushIfDue(now: Self.today, enabled: true, flagEnabled: true, isConstrained: false)
        let json = try #require(try fixture.stub.requests.first?.jsonObject())
        let counters = try #require(json["counters"] as? [String: Int])
        #expect(counters["qibla_open"] == 1000)
    }

    // MARK: - Günde en fazla bir kez (RC-FR-052, RC-FR-053)

    @Test("Aynı gün ikinci gönderim yapılmaz; ertesi gün sıradaki gün gönderilir")
    func atMostOncePerDay() async throws {
        let fixture = Self.makeFixture()
        await fixture.client.record(.appOpen, now: Self.yesterday.addingTimeInterval(-86_400), enabled: true, flagEnabled: true)
        await fixture.client.record(.appOpen, now: Self.yesterday, enabled: true, flagEnabled: true)

        #expect(await fixture.client.flushIfDue(now: Self.today, enabled: true, flagEnabled: true, isConstrained: false) == .sent(Self.day("2026-12-06")))
        #expect(await fixture.client.flushIfDue(now: Self.today, enabled: true, flagEnabled: true, isConstrained: false) == .alreadyAttemptedToday)
        #expect(fixture.stub.requests.count == 1)

        #expect(await fixture.client.flushIfDue(now: Self.tomorrow, enabled: true, flagEnabled: true, isConstrained: false) == .sent(Self.day("2026-12-07")))
        #expect(fixture.stub.requests.count == 2)
    }

    @Test("Eşzamanlı iki tur tek istek üretir")
    func concurrentFlushesSendOnce() async {
        let fixture = await Self.makeFixtureWithYesterday()
        async let first = fixture.client.flushIfDue(now: Self.today, enabled: true, flagEnabled: true, isConstrained: false)
        async let second = fixture.client.flushIfDue(now: Self.today, enabled: true, flagEnabled: true, isConstrained: false)
        let outcomes = await [first, second]
        #expect(outcomes.contains(.sent(Self.day("2026-12-07"))))
        #expect(outcomes.contains(.alreadyAttemptedToday))
        #expect(fixture.stub.requests.count == 1)
    }

    @Test("Bugünün sayaçları gönderilmez")
    func todayIsNotSent() async {
        let fixture = Self.makeFixture()
        await fixture.client.record(.appOpen, now: Self.today, enabled: true, flagEnabled: true)
        #expect(await fixture.client.flushIfDue(now: Self.today, enabled: true, flagEnabled: true, isConstrained: false) == .nothingPending)
        #expect(fixture.stub.requests.isEmpty)
        // Hiçbir şey gönderilmediyse gün hakkı harcanmaz.
        #expect(await fixture.client.snapshot.lastAttemptDay == nil)
    }

    @Test("Türkiye'de gece yarısı tamamlanan gün UTC'de gün değişmeden gönderilebilir")
    func istanbulMidnightMakesPreviousDayEligible() async {
        let fixture = Self.makeFixture()
        let midnight = Self.today.addingTimeInterval(-12 * 3_600)
        let beforeMidnight = midnight.addingTimeInterval(-1)
        await fixture.client.record(.appOpen, now: beforeMidnight, enabled: true, flagEnabled: true)
        #expect(await fixture.client.flushIfDue(now: beforeMidnight, enabled: true, flagEnabled: true, isConstrained: false) == .nothingPending)
        #expect(await fixture.client.flushIfDue(now: midnight, enabled: true, flagEnabled: true, isConstrained: false) == .sent(Self.day("2026-12-07")))
    }

    // MARK: - Kapatma ve Düşük Veri (RC-FR-054, 055, 062, RC-AC-11)

    @Test("Ayar kapalıyken istek gitmez, bekleyen sayaçlar silinir, sayım durur")
    func settingOffSendsNothing() async {
        let fixture = await Self.makeFixtureWithYesterday()
        #expect(await fixture.client.flushIfDue(now: Self.today, enabled: false, flagEnabled: true, isConstrained: false) == .disabled)
        #expect(fixture.stub.requests.isEmpty)
        #expect(fixture.persistence.load().recordedDays.isEmpty)

        await fixture.client.record(.appOpen, now: Self.today, enabled: false, flagEnabled: true)
        #expect(fixture.persistence.load().recordedDays.isEmpty)
    }

    @Test("flags.metrics kapalıyken istek gitmez ve sayım yapılmaz")
    func flagOffSendsNothing() async {
        let fixture = await Self.makeFixtureWithYesterday()
        #expect(await fixture.client.flushIfDue(now: Self.today, enabled: true, flagEnabled: false, isConstrained: false) == .disabled)
        #expect(fixture.stub.requests.isEmpty)

        await fixture.client.setState(.ramadanModeOn, true, now: Self.today, enabled: true, flagEnabled: false)
        #expect(fixture.persistence.load().recordedDays.isEmpty)
    }

    @Test("Düşük Veri/Güç modunda istek gitmez, sayaçlar saklanır ve gün hakkı harcanmaz")
    func constrainedSendsNothing() async {
        let fixture = await Self.makeFixtureWithYesterday()
        #expect(await fixture.client.flushIfDue(now: Self.today, enabled: true, flagEnabled: true, isConstrained: true) == .constrained)
        #expect(fixture.stub.requests.isEmpty)
        #expect(fixture.persistence.load().recordedDays == [Self.day("2026-12-07")])

        #expect(await fixture.client.flushIfDue(now: Self.today, enabled: true, flagEnabled: true, isConstrained: false) == .sent(Self.day("2026-12-07")))
    }

    @Test("clear() bekleyen tüm sayaçları siler")
    func clearRemovesPending() async {
        let fixture = await Self.makeFixtureWithYesterday()
        await fixture.client.clear()
        #expect(fixture.persistence.load() == MetricsStore())
    }

    // MARK: - Yanıt işleme (RC-FR-053)

    @Test("204 ve kalıcı 4xx günü siler; 429, 5xx ve ağ hatası saklar", arguments: [
        (MetricsStubURLProtocol.Reply.status(204), false),
        (.status(400), false),
        (.status(429), true),
        (.status(500), true),
        (.status(503), true),
        (.failure(.notConnectedToInternet), true),
        (.failure(.timedOut), true),
    ])
    func responseHandling(reply: MetricsStubURLProtocol.Reply, keepsDay: Bool) async {
        let fixture = await Self.makeFixtureWithYesterday(replies: [reply])
        _ = await fixture.client.flushIfDue(now: Self.today, enabled: true, flagEnabled: true, isConstrained: false)
        #expect(fixture.stub.requests.count == 1)
        let stored = fixture.persistence.load()
        #expect(stored.recordedDays.contains(Self.day("2026-12-07")) == keepsDay)
        #expect(stored.lastAttemptDay == Self.day("2026-12-08"), "Deneme günü her durumda işaretlenir")
    }

    @Test("Saklanan gün ertesi gün yeniden denenir", arguments: [429, 500])
    func retainedDayIsRetried(status: Int) async {
        let fixture = await Self.makeFixtureWithYesterday(replies: [.status(status), .status(204)])
        #expect(await fixture.client.flushIfDue(now: Self.today, enabled: true, flagEnabled: true, isConstrained: false) == .retained(Self.day("2026-12-07")))
        #expect(await fixture.client.flushIfDue(now: Self.today, enabled: true, flagEnabled: true, isConstrained: false) == .alreadyAttemptedToday)
        #expect(await fixture.client.flushIfDue(now: Self.tomorrow, enabled: true, flagEnabled: true, isConstrained: false) == .sent(Self.day("2026-12-07")))
        #expect(fixture.stub.requests.count == 2)
    }

    @Test("7 günden eski gün gönderilmeden atılır")
    func staleDaysAreDropped() async {
        let fixture = Self.makeFixture()
        let eightDaysAgo = Self.today.addingTimeInterval(-8 * 86_400)
        await fixture.client.record(.appOpen, now: eightDaysAgo, enabled: true, flagEnabled: true)
        #expect(await fixture.client.flushIfDue(now: Self.today, enabled: true, flagEnabled: true, isConstrained: false) == .nothingPending)
        #expect(fixture.stub.requests.isEmpty)
        #expect(fixture.persistence.load().recordedDays.isEmpty)
    }

    @Test("Durum istemci yeniden kurulduğunda kalıcılıktan okunur")
    func reloadsFromPersistence() async {
        let first = await Self.makeFixtureWithYesterday()
        let second = MetricsClient(
            apiBaseURL: first.stub.baseURL,
            appVersion: AppVersion(major: 1, minor: 2, patch: 0),
            osMajor: 18,
            timeZone: Self.istanbul,
            session: MetricsStubURLProtocol.makeSession(),
            persistence: first.persistence
        )
        #expect(await second.flushIfDue(now: Self.today, enabled: true, flagEnabled: true, isConstrained: false) == .sent(Self.day("2026-12-07")))
    }
}
