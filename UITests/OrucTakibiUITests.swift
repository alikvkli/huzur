import XCTest

final class OrucTakibiUITests: XCTestCase {
    @MainActor
    func testRamadanBeforeIftarMissedDebtAndPersistence() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        try app.useRemoteFixture()
        defer { app.terminate() }

        app.launchArguments = [
            "-uiTestReset", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR",
            "-uiTestCity", "İstanbul", "-uiTestNow", "2027-02-19T14:00:00+03:00",
            "-ApplePersistenceIgnoreState", "YES",
        ]
        app.launch()

        openFasting(in: app)

        let todayFasted = app.buttons["fasting.today.fasted"]
        let todayMissed = app.buttons["fasting.today.missed"]
        let remaining = app.staticTexts["fasting.remaining"]
        XCTAssertTrue(todayFasted.waitForExistence(timeout: 10))
        XCTAssertFalse(todayFasted.isEnabled)
        XCTAssertTrue(todayMissed.isEnabled)
        XCTAssertEqual(remaining.label, "0")
        XCTAssertTrue(app.buttons["fasting.day.11"].exists)

        // Tutmadım → Şimdi değil: borç 0 kalır, Borca ekle düğmesi çıkar.
        todayMissed.tap()
        let alert = app.alerts["Kaza borcuna eklensin mi?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Şimdi değil"].tap()
        XCTAssertTrue(todayMissed.isSelected)
        XCTAssertEqual(remaining.label, "0")

        // Borca ekle → kalan borç 1 olur.
        let addToDebt = app.buttons["fasting.addToDebt"]
        XCTAssertTrue(addToDebt.waitForExistence(timeout: 5))
        addToDebt.tap()
        XCTAssertTrue(remaining.wait(for: \.label, toEqual: "1", timeout: 5))

        // Seçili Tutmadım düğmesine yeniden dokununca işaret kalkar ve borç 0'a döner.
        todayMissed.tap()
        XCTAssertTrue(remaining.wait(for: \.label, toEqual: "0", timeout: 5))
        XCTAssertFalse(todayMissed.isSelected)

        // İşaretle ve uygulamayı sıfırlamadan yeniden aç: işaret korunmalı.
        todayMissed.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Borca ekle"].tap()
        XCTAssertTrue(remaining.wait(for: \.label, toEqual: "1", timeout: 5))
        XCTAssertTrue(todayMissed.isSelected)

        app.terminate()
        app.launchArguments.removeAll { $0 == "-uiTestReset" }
        app.launch()

