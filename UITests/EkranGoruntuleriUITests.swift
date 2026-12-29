import XCTest

/// Android ile karşılaştırma için her ekranın görüntüsünü alır (issue #260, #261).
/// Yalnızca `SHOT_DIR` verildiğinde çalışır; bkz. `.github/workflows/ekran-goruntuleri.yml`.
/// Bir öğe bulunamazsa test durmaz: eksik ekran `eksik-….txt` olarak yazılır, kalan ekranlar yine çekilir.
@MainActor
final class EkranGoruntuleriUITests: XCTestCase {
    private var directory: URL!
    private var app: XCUIApplication!

    override func setUp() async throws {
        guard let path = ProcessInfo.processInfo.environment["SHOT_DIR"], !path.isEmpty else {
            throw XCTSkip("SHOT_DIR verilmedi")
        }
        directory = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    private func launch(now: String = "2026-12-14T14:00:00+03:00", city: String? = "Ankara", content: [[String: Any]]? = nil) throws {
        app = XCUIApplication()
        try app.useRemoteFixture(flags: [
            "greetings": true, "hatimGroups": true, "quranReader": true, "kerahat": true,
            "religiousDays": true,
        ], replacing: content.map { ["content": ["items": $0]] } ?? [:])
        app.launchArguments = [
            "-uiTestReset", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR",
            "-uiTestNow", now, "-uiTestGreetingsFixture", "-uiTestHatimGroup", "founder",
            "-ApplePersistenceIgnoreState", "YES",
        ] + (city.map { ["-uiTestCity", $0] } ?? [])
        app.launch()
    }

    private func shot(_ name: String) throws {
        Thread.sleep(forTimeInterval: 0.8)
        // Uygulama görüntüsü yavaş Mac'te zaman aşımına uğrayabiliyor; ekranın kendisi çekilir.
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: directory.appendingPathComponent("\(name).png"))
    }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@ OR label == %@", id, id)).firstMatch
    }

    @discardableResult
    private func tap(_ id: String) throws -> Bool {
        let target = element(id)
        if target.waitForExistence(timeout: 5) {
            for _ in 0..<5 where !target.isHittable { app.swipeUp() }
        }
        guard target.exists, target.isHittable else {
            let file = directory.appendingPathComponent("eksik-\(id.replacingOccurrences(of: "/", with: "-")).txt")
            try app.debugDescription.write(to: file, atomically: true, encoding: .utf8)
            return false
        }
        target.tap()
        return true
    }

    private func tab(_ name: String) {
        let button = app.tabBars.buttons[name]
        if button.waitForExistence(timeout: 15) { button.tap() }
    }

    private func back() {
        let button = app.navigationBars.buttons.element(boundBy: 0)
        if button.exists, button.isHittable { button.tap() }
    }

    func testVakitler() throws {
        try launch()
        tab("Vakitler")
        try shot("HOME")
        app.swipeUp()
        try shot("HOME_2")
        app.swipeDown()
        if try tap("home.religiousDays") { try shot("RELIGIOUS_DAYS"); back() }
        if try tap("home.qibla") { try shot("QIBLA"); try tap("qibla.close") }
        if try tap("home.city") { try shot("CITY") }
    }

    /// İçerik üst çubuğun altına yarım kaydırılır: çubuğun altında çizgi olmamalı (issue #272).
    func testUstCubuk() throws {
        try launch()
        try scrolledShot("BAR_HOME")
        tab("Ayarlar")
        try scrolledShot("BAR_SETTINGS")
        tab("İbadet")
        if try tap("worship.prayer") { try scrolledShot("BAR_TRACKING"); back() }
        if try tap("worship.fasting") { try scrolledShot("BAR_FASTING") }
    }

    private func scrolledShot(_ name: String) throws {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        start.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42)),
                    withVelocity: .slow, thenHoldForDuration: 0.3)
        try shot(name)
    }

    func testGunlukDetay() throws {
        try launch(content: [[
            "id": "h", "kind": "hadis", "text": "Sizin en hayırlınız, Kur'an'ı öğrenen ve öğretendir.",
            "reference": "Buhârî, 5027", "source": "Test", "reviewed": true,
            "detail": [
                "explanation": "Açıklama metni", "lessons": ["Birinci ders", "İkinci ders"],
                "credit": ["name": "HadeethEnc.com"],
            ] as [String: Any],
        ]])
        if try tap("home.favorites") { try shot("FAVORITES"); try tap("Kapat") }
        if try tap("daily.hadis.detail") { try shot("DAILY_DETAIL") }
    }

    func testKesfet() throws {
        try launch()
        tab("Keşfet")
        Thread.sleep(forTimeInterval: 3)
        try shot("GREETINGS")
        if try tap("greetings.category") { try shot("GREETINGS_CATEGORY") }
    }

    func testIbadet() throws {
        try launch()
        tab("İbadet")
        try shot("WORSHIP")
        for (id, name) in [("prayer", "TRACKING"), ("fasting", "FASTING"), ("dhikr", "DHIKR"), ("hatim", "HATIM")] {
            if try tap("worship.\(id)") { try shot(name); app.swipeUp(); try shot("\(name)_2"); back() }
        }
        if try tap("worship.group.Aile hatmi") { try shot("HATIM_GROUP"); app.swipeUp(); try shot("HATIM_GROUP_2") }
    }

    func testKaza() throws {
        try launch()
        tab("İbadet")
        if try tap("worship.prayer"), try tap("Kaza namazları") { try shot("QADA") }
    }

    func testZikirmatik() throws {
        try launch()
        tab("İbadet")
        guard try tap("worship.dhikr") else { return }
        if try tap("Geçmiş") { try shot("DHIKR_HISTORY"); try tap("Kapat") }
        if try tap("Zikirlerim") { try shot("DHIKR_LIST"); if try tap("dhikr.list.add") { try shot("DHIKR_EDIT") } }
    }

    func testHatim() throws {
        try launch()
        tab("İbadet")
        if try tap("worship.hatim.start") { try shot("HATIM_START"); try tap("hatim.confirm"); try tap("worship.hatim"); try shot("HATIM_ACTIVE") }
        guard try tap("hatim.openReader") else { return }
        try shot("READER")
        try tap("reader.bookmark")
        try shot("READER_BOOKMARK")
        guard try tap("reader.juz") else { return }
        try shot("READER_GO")
        if try tap("Ayraçlar") { try shot("READER_BOOKMARKS") }
    }

    func testAyarlar() throws {
        try launch()
        tab("Ayarlar")
        try shot("SETTINGS")
        app.swipeUp()
        try shot("SETTINGS_2")
        app.swipeDown()
        let pages = [
            ("Konum", "SETTINGS_LOCATION"), ("Bildirimler", "SETTINGS_NOTIFICATIONS"),
            ("settings.prayerTracking", "SETTINGS_PRAYER_TRACKING"), ("settings.fasting", "SETTINGS_FASTING"),
            ("settings.hatim", "SETTINGS_HATIM"), ("Günün ayeti ve hadisi", "SETTINGS_DAILY_CONTENT"),
            ("Zikirmatik", "SETTINGS_DHIKR"), ("Vakit geri sayımı", "SETTINGS_COUNTDOWN"),
            ("settings.usageStatisticsRow", "SETTINGS_USAGE_STATISTICS"), ("settings.about", "ABOUT"),
        ]
        for (id, name) in pages {
            // Satır etiketi değerle birleşir ("Konum, Ankara"); kimliği olmayanlar baş harfleriyle bulunur.
            let row = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label BEGINSWITH %@", id, id)).firstMatch
            for _ in 0..<4 where !(row.exists && row.isHittable) { app.swipeUp() }
            guard row.exists, row.isHittable else {
                try app.debugDescription.write(
                    to: directory.appendingPathComponent("eksik-\(name).txt"), atomically: true, encoding: .utf8)
                continue
            }
            row.tap()
            try shot(name)
            app.swipeUp()
            try shot("\(name)_2")
            back()
        }
    }

    /// Uyarı, menü, saat seçici ve alttan açılan sayfa: renk, köşe ve gölge ölçüsü için.
    func testBilesenler() throws {
        try launch()
        tab("İbadet")
        if try tap("worship.groups.add") {
            try shot("C_MENU")
            if try tap("Grup kur") { try shot("C_GROUP_CREATE"); try tap("İptal") }
        }
        if try tap("worship.dhikr") {
            if try tap("dhikr.count") { try shot("DHIKR_ONE") }
            if try tap("Sıfırla") { try shot("C_ALERT"); try tap("Vazgeç") }
            back()
        }
        tab("Ayarlar")
        if try tap("settings.appearance") { try shot("C_PICKER"); try tap("Koyu") }
        try shot("DARK_SETTINGS")
        tab("İbadet")
        try shot("DARK_WORSHIP")
    }

    func testRamazan() throws {
        try launch(now: "2027-02-15T14:00:00+03:00")
        try shot("R_HOME")
        if try tap("home.imsakiyeLink") { try shot("R_IMSAKIYE"); try tap("Kapat") }
        tab("İbadet")
        try shot("R_WORSHIP")
        tab("Ayarlar")
        if try tap("settings.ramadan") { try shot("R_SETTINGS_RAMADAN") }
    }

    func testKurulum() throws {
        try launch(city: nil)
        try shot("ONB1")
        if try tap("onboarding_pick_city") { try shot("ONB3") }
        // Şehir seçilince vakitlerin hazır olduğu adım gelir.
        if try tap("Ankara") { try shot("ONB2") }
        if try tap("onboarding_continue") { try shot("ONB4") }
    }
}
