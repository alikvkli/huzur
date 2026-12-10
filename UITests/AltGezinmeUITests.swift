import XCTest

final class AltGezinmeUITests: XCTestCase {
    @MainActor
    func testEnabledGreetingsOpensItsTab() throws {
        let app = try launch(flags: ["greetings": true])
        let tabs = app.tabBars.firstMatch
        let times = tabs.buttons["Vakitler"]
        let greetings = tabs.buttons["Tebrikler"]
        XCTAssertTrue(times.waitForExistence(timeout: 10))
        XCTAssertTrue(times.isSelected)
        XCTAssertTrue(tabs.buttons["Zikirmatik"].exists)

        greetings.tap()

        XCTAssertTrue(app.buttons["greetings.category"].waitForExistence(timeout: 5))
        XCTAssertTrue(greetings.isSelected)

        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(greetings.waitForExistence(timeout: 5))
        XCTAssertTrue(greetings.isSelected)
    }

    @MainActor
    func testTabBarIsHiddenWhenOnlyTimesIsAvailable() throws {
        let app = try launch(flags: ["dhikr": false])
        XCTAssertTrue(app.buttons["home.settings"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
    }

    @MainActor
    private func launch(flags: [String: Bool]) throws -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        try app.useRemoteFixture(flags: flags)
        app.launchArguments = [
            "-uiTestReset", "-uiTestCity", "İstanbul",
            "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR",
            // Önceki testin seçili sekmesi (SceneStorage) geri yüklenmesin.
            "-ApplePersistenceIgnoreState", "YES",
        ]
        app.launch()
        return app
    }
}