        openFasting(in: app)
        XCTAssertTrue(todayMissed.waitForExistence(timeout: 10))
        XCTAssertTrue(todayMissed.isSelected)
        XCTAssertEqual(remaining.label, "1")
    }

    @MainActor
    func testRamadanAfterIftarAllowsFastedSelection() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        try app.useRemoteFixture()
        defer { app.terminate() }

        app.launchArguments = [
            "-uiTestReset", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR",
            "-uiTestCity", "İstanbul", "-uiTestNow", "2027-02-19T20:30:00+03:00",
            "-ApplePersistenceIgnoreState", "YES",
        ]
        app.launch()

        openFasting(in: app)

        let todayFasted = app.buttons["fasting.today.fasted"]
        XCTAssertTrue(todayFasted.waitForExistence(timeout: 10))
        XCTAssertTrue(todayFasted.isEnabled)
        todayFasted.tap()
        XCTAssertTrue(todayFasted.isSelected)
        app.buttons["fasting.today.clear"].tap()
        XCTAssertFalse(todayFasted.isSelected)

        // Geçmiş gün: seçim, borç sorusu ve satır etiketi.
        let day = app.buttons["fasting.day.11"]
        day.tap()
        let missedAction = app.buttons.matching(
            NSPredicate(format: "label == 'Tutmadım' AND identifier != 'fasting.today.missed'")
        ).firstMatch
        XCTAssertTrue(missedAction.waitForExistence(timeout: 5))
        missedAction.tap()
        let alert = app.alerts["Kaza borcuna eklensin mi?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Borca ekle"].tap()
        XCTAssertTrue(app.staticTexts["fasting.remaining"].wait(for: \.label, toEqual: "1", timeout: 5))
        XCTAssertTrue(day.label.contains("tutmadım, borca eklendi"))
    }

    @MainActor
    func testOutsideRamadanDebtPerformUndoAndIndependentToggles() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        try app.useRemoteFixture()
        defer { app.terminate() }

        app.launchArguments = [
            "-uiTestReset", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR",
            "-uiTestCity", "İstanbul", "-uiTestNow", "2026-12-26T14:00:00+03:00",
            "-ApplePersistenceIgnoreState", "YES",
        ]
        app.launch()

        openFasting(in: app)

        let remaining = app.staticTexts["fasting.remaining"]
        let performOne = app.buttons["fasting.performOne"]
        let edit = app.buttons["fasting.edit"]
        XCTAssertTrue(remaining.waitForExistence(timeout: 10))
        XCTAssertEqual(remaining.label, "0")
        XCTAssertFalse(performOne.exists)

        // Borç yokken ana düğme girişi açar; klavye hazır gelir, sınır dışı sayı kaydedilmez.
        app.buttons["fasting.enterDebt"].tap()
        let field = app.textFields["fasting.debtField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        field.typeText("12000")
        XCTAssertFalse(app.buttons["Kaydet"].isEnabled)
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) + "5")
        app.buttons["Kaydet"].tap()

        XCTAssertTrue(remaining.wait(for: \.label, toEqual: "5", timeout: 5))
        XCTAssertTrue(performOne.isEnabled)

        // Art arda iki dokunuş tek "Geri al" ile tamamen geri alınır.
        performOne.tap()
        XCTAssertTrue(remaining.wait(for: \.label, toEqual: "4", timeout: 5))
        performOne.tap()
        XCTAssertTrue(remaining.wait(for: \.label, toEqual: "3", timeout: 5))

        let undo = app.buttons["fasting.undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        undo.tap()
        XCTAssertTrue(remaining.wait(for: \.label, toEqual: "5", timeout: 5))
        XCTAssertTrue(app.staticTexts["Bu yıl 0 kaza orucu tuttunuz"].exists)
        XCTAssertTrue(edit.isHittable)

        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Namaz takibi kapatılınca oruç takibi satırı görünmeye devam eder.
        setSettingToggle(
            in: app,
            rowIdentifier: "settings.prayerTracking",
            switchTitle: "Namaz takibi",
            expectedValue: "0"
        )
        let fastingRow = app.buttons["home.fasting"]
        if !fastingRow.waitForExistence(timeout: 2) || !fastingRow.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(fastingRow.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Namaz takibi"].exists)

        // Oruç takibi kapatılınca satır kaybolur.
        setSettingToggle(
            in: app,
            rowIdentifier: "settings.fasting",
            switchTitle: "Oruç takibi",
            expectedValue: "0"
        )
        XCTAssertTrue(fastingRow.waitForNonExistence(timeout: 5))
    }

    @MainActor
    private func openFasting(in app: XCUIApplication) {
        let link = app.buttons["home.fasting"]
        for _ in 0..<3 where !link.exists || !link.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(link.waitForExistence(timeout: 10))
        link.tap()
    }

    @MainActor
    private func setSettingToggle(
        in app: XCUIApplication,
        rowIdentifier: String,
        switchTitle: String,
        expectedValue: String
    ) {
        let settings = app.tabBars.buttons["Ayarlar"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()

        let row = app.descendants(matching: .any).matching(identifier: rowIdentifier).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()

        let toggle = app.switches[switchTitle]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        toggle.switches.firstMatch.tap()
        let changed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == %@", expectedValue),
            object: toggle
        )
        wait(for: [changed], timeout: 5)

        app.navigationBars.buttons["Ayarlar"].tap()
        app.tabBars.buttons["Vakitler"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["home.prayerRow.ogle"].waitForExistence(timeout: 10))
    }
}
