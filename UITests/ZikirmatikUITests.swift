import XCTest

final class ZikirmatikUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch() throws {
        app = XCUIApplication()
        try app.useRemoteFixture()
        app.launchArguments = [
            "-uiTestReset", "-uiTestCity", "İstanbul",
            "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR",
        ]
        app.launch()
    }

    @MainActor
    func testOneHundredTapsSurviveRelaunch() throws {
        try launch()
        defer { app.terminate() }
        openCounter()
        addDhikr()
        let count = app.buttons["dhikr.count"]
        XCTAssertEqual(count.label, "Say")
        XCTAssertEqual(count.value as? String, "Sayım 0")

        for _ in 0..<10 {
            count.tap(withNumberOfTaps: 10, numberOfTouches: 1)
        }
        XCTAssertEqual(count.value as? String, "Sayım 100")

        app.terminate()
        app.launchArguments.removeAll { $0 == "-uiTestReset" }
        app.launch()
        openCounter()
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        XCTAssertEqual(count.value as? String, "Sayım 100")
    }

    @MainActor
    func testThirtyThirdTapCompletesFirstRound() throws {
        try launch()
        defer { app.terminate() }
        openCounter()
        addDhikr(target: "33")
        let count = app.buttons["dhikr.count"]
        XCTAssertEqual(count.value as? String, "Sayım 0, hedef 33, tamamlanan tur 0")

        for _ in 0..<3 {
            count.tap(withNumberOfTaps: 10, numberOfTouches: 1)
        }
        count.tap(withNumberOfTaps: 2, numberOfTouches: 1)
        XCTAssertEqual(count.value as? String, "Sayım 32, hedef 33, tamamlanan tur 0")

        count.tap()
        XCTAssertEqual(count.value as? String, "Sayım 0, hedef 33, tamamlanan tur 1")
    }

    @MainActor
    private func openCounter() {
        // `Tab` üzerindeki accessibilityIdentifier sekme çubuğu düğmesine her açılışta geçmiyor (#205).
        let entry = app.tabBars.buttons["Zikirmatik"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        entry.tap()
    }

    @MainActor
    private func addDhikr(target: String? = nil) {
        let list = app.buttons["Zikirlerim"]
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        list.tap()

        let rows = app.collectionViews.firstMatch
        XCTAssertTrue(rows.waitForExistence(timeout: 5))
        let add = rows.descendants(matching: .any)["dhikr.list.add"].firstMatch
        for _ in 0..<10 {
            if add.isHittable { break }
            rows.swipeUp()
        }
        XCTAssertTrue(add.isHittable, app.debugDescription)
        add.tap()

        let name = "QA \(UUID().uuidString.prefix(8))"
        let nameField = app.textFields["Zikir adı"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText(name)
        if let target {
            let targetField = app.textFields["Hedef (isteğe bağlı)"]
            targetField.tap()
            targetField.typeText(target)
        }
        app.buttons["Kaydet"].tap()

        XCTAssertTrue(rows.waitForExistence(timeout: 5))
        let row = rows.buttons[name]
        for _ in 0..<10 {
            if row.isHittable { break }
            rows.swipeUp()
        }
        XCTAssertTrue(row.isHittable, app.debugDescription)
        row.tap()
        XCTAssertTrue(app.buttons["dhikr.count"].waitForExistence(timeout: 5))
    }
}
