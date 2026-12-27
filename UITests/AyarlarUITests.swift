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

    /// Kayıt testte çalışmadığı için form açılmaz; kısa mesaj ve Destek seçeneği görünür (spec 018, FR-008).
    @MainActor
    func testFeedbackRowExplainsWhenUnavailable() throws {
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
        XCTAssertTrue(settings.waitForExistence(timeout: 20))
        settings.tap()

        let row = app.buttons["settings_feedback"]
        for _ in 0..<5 where !(row.exists && row.isHittable) { app.swipeUp() }
        XCTAssertTrue(row.isHittable)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.lifetime = .keepAlways
        add(shot)
        row.tap()

        let alert = app.alerts["Geri bildirim şu an açılamıyor"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        XCTAssertTrue(alert.buttons["Destek"].exists)
        alert.buttons["Tamam"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testSessionReplayCanBeTurnedOff() throws {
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

        let row = element("settings.usageStatisticsRow", in: app)
        if !row.waitForExistence(timeout: 2) || !row.isHittable { app.swipeUp() }
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertTrue(row.label.contains("Açık"), row.label)
        row.tap()

        let toggle = app.switches["settings.sessionReplay"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertTrue(element("settings.sessionReplay.privacy", in: app).exists)
        toggle.switches.firstMatch.tap()
        let disabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "0"), object: toggle)
        wait(for: [disabled], timeout: 5)

        app.navigationBars.buttons["Ayarlar"].tap()
        let updated = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == YES AND label CONTAINS %@", "Kısmen açık"),
            object: row
        )
        wait(for: [updated], timeout: 5)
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

        let settings = app.tabBars.buttons["Ayarlar"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()

        let statistics = element("settings.usageStatisticsRow", in: app)
        XCTAssertTrue(statistics.waitForExistence(timeout: 10))
        XCTAssertTrue(statistics.label.contains("Açık"), statistics.label)
        let toggle = app.switches["settings.usageStatistics"]
        XCTAssertFalse(toggle.exists, "Anahtar ana listede kalmamalı")
        statistics.tap()

        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.value as? String, "1")
        let privacyNote = app.staticTexts[
            "Hangi özelliklerin kullanıldığını anlamamıza yardım eder; konumunuz, şehriniz ya da sizi tanıtan hiçbir bilgi gönderilmez."
        ]
        XCTAssertTrue(privacyNote.waitForExistence(timeout: 5))
        // Form'da dış `Switch` tüm satırdır; iç `Switch` asıl denetimdir.
        toggle.switches.firstMatch.tap()
        let disabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "0"), object: toggle)
        wait(for: [disabled], timeout: 5)

        app.navigationBars.buttons["Ayarlar"].tap()
        let rowUpdated = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == YES AND label CONTAINS %@", "Kapalı"),
            object: statistics
        )
        wait(for: [rowUpdated], timeout: 10)

        let about = element("settings.about", in: app)
        // Liste tembel çizilir; satır ekranın altında kalabilir.
        if !about.waitForExistence(timeout: 2) || !about.isHittable { app.swipeUp() }
        XCTAssertTrue(about.waitForExistence(timeout: 10))
        about.tap()

        XCTAssertTrue(app.navigationBars["Hakkında"].waitForExistence(timeout: 10))
        let version = element("about.version", in: app)
        XCTAssertTrue(version.waitForExistence(timeout: 5))
        XCTAssertTrue(version.label.hasPrefix("Sürüm "))
        let attribution = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Freesound")).firstMatch
        XCTAssertTrue(attribution.waitForExistence(timeout: 5))
        XCTAssertTrue(app.links["Gizlilik politikası"].exists)
        XCTAssertTrue(app.links["Destek"].exists)
    }

    @MainActor
    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }
}
