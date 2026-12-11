import XCTest

final class NamazTakibiUITests: XCTestCase {
    @MainActor
    func testTrackingVisibilityPersistenceAndPrayerTimeGate() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        try app.useRemoteFixture()
        defer { app.terminate() }

        // İstanbul: Öğle vakti geçmiş, Yatsı vakti henüz girmemiş.
        app.launchArguments = [
            "-uiTestReset", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR",
            "-uiTestCity", "İstanbul", "-uiTestNow", "2027-01-15T14:00:00+03:00",
        ]
        app.launch()

        let noonRow = app.descendants(matching: .any)["home.prayerRow.ogle"]
        let noon = app.buttons["home.prayerRow.ogle.check"]
        let night = app.buttons["home.prayerRow.yatsi.check"]
        XCTAssertTrue(noonRow.waitForExistence(timeout: 10))
        XCTAssertFalse(noon.exists)
        XCTAssertFalse(night.exists)

        toggleTracking(in: app, from: "0", to: "1")
        XCTAssertTrue(noon.waitForExistence(timeout: 10))
        XCTAssertTrue(noon.isEnabled)
        XCTAssertEqual(noon.label, "Öğle, kılınmadı")
        noon.tap()
        XCTAssertTrue(noon.wait(for: \.label, toEqual: "Öğle, kılındı", timeout: 5))

        XCTAssertTrue(night.waitForExistence(timeout: 5))
        XCTAssertFalse(night.isEnabled)
        XCTAssertEqual(night.label, "Yatsı, kılınmadı")

        toggleTracking(in: app, from: "1", to: "0")
        XCTAssertTrue(noon.waitForNonExistence(timeout: 10))
        XCTAssertFalse(night.exists)

        toggleTracking(in: app, from: "0", to: "1")
        XCTAssertTrue(noon.waitForExistence(timeout: 10))
        XCTAssertEqual(noon.label, "Öğle, kılındı")
    }

    @MainActor
    private func toggleTracking(in app: XCUIApplication, from currentValue: String, to newValue: String) {
        let settings = app.tabBars.buttons["Ayarlar"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()

        let tracking = app.descendants(matching: .any).matching(identifier: "settings.prayerTracking").firstMatch
        XCTAssertTrue(tracking.waitForExistence(timeout: 10))
        tracking.tap()

        let toggle = app.switches["Namaz takibi"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.value as? String, currentValue)
        // Form'da dış `Switch` tüm satırdır ve satır ortasına dokunmak anahtarı çevirmez;
        // iç `Switch` asıl denetimdir.
        toggle.switches.firstMatch.tap()
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", newValue), object: toggle)
        wait(for: [changed], timeout: 5)

        app.navigationBars.buttons["Ayarlar"].tap()
        app.tabBars.buttons["Vakitler"].tap()
        let noonRow = app.descendants(matching: .any)["home.prayerRow.ogle"]
        XCTAssertTrue(noonRow.waitForExistence(timeout: 10))
    }
}
