import XCTest

/// Hatim grubu akışları; sunucu `HatimGroupFixture` ile bellekte taklit edilir (spec 022).
@MainActor
final class HatimGrubuUITests: XCTestCase {
    private func launch(_ extra: [String] = []) throws -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        try app.useRemoteFixture(flags: ["hatimGroups": true])
        app.launchArguments = [
            "-uiTestReset", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR",
            "-uiTestCity", "İstanbul", "-uiTestNow", "2027-01-08T14:00:00+03:00",
            "-ApplePersistenceIgnoreState", "YES",
        ] + extra
        app.launch()
        let tab = app.tabBars.buttons["İbadet"]
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()
        return app
    }

    private func tap(_ id: String, in app: XCUIApplication) {
        let button = app.buttons[id].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), id)
        for _ in 0..<4 where !button.isHittable { app.swipeUp() }
        button.tap()
    }

    private func openGroup(_ app: XCUIApplication) {
        tap("worship.group.Aile hatmi", in: app)
        XCTAssertTrue(app.buttons["hatimGroup.info"].waitForExistence(timeout: 5))
    }

    private func type(_ text: String, into id: String, in app: XCUIApplication) {
        let field = app.descendants(matching: .any)[id].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), id)
        field.tap()
        field.typeText(text)
    }

    func testCreateExplainsSharingThenChoosesJuz() throws {
        let app = try launch()
        tap("worship.groups.add", in: app)
        app.buttons["Grup kur"].tap()
        type("Aile hatmi\n", into: "hatimGroup.name", in: app)
        let create = app.buttons["hatimGroup.create"]
        XCTAssertFalse(create.isEnabled)
        // "Sonraki" ad alanına geçer ve onu klavyenin üstüne getirir.
        let nickname = app.textFields["hatimGroup.nickname"]
        XCTAssertTrue(nickname.wait(for: \.isHittable, toEqual: true, timeout: 5))
        nickname.typeText("Ayşe\n")
        XCTAssertTrue(app.staticTexts["hatimGroup.consent"].isHittable)
        XCTAssertTrue(create.isEnabled)
        create.tap()
        XCTAssertTrue(app.staticTexts["Grubunuz hazır"].waitForExistence(timeout: 5))
        tap("hatimGroup.chooseJuz", in: app)

        tap("hatimGroup.choose", in: app)
        tap("hatimGroup.free.7", in: app)
        tap("hatimGroup.free.8", in: app)
        XCTAssertEqual(app.buttons["hatimGroup.take"].label, "2 cüzü al")
        tap("hatimGroup.take", in: app)
        XCTAssertTrue(app.staticTexts["7. cüz"].waitForExistence(timeout: 5))
        tap("hatimGroup.read", in: app)
        XCTAssertTrue(app.staticTexts["8. cüz"].waitForExistence(timeout: 5))
        tap("hatimGroup.undo", in: app)
        XCTAssertTrue(app.staticTexts["7. cüz"].waitForExistence(timeout: 5))
    }

    func testJoinWithCodeRejectsWrongCodeAndTakenName() throws {
        let app = try launch()
        tap("worship.groups.add", in: app)
        app.buttons["Kodla katıl"].tap()
        type("ABCD2345", into: "hatimGroup.codeField", in: app)
        tap("hatimGroup.codeNext", in: app)
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
        app.alerts.buttons["Tamam"].tap()
        let field = app.textFields["hatimGroup.codeField"]
        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 9) + "ekf7-k2m9")
        tap("hatimGroup.codeNext", in: app)
        XCTAssertTrue(app.staticTexts["Bir hatme davetlisiniz"].waitForExistence(timeout: 5))
        type("ayşe\n", into: "hatimGroup.nickname", in: app)
        XCTAssertTrue(app.staticTexts["hatimGroup.consent"].isHittable)
        tap("hatimGroup.join", in: app)
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
        app.alerts.buttons["Tamam"].tap()
        type(" T\n", into: "hatimGroup.nickname", in: app)
        tap("hatimGroup.join", in: app)
        XCTAssertTrue(app.staticTexts["Cüzünüzü seçin"].waitForExistence(timeout: 5))
    }

    func testFounderGivesReleasesAndRemoves() throws {
        let app = try launch(["-uiTestHatimGroup", "founder"])
        openGroup(app)
        tap("hatimGroup.choose", in: app)
        tap("hatimGroup.free.26", in: app)
        tap("hatimGroup.pick", in: app)
        tap("hatimGroup.pick.Ömer", in: app)
        XCTAssertTrue(app.staticTexts["26. cüz Ömer için ayrıldı"].waitForExistence(timeout: 5))
        tap("hatimGroup.member.Mehmet", in: app)
        tap("hatimGroup.release.6", in: app)
        XCTAssertTrue(app.staticTexts["6. cüz boşa çıktı"].waitForExistence(timeout: 5))
        tap("hatimGroup.undo", in: app)
        tap("hatimGroup.member.Ömer", in: app)
        tap("hatimGroup.remove", in: app)
        app.buttons["Çıkar"].firstMatch.tap()
        XCTAssertTrue(app.buttons["hatimGroup.member.Ömer"].waitForNonExistence(timeout: 5))
    }

    func testMemberCannotManageAndLeaves() throws {
        let app = try launch(["-uiTestHatimGroup", "member"])
        openGroup(app)
        XCTAssertFalse(app.buttons["hatimGroup.free.27"].exists, "Boş cüzler ana ekranda durmamalı")
        tap("hatimGroup.choose", in: app)
        tap("hatimGroup.free.27", in: app)
        XCTAssertTrue(app.buttons["hatimGroup.take"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["hatimGroup.pick"].exists)
        app.buttons["Vazgeç"].tap()
        tap("hatimGroup.info", in: app)
        XCTAssertFalse(app.buttons["Kodu yenile"].exists)
        tap("hatimGroup.exit", in: app)
        app.alerts.buttons["Ayrıl"].tap()
        XCTAssertTrue(app.buttons["worship.groups.add"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["worship.group.Aile hatmi"].exists)
        XCTAssertFalse(app.alerts.firstMatch.exists)
        // Son gruptan ayrılmak rızayı geri alır; açıklama yeniden görünür.
        tap("worship.groups.add", in: app)
        app.buttons["Grup kur"].tap()
        XCTAssertTrue(app.staticTexts["hatimGroup.consent"].waitForExistence(timeout: 5))
    }

    func testOfflineKeepsReadingAndBlocksTaking() throws {
        let app = try launch(["-uiTestHatimGroup", "founder", "-uiTestHatimGroupOffline"])
        openGroup(app)
        tap("hatimGroup.read", in: app)
        XCTAssertTrue(app.staticTexts["1 işaret bağlantı gelince gönderilecek."].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["hatimGroup.choose"].isEnabled)
    }

    func testNewRoundAfterCompletion() throws {
        let app = try launch(["-uiTestHatimGroup", "complete"])
        openGroup(app)
        XCTAssertTrue(app.staticTexts["Hatim tamamlandı"].waitForExistence(timeout: 5))
        tap("hatimGroup.newRound", in: app)
        tap("hatimGroup.startRound", in: app)
        XCTAssertTrue(app.staticTexts["Cüzünüzü seçin"].waitForExistence(timeout: 5))
    }

    func testInviteLinkClosesOpenSheetAndShowsJoin() throws {
        let app = try launch()
        tap("worship.groups.add", in: app)
        app.buttons["Grup kur"].tap()
        XCTAssertTrue(app.buttons["hatimGroup.create"].waitForExistence(timeout: 5))
        // Evrensel bağlantı imzalı derleme ister; `system.open` uygulamayı yeniden başlatmadan aynı yolu açar.
        XCUIDevice.shared.system.open(try XCTUnwrap(URL(string: "vakit://hatim/#EKF7K2M9")))
        let confirm = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Aç"]
        if confirm.waitForExistence(timeout: 2) { confirm.tap() }
        XCTAssertTrue(app.staticTexts["Bir hatme davetlisiniz"].waitForExistence(timeout: 10))
    }

    func testFlagOffHidesGroups() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        try app.useRemoteFixture(flags: ["hatimGroups": false])
        app.launchArguments = ["-uiTestReset", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR", "-uiTestCity", "İstanbul",
                               "-ApplePersistenceIgnoreState", "YES", "-uiTestHatimGroup", "founder"]
        app.launch()
        let tab = app.tabBars.buttons["İbadet"]
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()
        XCTAssertTrue(app.buttons["worship.hatim"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["worship.groups.add"].exists)
    }
}
