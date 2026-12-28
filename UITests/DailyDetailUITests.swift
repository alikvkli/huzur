import XCTest

/// Günün hadisinin açıklama ekranı (spec 023, GD-T33).
final class DailyDetailUITests: XCTestCase {
    @MainActor
    func testHadithOpensItsExplanationAndVerseWithoutDetailHasNoButton() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        let source: [String: Any] = ["source": "Test", "reviewed": true]
        let verse: [String: Any] = ["id": "a", "kind": "ayet", "text": "Kısa ayet", "reference": "İnşirâh 94:5"]
        let hadith: [String: Any] = [
            "id": "h", "kind": "hadis", "text": "Kısa hadis", "reference": "Buhârî, 5027",
            "detail": [
                "explanation": "Açıklama metni", "lessons": ["Birinci ders"], "credit": ["name": "HadeethEnc.com"],
            ] as [String: Any],
        ]
        try app.useRemoteFixture(replacing: [
            "content": ["items": [verse, hadith].map { $0.merging(source) { value, _ in value } }],
        ])
        app.launchArguments = [
            "-uiTestReset", "-uiTestCity", "İstanbul", "-uiTestNow", "2026-12-10T10:00:00+03:00",
            "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-ApplePersistenceIgnoreState", "YES",
        ]
        app.launch()
        app.tabBars.buttons["Vakitler"].tap()

        let button = app.buttons["daily.hadis.detail"]
        for _ in 0..<6 where !(button.exists && button.isHittable) { app.swipeUp() }
        XCTAssertTrue(button.exists)
        XCTAssertFalse(app.buttons["daily.ayet.detail"].exists)
        button.tap()

        XCTAssertTrue(app.staticTexts["Açıklama metni"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Birinci ders"].exists)
        XCTAssertEqual(app.staticTexts["daily.detail.credit"].label, "Kaynak: HadeethEnc.com")
    }
}
