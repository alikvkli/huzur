import XCTest

@MainActor
final class IbadetUITests: XCTestCase {
    /// AC-1, AC-2 ve sayaç girişi.
    func testDailyMarksUndoAndDhikrEntry() throws {
        let app = try launch("2027-01-15T14:00:00+03:00")
        defer { app.terminate() }
        openTab(app)

        // Öğle iki ekranda aynı kayıttır; Yatsı henüz işaretlenemez.
        let noon = app.buttons["worship.prayer.ogle"]
        XCTAssertEqual(noon.label, "Öğle, kılınmadı")
        XCTAssertFalse(app.buttons["worship.prayer.yatsi"].isEnabled)
        // Hızlı ikinci dokunuş yeni işareti silmez.
        noon.doubleTap()
        XCTAssertTrue(noon.wait(for: \.label, toEqual: "Öğle, kılındı", timeout: 5))
        // Büyük düğme aynı işareti geri alır ve koyar.
        app.buttons["worship.prayer.undo"].tap()
        XCTAssertTrue(noon.wait(for: \.label, toEqual: "Öğle, kılınmadı", timeout: 5))
        app.buttons["worship.prayer.perform"].doubleTap()
        XCTAssertTrue(noon.wait(for: \.label, toEqual: "Öğle, kılındı", timeout: 5))
        app.tabBars.buttons["Vakitler"].tap()
        let homeNoon = app.buttons["home.prayerRow.ogle.check"]
        XCTAssertTrue(homeNoon.waitForExistence(timeout: 5))
        XCTAssertEqual(homeNoon.label, "Öğle, kılındı")
        XCTAssertFalse(app.buttons["Oruç takibi"].exists)
        openTab(app)

        // Oruç ve Zikirmatik, namazın altında yan yanadır; eklenen borç dönünce kartta yazar.
        let fasting = app.buttons["worship.fasting"]
        XCTAssertGreaterThan(fasting.frame.minY, app.buttons["worship.prayer"].frame.minY)
        XCTAssertLessThan(fasting.frame.minY, app.buttons["worship.hatim"].frame.minY)
        XCTAssertEqual(fasting.frame.minY, app.buttons["worship.dhikr"].frame.minY, accuracy: 1)
        fasting.tap()
        XCTAssertTrue(app.buttons["fasting.enterDebt"].waitForExistence(timeout: 5))
        app.buttons["fasting.enterDebt"].tap()
        let field = app.textFields["fasting.debtField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText("18")
        app.buttons["Kaydet"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(fasting.waitForExistence(timeout: 5))
        XCTAssertEqual(fasting.value as? String, "18 gün kaza")

        // Zikirmatik kartı sayacı açar.
        let dhikr = app.buttons["worship.dhikr"]
        XCTAssertTrue(dhikr.isHittable)
        dhikr.tap()
        XCTAssertTrue(app.buttons["dhikr.count"].waitForExistence(timeout: 5))
    }

    /// Gece yarısından sonra dünün yatsısı işaretlenir; bugünün namazları henüz girmemiştir.
    func testAfterMidnightMarksYesterdaysIsha() throws {
        let app = try launch("2027-01-16T00:30:00+03:00")
        defer { app.terminate() }
        openTab(app)
        XCTAssertFalse(app.buttons["worship.prayer.sabah"].isEnabled)
        XCTAssertEqual(app.buttons["worship.prayer.yatsi"].label, "Yatsı, vakti girmedi")
        app.buttons["worship.prayer.perform"].tap()
        XCTAssertTrue(app.buttons["worship.prayer.undo"].waitForExistence(timeout: 5))
        app.buttons["worship.prayer.undo"].tap()
        XCTAssertTrue(app.buttons["worship.prayer.perform"].waitForExistence(timeout: 5))
    }

    /// AC-3, AC-4.
    func testRamadanDayQuestionAndMukabele() throws {
        let app = try launch("2027-02-19T14:00:00+03:00")
        defer { app.terminate() }
        openTab(app)
        XCTAssertFalse(app.buttons["fasting.today.fasted"].isEnabled)
        // Ramazan'da oruç sorusu namazın üstündedir.
        XCTAssertLessThan(app.buttons["worship.fasting"].frame.minY, app.buttons["worship.prayer"].frame.minY)
        app.buttons["fasting.today.missed"].tap()
        let alert = app.alerts["Kaza borcuna eklensin mi?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Borca ekle"].tap()
        XCTAssertTrue(app.staticTexts["Kaza borcuna eklendi"].waitForExistence(timeout: 5))

        app.buttons["worship.hatim.start"].tap()
        let option = app.buttons["hatim.option.ramadan"]
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.tap()
        app.buttons["hatim.confirm"].tap()
        let read = app.buttons["worship.hatim.read"]
        XCTAssertTrue(read.waitForExistence(timeout: 5))
        XCTAssertEqual(read.label, "12. cüzü okudum")
        read.tap()
        let undo = app.buttons["worship.hatim.undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["12. cüz okundu"].exists)
        undo.tap()
        XCTAssertTrue(read.waitForExistence(timeout: 5))
    }

    /// AC-6: widget bağlantısı kapalıyken ve açıkken sayacı açar; geri dönünce İbadet kökü görünür.
    func testDhikrLinkOpensCounter() throws {
        let app = try launch("2027-01-15T14:00:00+03:00")
        defer { app.terminate() }
        XCTAssertTrue(app.tabBars.buttons["Vakitler"].waitForExistence(timeout: 10))
        app.open(try XCTUnwrap(URL(string: "vakit://dhikr")))
        XCTAssertTrue(app.buttons["dhikr.count"].waitForExistence(timeout: 10))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["worship.prayer"].waitForExistence(timeout: 5))

        // Açık bir sayfa sayacın önünde kalmaz.
        app.buttons["worship.hatim.start"].tap()
        XCTAssertTrue(app.buttons["hatim.confirm"].waitForExistence(timeout: 5))
        app.open(try XCTUnwrap(URL(string: "vakit://dhikr")))
        XCTAssertTrue(app.buttons["dhikr.count"].wait(for: \.isHittable, toEqual: true, timeout: 10))
        XCTAssertFalse(app.buttons["hatim.confirm"].exists)

        app.tabBars.buttons["Vakitler"].tap()
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'İstanbul'")).firstMatch.tap()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 5))
        app.open(try XCTUnwrap(URL(string: "vakit://dhikr")))
        XCTAssertTrue(app.buttons["dhikr.count"].wait(for: \.isHittable, toEqual: true, timeout: 10))
    }

    /// Çift dokunuş oruç işaretini silmez; işaret alttaki eylemle kalkar.
    func testDoubleTapKeepsFastMark() throws {
        let app = try launch("2027-02-19T20:00:00+03:00")
        defer { app.terminate() }
        openTab(app)
        let fasted = app.buttons["fasting.today.fasted"]
        fasted.doubleTap()
        XCTAssertTrue(fasted.wait(for: \.isSelected, toEqual: true, timeout: 5))
        app.buttons["fasting.today.clear"].tap()
        XCTAssertTrue(fasted.wait(for: \.isSelected, toEqual: false, timeout: 5))
    }

    private func openTab(_ app: XCUIApplication) {
        let tab = app.tabBars.buttons["İbadet"]
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()
        XCTAssertTrue(app.buttons["worship.prayer"].waitForExistence(timeout: 5))
    }

    private func launch(_ now: String) throws -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        try app.useRemoteFixture()
        app.launchArguments = [
            "-uiTestReset", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR",
            "-uiTestCity", "İstanbul", "-uiTestNow", now, "-ApplePersistenceIgnoreState", "YES",
        ]
        app.launch()
        return app
    }
}
