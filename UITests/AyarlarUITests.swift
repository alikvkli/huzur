import XCTest

final class AyarlarUITests: XCTestCase {
    @MainActor
    func testSelectingDarkAppearanceUpdatesPickerValue() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        try app.useRemoteFixture()
        defer { app.terminate() }
        app.launchArguments = [
            "-uiTestReset", "-uiTestCity", "İstanbul",
            "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR",
            "-ApplePersistenceIgnoreState", "YES",
        ]
        app.launch()

        let settings = app.tabBars.buttons["Ayarlar"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()

        let appearance = element("settings.appearance", in: app)
        XCTAssertTrue(appearance.waitForExistence(timeout: 10))
        XCTAssertTrue(appearance.label.contains("Sistem") || appearance.value as? String == "Sistem")
        appearance.tap()

        let darkOption = app.buttons["Koyu"]
        XCTAssertTrue(darkOption.waitForExistence(timeout: 5))
        darkOption.tap()

        let selected = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS %@ OR value == %@", "Koyu", "Koyu"),
            object: appearance
        )
        wait(for: [selected], timeout: 5)
    }

    @MainActor
    func testUsageStatisticsAndAboutScreens() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        try app.useRemoteFixture()
        defer { app.terminate() }
        app.launchArguments = [
            "-uiTestReset", "-uiTestCity", "İstanbul",
            "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR",
            "-ApplePersistenceIgnoreState", "YES",
        ]
        app.launch()

        let settings = app.tabBars.buttons["tab.settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()

        let statistics = element("settings.usageStatisticsRow", in: app)
        XCTAssertTrue(statistics.waitForExistence(timeout: 10))
        XCTAssertTrue(statistics.label.contains("Kapalı"), statistics.label)
        XCTAssertFalse(app.switches["Anonim kullanım istatistiği"].exists, "Anahtar ana listede kalmamalı")
        statistics.tap()

        let toggle = app.switches["Anonim kullanım istatistiği"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Uygulamanın kaç kez açıldığı"].exists)
        // Form satırının dokunma alanı anahtarı da kapsar. Anahtar sağ uçtadır.
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "1"), object: toggle)
        wait(for: [enabled], timeout: 5)

        app.navigationBars.buttons["Ayarlar"].tap()
        XCTAssertTrue(statistics.waitForExistence(timeout: 10))
        XCTAssertTrue(statistics.label.contains("Açık"), statistics.label)

        let about = element("settings.about", in: app)
        XCTAssertTrue(about.waitForExistence(timeout: 10))
        about.tap()

        XCTAssertTrue(app.navigationBars["Hakkında"].waitForExistence(timeout: 10))
        XCTAssertTrue(element("about.version", in: app).label.hasPrefix("Sürüm "))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Freesound")).firstMatch.exists)
        XCTAssertTrue(app.links["Gizlilik politikası"].exists)
        XCTAssertTrue(app.links["Destek"].exists)
    }

    @MainActor
    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }
}
