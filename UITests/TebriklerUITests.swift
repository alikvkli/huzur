import XCTest

final class TebriklerUITests: XCTestCase {
    @MainActor
    func testFeedPagesPlaysVideoAndKeepsFavorites() throws {
        let app = try launch()
        XCTAssertTrue(caption(app, "Örnek tebrik 1").waitForExistence(timeout: 10))
        attach(app, "1-gorsel")

        // Aşağı çekerek yenileme: fikstürde sunucu yoktur, bu yüzden hata iletisi beklenir.
        app.swipeDown(velocity: .slow)
        let refreshError = app.alerts["Keşfet yenilenemedi"]
        XCTAssertTrue(refreshError.waitForExistence(timeout: 5), "Aşağı çekme yenilemeyi başlatmalı")
        refreshError.buttons["Tamam"].tap()

        app.swipeUp()
        XCTAssertTrue(caption(app, "Örnek tebrik 2").waitForExistence(timeout: 5))
        let sound = app.buttons["greetings.sound"]
        XCTAssertTrue(sound.waitForExistence(timeout: 5), "Video kendiliğinden oynamalı")
        XCTAssertEqual(sound.label, "Sesi aç")
        let indicator = app.buttons["greetings.soundIndicator"]
        XCTAssertTrue(indicator.waitForExistence(timeout: 3), "Sessiz oynatma göstergesi görünmeli")
        XCTAssertEqual(indicator.label, "Sesi aç")
        sound.tap()
        XCTAssertEqual(sound.label, "Sesi kapat")
        XCTAssertEqual(indicator.label, "Sesi kapat")

        // Ses tercihi akış boyunca korunur: videodan çıkıp geri gelince yeniden açmak gerekmez.
        app.swipeUp()
        XCTAssertTrue(caption(app, "Örnek tebrik 3").waitForExistence(timeout: 5))
        app.swipeDown()
        XCTAssertTrue(caption(app, "Örnek tebrik 2").waitForExistence(timeout: 5))
        XCTAssertTrue(sound.waitForExistence(timeout: 5))
        XCTAssertEqual(sound.label, "Sesi kapat", "Açılan ses sonraki videoda da açık kalmalı")
        attach(app, "2-video")

        // Videoda eylem düğmeleri ses katmanının üstünde kalır.
        visibleButton(app, "Favorilere ekle").tap()
        XCTAssertTrue(app.buttons["Favorilerden çıkar"].waitForExistence(timeout: 3))

        choose(app, "Favoriler")
        XCTAssertTrue(caption(app, "Örnek tebrik 2").waitForExistence(timeout: 5))
        visibleButton(app, "Favorilerden çıkar").tap()
        XCTAssertTrue(app.staticTexts["Henüz favori tebriğiniz yok."].waitForExistence(timeout: 3))
        attach(app, "3-bos-favori")

        app.buttons["Keşfet'e göz at"].tap()
        XCTAssertTrue(caption(app, "Örnek tebrik 1").waitForExistence(timeout: 5))
        for number in 2...22 {
            app.swipeUp(velocity: .fast)
            XCTAssertTrue(caption(app, "Örnek tebrik \(number)").waitForExistence(timeout: 5), "\(number). sayfa")
        }

        choose(app, "Kandil")
        XCTAssertTrue(caption(app, "Örnek tebrik 2").waitForExistence(timeout: 5))
    }

    @MainActor
    func testLowDataModeStillAutoplays() throws {
        let app = try launch(extra: ["-uiTestGreetingsLowData"])
        XCTAssertTrue(caption(app, "Örnek tebrik 1").waitForExistence(timeout: 10))
        app.swipeUp()
        XCTAssertTrue(app.buttons["greetings.sound"].waitForExistence(timeout: 5),
                      "Düşük Veri Modu'nda da video kendiliğinden oynamalı")
        XCTAssertFalse(app.buttons["greetings.play"].exists)
        attach(app, "5-dusuk-veri")
    }

    @MainActor
    func testHomeSuggestionOpensCategory() throws {
        // 11 Aralık 2026 cumadır.
        let app = try launch(
            extra: ["-uiTestNow", "2026-12-11T10:00:00+03:00"],
            flags: ["greetingSuggestions": true]
        )
        let category = app.buttons["greetings.category"]
        XCTAssertTrue(caption(app, "Örnek tebrik 1").waitForExistence(timeout: 10))
        choose(app, "Kandil")
        XCTAssertTrue(caption(app, "Örnek tebrik 2").waitForExistence(timeout: 5))

        app.tabBars.buttons["Vakitler"].tap()
        let suggestion = app.buttons["home.greetingSuggestion"]
        XCTAssertTrue(suggestion.waitForExistence(timeout: 5))
        for _ in 0..<4 where !suggestion.isHittable { app.swipeUp() }
        suggestion.tap()

        XCTAssertTrue(caption(app, "Örnek tebrik 1").waitForExistence(timeout: 5))
        XCTAssertEqual(category.value as? String, "Cuma")
    }

    @MainActor
    func testShareAndSave() throws {
        let app = try launch()
        XCTAssertTrue(caption(app, "Örnek tebrik 1").waitForExistence(timeout: 10))

        app.buttons["Fotoğraflara indir"].firstMatch.tap()
        // Onay kısa süre görünür: izin daha önce verildiyse uyarıyı beklemeden yakalanmalı.
        let saved = app.staticTexts["Fotoğraflara kaydedildi"]
        if !saved.waitForExistence(timeout: 2) {
            let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            let allow = springboard.buttons.matching(NSPredicate(format: "label IN %@", ["İzin Ver", "Allow", "Tamam", "OK"])).firstMatch
            if allow.waitForExistence(timeout: 5) { allow.tap() }
            XCTAssertTrue(saved.waitForExistence(timeout: 5))
        }

        app.buttons["Paylaş"].firstMatch.tap()
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 10))
        attach(app, "4-paylas")
    }

    /// Komşu sayfaların düğmeleri de ağaçtadır; ekranda olanı seçer.
    @MainActor
    private func visibleButton(_ app: XCUIApplication, _ label: String) -> XCUIElement {
        let matches = app.buttons.matching(NSPredicate(format: "label == %@", label))
        return matches.allElementsBoundByIndex.first(where: \.isHittable) ?? matches.firstMatch
    }

    @MainActor
    private func caption(_ app: XCUIApplication, _ alt: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'greetings.caption' AND label == %@", alt))
            .firstMatch
    }

    @MainActor
    private func choose(_ app: XCUIApplication, _ category: String) {
        app.buttons["greetings.category"].tap()
        let option = app.buttons[category].firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 3))
        option.tap()
    }

    @MainActor
    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func launch(extra: [String] = [], flags: [String: Bool] = [:]) throws -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        try app.useRemoteFixture(flags: ["greetings": true].merging(flags) { $1 })
        app.launchArguments = [
            "-uiTestReset", "-uiTestCity", "İstanbul", "-uiTestGreetingsFixture",
            "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR",
            // Önceki testin seçili sekmesi (SceneStorage) geri yüklenmesin.
            "-ApplePersistenceIgnoreState", "YES",
        ] + extra
        app.launch()
        let tab = app.tabBars.buttons["Keşfet"]
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()
        return app
    }
}
