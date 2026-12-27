import XCTest

@MainActor
final class HatimUITests: XCTestCase {
    private func launch(_ day: String) throws -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        try app.useRemoteFixture()
        app.launchArguments = [
            "-uiTestReset", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR",
            "-uiTestCity", "İstanbul", "-uiTestNow", "\(day)T14:00:00+03:00",
            "-ApplePersistenceIgnoreState", "YES",
        ]
        app.launch()
        return app
    }

    private func openHatim(_ app: XCUIApplication) {
        let link = app.buttons["home.hatim"]
        for _ in 0..<3 where !link.exists || !link.isHittable { app.swipeUp() }
        XCTAssertTrue(link.waitForExistence(timeout: 10))
        link.tap()
    }

    private func tap(_ id: String, in app: XCUIApplication) {
        let button = app.buttons["hatim." + id]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        if !button.isHittable { app.swipeUp() }
        button.tap()
    }

    func testProgressPersistenceBulkUndoAndHistory() throws {
        let app = try launch("2027-01-08")
        defer { app.terminate() }
        openHatim(app)
        tap("start", in: app)
        tap("confirm", in: app)
        tap("primary", in: app)
        let count = app.staticTexts["hatim.count"]
        XCTAssertEqual(count.label, "1 / 30")
        app.terminate()
        app.launchArguments.removeAll { $0 == "-uiTestReset" }
        app.launch()
        openHatim(app)
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        XCTAssertEqual(count.label, "1 / 30")
        tap("bulk", in: app)
        tap("juz.7", in: app)
        XCTAssertEqual(count.label, "7 / 30")
        tap("undo", in: app)
        XCTAssertEqual(count.label, "1 / 30")
        tap("bulk", in: app)
        tap("juz.30", in: app)
        XCTAssertEqual(count.label, "30 / 30")
        app.swipeDown()
        tap("primary", in: app)
        // Yanlış bitirme geri alınabilir.
        tap("undoFinish", in: app)
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        XCTAssertEqual(count.label, "30 / 30")
        tap("primary", in: app)
        tap("history", in: app)
        XCTAssertTrue(app.staticTexts["Kişisel hatim"].waitForExistence(timeout: 5))
    }

    func testRamadanWindowAndToday() throws {
        for day in ["2027-01-08", "2027-01-09", "2027-02-19"] {
            let app = try launch(day)
            defer { app.terminate() }
            openHatim(app)
            if day == "2027-01-08" {
                // Kişisel hatim sürerken mukabele henüz başlatılamıyorsa çıkmaz sayfa açılmaz.
                tap("start", in: app)
                XCTAssertFalse(app.buttons["hatim.option.ramadan"].isEnabled)
                tap("confirm", in: app)
                XCTAssertTrue(app.staticTexts["hatim.count"].waitForExistence(timeout: 5))
                XCTAssertFalse(app.buttons["hatim.start"].exists)
                continue
            }
            tap("start", in: app)
            let option = app.buttons["hatim.option.ramadan"]
            XCTAssertTrue(option.waitForExistence(timeout: 5))
            XCTAssertEqual(option.isEnabled, day != "2027-01-08")
            if option.isEnabled {
                option.tap()
                tap("confirm", in: app)
                if day == "2027-02-19" {
                    let primary = app.buttons["hatim.primary"]
                    XCTAssertTrue(primary.waitForExistence(timeout: 5))
                    XCTAssertEqual(primary.label, "12. cüzü okudum")
                    XCTAssertEqual(app.staticTexts["hatim.count"].label, "0 / 30")
                    // Hızlı ikinci dokunuş ızgaradaki bir cüze düşmemeli.
                    primary.doubleTap()
                    XCTAssertTrue(app.staticTexts["12. cüz okundu"].waitForExistence(timeout: 5))
                    XCTAssertFalse(primary.exists)
                    XCTAssertEqual(app.staticTexts["hatim.count"].label, "1 / 30")
                    tap("start", in: app)
                    tap("confirm", in: app)
                    app.swipeDown()
                    XCTAssertEqual(app.staticTexts["hatim.count"].label, "0 / 30")
                    XCTAssertFalse(app.buttons["hatim.start"].exists)
                    tap("ramadan", in: app)
                    XCTAssertEqual(app.staticTexts["hatim.count"].label, "1 / 30")
                } else {
                    XCTAssertTrue(app.staticTexts["hatim.count"].waitForExistence(timeout: 5))
                    XCTAssertFalse(app.buttons["hatim.primary"].exists)
                }
            }
        }
    }

    /// Biri bitince ekran öteki hatme geçer; ikinci dokunuş ona yazılmaz ve bitirme geri alınabilir.
    func testFinishingOneOfTwoLeavesTheOtherUntouched() throws {
        let app = try launch("2027-02-19")
        defer { app.terminate() }
        openHatim(app)
        tap("start", in: app)
        let option = app.buttons["hatim.option.ramadan"]
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.tap()
        tap("confirm", in: app)
        tap("start", in: app)
        tap("confirm", in: app)
        tap("bulk", in: app)
        tap("juz.30", in: app)
        let count = app.staticTexts["hatim.count"]
        XCTAssertEqual(count.label, "30 / 30")
        app.swipeDown()
        app.buttons["hatim.primary"].doubleTap()
        let undo = app.buttons["hatim.undoFinish"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["hatim.primary"].label, "12. cüzü okudum")
        XCTAssertEqual(count.label, "0 / 30")
        undo.tap()
        XCTAssertTrue(app.buttons["hatim.personal"].waitForExistence(timeout: 5))
        XCTAssertEqual(count.label, "30 / 30")
    }

    func testSettingsToggle() throws {
        let app = try launch("2027-01-09")
        defer { app.terminate() }
        for enabled in [false, true] {
            app.tabBars.buttons["Ayarlar"].tap()
            let row = app.descendants(matching: .any).matching(identifier: "settings.hatim").firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 5))
            row.tap()
            let toggle = app.switches["Hatim takibi"]
            XCTAssertTrue(toggle.waitForExistence(timeout: 5))
            toggle.switches.firstMatch.tap()
            let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", enabled ? "1" : "0"), object: toggle)
            wait(for: [changed], timeout: 5)
            app.navigationBars.buttons["Ayarlar"].tap()
            app.tabBars.buttons["Vakitler"].tap()
            if enabled {
                openHatim(app)
            } else {
                app.swipeUp()
                XCTAssertFalse(app.buttons["home.hatim"].exists)
            }
        }
    }
}
