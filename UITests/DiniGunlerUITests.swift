import XCTest

final class DiniGunlerUITests: XCTestCase {
    @MainActor
    func testDateRowOpensCalendar() throws {
        let app = try launch(now: "2026-12-10T10:00:00+03:00", enabled: true)
        openCalendar(app)

        XCTAssertTrue(app.navigationBars["Dini günler"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["religiousDays.todayHijri"].exists)
        XCTAssertTrue(app.staticTexts["Aralık 2026"].exists)
        XCTAssertTrue(app.staticTexts["Regaip Kandili"].exists)
    }

    @MainActor
    func testFlagOffHidesDateLink() throws {
        let app = try launch(now: "2026-12-10T10:00:00+03:00", enabled: false)
        let date = app.staticTexts["home.prayerDate"]
        XCTAssertTrue(date.waitForExistence(timeout: 10))
        XCTAssertEqual(date.label, "10 Aralık Perşembe")
        XCTAssertFalse(app.buttons["home.religiousDays"].exists)
    }

    @MainActor
    func testEmptyCalendarShowsMessage() throws {
        let app = try launch(now: "2035-12-10T10:00:00+03:00", enabled: true)
        openCalendar(app)

        let empty = app.staticTexts["religiousDays.empty"]
        XCTAssertTrue(empty.waitForExistence(timeout: 5))
        XCTAssertEqual(empty.label, "Yaklaşan dini gün bilgisi henüz yok.")
        XCTAssertFalse(app.staticTexts["religiousDays.todayHijri"].exists)
    }

    @MainActor
    func testGreetingLinkOpensItsCategory() throws {
        let app = try launch(now: "2026-12-10T10:00:00+03:00", enabled: true, greetings: true)
        openCalendar(app)
        let greeting = app.buttons["Tebrik gönder"]
        XCTAssertTrue(greeting.waitForExistence(timeout: 5))
        greeting.tap()

        let category = app.buttons["greetings.category"]
        XCTAssertTrue(category.waitForExistence(timeout: 5))
        XCTAssertEqual(category.value as? String, "Kandil")
    }

    @MainActor
    private func openCalendar(_ app: XCUIApplication) {
        let date = app.buttons["home.religiousDays"]
        XCTAssertTrue(date.waitForExistence(timeout: 10))
        for _ in 0..<3 where !date.isHittable { app.swipeUp() }
        date.tap()
    }

    @MainActor
    private func launch(now: String, enabled: Bool, greetings: Bool = false) throws -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        try app.useRemoteFixture(flags: ["religiousDays": enabled, "greetings": greetings])
        app.launchArguments = [
            "-uiTestReset", "-uiTestCity", "İstanbul", "-uiTestNow", now,
            "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-ApplePersistenceIgnoreState", "YES",
        ]
        if greetings { app.launchArguments.append("-uiTestGreetingsFixture") }
        app.launch()
        app.tabBars.buttons["Vakitler"].tap()
        return app
    }
}
