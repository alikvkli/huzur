import XCTest

final class AltGezinmeUITests: XCTestCase {
    @MainActor
    func testEnabledGreetingsOpensItsTab() throws {
        let app = try launch(flags: ["greetings": true, "dhikr": true])
        let tabs = app.tabBars.firstMatch
        let times = tabs.buttons["Vakitler"]
        let greetings = tabs.buttons["Keşfet"]
        XCTAssertTrue(times.waitForExistence(timeout: 10))
        XCTAssertTrue(times.isSelected)
        XCTAssertTrue(tabs.buttons["İbadet"].exists)
        XCTAssertFalse(tabs.buttons["Zikirmatik"].exists)
        XCTAssertTrue(tabs.buttons["Ayarlar"].waitForExistence(timeout: 5), tabs.debugDescription)

        greetings.tap()

        XCTAssertTrue(app.buttons["greetings.category"].waitForExistence(timeout: 5))
        XCTAssertTrue(greetings.isSelected)

        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(greetings.waitForExistence(timeout: 5))
        XCTAssertTrue(greetings.isSelected)
    }

    @MainActor
    func testSettingsIsAlwaysAvailableAsATab() throws {
        let app = try launch(flags: ["greetings": false, "dhikr": false, "tracking": false])
        let tabs = app.tabBars.firstMatch
        let times = tabs.buttons["Vakitler"]
        let settings = tabs.buttons["Ayarlar"]
        XCTAssertTrue(times.waitForExistence(timeout: 10))
        XCTAssertEqual(tabs.buttons.count, 2)
        XCTAssertFalse(app.buttons["home.settings"].exists)
        settings.tap()

        XCTAssertTrue(app.navigationBars["Ayarlar"].waitForExistence(timeout: 5))
        XCTAssertTrue(settings.isSelected)
        XCTAssertFalse(app.navigationBars.buttons["Tamam"].exists)

        times.tap()
        XCTAssertTrue(times.isSelected)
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
