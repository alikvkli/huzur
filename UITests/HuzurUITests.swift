import XCTest

/// Onboarding → ana ekran ve Ayarlar → yeniden planlama akışlarının UI testleri (#25).
final class HuzurUITests: XCTestCase {
    private var app: XCUIApplication!

    private static let prayerKeys = ["imsak", "gunes", "ogle", "ikindi", "aksam", "yatsi"]

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        // Her test temiz bir durumla başlar (yalnızca Debug derlemesinde etkin).
        app.launchArguments += ["-uiTestReset", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
    }

    override func tearDownWithError() throws {
        app?.terminate()
        app = nil
    }

    // MARK: - (a) Onboarding

    func testOnboardingWithCityListShowsNextPrayerAndSixPrayerTimes() throws {
        // Ankara'da öğle vakti geçmiş, ikindi vakti henüz girmemiş.
        app.launchArguments += ["-uiTestNow", "2027-01-15T14:00:00+03:00"]
        app.launch()
        completeOnboarding(city: "Ankara")

        let nextPrayer = app.descendants(matching: .any)["home.nextPrayer"]
        XCTAssertTrue(nextPrayer.waitForExistence(timeout: 5), "Sıradaki vakit görünmüyor")
        XCTAssertTrue(nextPrayer.isHittable, "Sıradaki vakit ekranda görünmüyor")
        XCTAssertTrue(
            nextPrayer.label.range(
                of: #"^Sıradaki vakit İkindi, saat \d{2}:\d{2},"#,
                options: .regularExpression
            ) != nil,
            "Sıradaki vakit ikindi ve saati görünmeli: \(nextPrayer.label)"
        )

        for key in Self.prayerKeys {
            let row = app.descendants(matching: .any)["home.prayerRow.\(key)"]
            XCTAssertTrue(row.waitForExistence(timeout: 5), "Ana ekranda \(key) vakti görünmüyor")
        }
        XCTAssertTrue(app.buttons["Şehir: Ankara"].exists, "Ana ekranda seçilen şehir görünmüyor")
    }

    // MARK: - (b) Ayarlar → yeniden planlama

    func testSettingsChangeTriggersReschedule() throws {
        app.launch()
        completeOnboarding(city: "Ankara")

        let imsakRow = app.descendants(matching: .any)["home.prayerRow.imsak"]
        XCTAssertTrue(imsakRow.waitForExistence(timeout: 10))
        let imsakBefore = imsakRow.label

        let baseline = waitForIdleRescheduleCount(greaterThan: 0)

        // Kontrol: değişiklik yapmadan Ayarlar'ı açıp kapatmak yeniden planlama tetiklemez.
        openSettings()
        dismissSettings()
        XCTAssertTrue(imsakRow.waitForExistence(timeout: 10))
        XCTAssertEqual(
            waitForIdleRescheduleCount(greaterThan: 0),
            baseline,
            "Değişiklik olmadan yeniden planlama yapıldı"
        )

        // Hesaplama yöntemini değiştir.
        openSettings()
        let methodRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Vakit hesaplama")).firstMatch
        XCTAssertTrue(methodRow.waitForExistence(timeout: 10))
        methodRow.tap()

        let isna = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "ISNA")).firstMatch
        XCTAssertTrue(isna.waitForExistence(timeout: 10))
        isna.tap()
        wait(
            for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "isSelected == true"), object: isna)],
            timeout: 5
        )

        app.navigationBars.buttons.element(boundBy: 0).tap() // Ayarlar köküne dön
        let updatedMethodRow = app.buttons.matching(
            NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "Vakit hesaplama", "ISNA")
        ).firstMatch
        XCTAssertTrue(updatedMethodRow.waitForExistence(timeout: 10), "Ayarlar özeti ISNA olarak güncellenmedi")
        dismissSettings()

        // Yeniden planlama gözlemlenir: sayaç artar ve ana ekrandaki imsak vakti yeni yönteme göre değişir.
        XCTAssertTrue(imsakRow.waitForExistence(timeout: 10))
        waitForIdleRescheduleCount(greaterThan: baseline)

        let changed = NSPredicate(format: "label != %@", imsakBefore)
        wait(for: [XCTNSPredicateExpectation(predicate: changed, object: imsakRow)], timeout: 10)
    }

    // MARK: - Helpers

    private func completeOnboarding(city: String) {
        let pickFromList = app.buttons["Şehri listeden seç"]
        XCTAssertTrue(pickFromList.waitForExistence(timeout: 15), "Onboarding şehir adımı açılmadı")
        pickFromList.tap()

        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10), "Şehir seçicide arama alanı yok")
        search.tap()
        search.typeText(city)

        let cityRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "\(city),")).firstMatch
        XCTAssertTrue(cityRow.waitForExistence(timeout: 10), "\(city) listede bulunamadı")
        cityRow.tap()

        let next = app.buttons["Devam et"]
        XCTAssertTrue(next.waitForExistence(timeout: 10), "Şehir seçildikten sonra 'Devam et' çıkmadı")
        next.tap()

        // Bildirim adımı: sistem izin uyarısı çıkmasın diye "Şimdi değil" yolu kullanılır.
        // Simülatörde izin önceden verilmiş/reddedilmişse adımda yalnızca "Başla" bulunur.
        let finishButton = app.buttons.matching(
            NSPredicate(format: "label == %@ OR label == %@", "Şimdi değil", "Başla")
        ).firstMatch
        XCTAssertTrue(finishButton.waitForExistence(timeout: 10), "Onboarding bildirim adımı açılmadı")
        finishButton.tap()

        XCTAssertTrue(
            app.buttons["Ayarlar"].waitForExistence(timeout: 10),
            "Onboarding tamamlandıktan sonra ana ekran açılmadı"
        )
    }

    private func openSettings() {
        let settings = app.buttons["Ayarlar"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(app.buttons["Tamam"].waitForExistence(timeout: 10), "Ayarlar açılmadı")
    }

    private func dismissSettings() {
        let done = app.buttons["Tamam"]
        XCTAssertTrue(done.waitForExistence(timeout: 10))
        done.tap()
        let dismissed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: done
        )
        wait(for: [dismissed], timeout: 10)
    }

    private var rescheduleProbe: XCUIElement {
        app.otherElements["uitest.rescheduleProbe"]
    }

    private struct ProbeState: Equatable {
        let rescheduleCount: Int
        let plannedCount: Int
        let isIdle: Bool

        init?(rawValue: String) {
            let parts = rawValue.split(separator: "|")
            guard parts.count >= 2,
                  let count = Int(parts[0]),
                  let planned = Int(parts[1])
            else {
                return nil
            }
            self.rescheduleCount = count
            self.plannedCount = planned
            self.isIdle = parts.count >= 3 ? (parts[2] == "idle") : true
        }
    }

    private static func probeState(from evaluatedObject: Any?, fallback element: XCUIElement) -> ProbeState? {
        let rawValue: String?
        if let attributes = evaluatedObject as? XCUIElementAttributes {
            rawValue = attributes.value as? String
        } else {
            rawValue = element.exists ? (element.value as? String) : nil
        }
        guard let rawValue else { return nil }
        return ProbeState(rawValue: rawValue)
    }

    /// Bekleyen veya çalışan yeniden planlama kalmayana ve sayaç verilen eşiği geçene kadar bekler.
    @discardableResult
    private func waitForIdleRescheduleCount(
        greaterThan minimumCount: Int,
        timeout: TimeInterval = 15
    ) -> Int {
        let probe = rescheduleProbe
        XCTAssertTrue(probe.waitForExistence(timeout: 10), "Yeniden planlama sondası bulunamadı")
        var observedCount = -1
        let predicate = NSPredicate { evaluatedObject, _ in
            guard let state = Self.probeState(from: evaluatedObject, fallback: probe),
                  state.isIdle,
                  state.rescheduleCount > minimumCount,
                  state.plannedCount > 0
            else {
                return false
            }
            observedCount = state.rescheduleCount
            return true
        }
        let exp = XCTNSPredicateExpectation(predicate: predicate, object: probe)
        wait(for: [exp], timeout: timeout)
        return observedCount
    }
}

/// Ramazan modu UI testleri; tarih `-uiTestNow` ile enjekte edilir, onboarding `-uiTestCity` ile atlanır (RM-T41).
final class RamadanUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    override func tearDownWithError() throws {
        app?.terminate()
        app = nil
    }

    private func launch(at isoDate: String, city: String = "İstanbul") {
        app = XCUIApplication()
        app.launchArguments += [
            "-uiTestReset", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR",
            "-uiTestCity", city, "-uiTestNow", isoDate,
        ]
        app.launch()
    }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id]
    }

    /// AC-5: Ramazan günü öğlen → "İftar" hedefi; gömülü kayıt onaysız olduğundan "Tarihler tahminidir" notu.
    func testRamadanDayShowsIftarCountdown() throws {
        launch(at: "2027-02-15T12:00:00+03:00")

        let hero = element("home.ramadanHero")
        XCTAssertTrue(hero.waitForExistence(timeout: 10), "Ramazan kahraman alanı görünmüyor")
        XCTAssertTrue(hero.label.hasPrefix("İftar, saat "), "Beklenmeyen etiket: \(hero.label)")
        XCTAssertTrue(hero.label.hasSuffix("sonra"), "Kalan süre yok: \(hero.label)")
        XCTAssertTrue(element("home.ramadanEstimated").exists, "Tahmini tarih notu görünmüyor")
        XCTAssertTrue(element("home.prayerRow.aksam").exists, "6 vakitlik liste yerinde kalmalı")

        // RM-FR-036: sahur sorusu bir kez gösterilir; "Hayır" sonrası kaybolur.
        let no = element("home.sahurPrompt.no")
        XCTAssertTrue(no.waitForExistence(timeout: 5), "Sahur sorusu görünmüyor")
        no.tap()
        XCTAssertTrue(no.waitForNonExistence(timeout: 5), "Sahur sorusu kapanmadı")
    }

    /// AC-5: gece 03:00 → İmsak hedefi; "Sahur sonu" metni #39 onayı olmadan gösterilmez (AC-9).
    func testRamadanNightShowsImsakTargetWithNeutralCopy() throws {
        launch(at: "2027-02-15T03:00:00+03:00")

        let hero = element("home.ramadanHero")
        XCTAssertTrue(hero.waitForExistence(timeout: 10), "Ramazan kahraman alanı görünmüyor")
        XCTAssertTrue(hero.label.hasPrefix("İmsak, saat "), "Beklenmeyen etiket: \(hero.label)")
        XCTAssertFalse(app.staticTexts["Sahur sonu"].exists)
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Ramazan'ın")).firstMatch.exists)
    }

    /// AC-6: imsakiye bugünün satırını işaretler ve VoiceOver etiketini taşır.
    func testImsakiyeMarksToday() throws {
        launch(at: "2027-02-15T12:00:00+03:00")

        let link = element("home.imsakiyeLink")
        XCTAssertTrue(link.waitForExistence(timeout: 10), "İmsakiye bağlantısı yok")
        link.tap()

        // Ümmü'l-Kura 1448: 2027-02-08 → 15 Şubat 8. gündür.
        let today = element("imsakiye.row.8")
        XCTAssertTrue(today.waitForExistence(timeout: 5), "Bugünün satırı yok")
        XCTAssertTrue(today.label.contains("15 Şubat Pazartesi"), today.label)
        XCTAssertTrue(today.label.contains("İmsak "), today.label)
        XCTAssertTrue(today.label.contains("İftar "), today.label)
        XCTAssertTrue(today.label.hasSuffix("bugün"), today.label)
        XCTAssertFalse(element("imsakiye.row.7").label.contains("bugün"))
        XCTAssertTrue(app.buttons["Paylaş"].exists, "Paylaş düğmesi yok")
    }

    /// RM-FR-010: Ramazan dışında normal görünüm; Ayarlar'da Ramazan satırı var, İmsakiye satırı yok (30 günden uzak).
    func testOutsideRamadanShowsNormalHero() throws {
        launch(at: "2026-12-07T12:00:00+03:00")

        XCTAssertTrue(app.staticTexts["Sıradaki vakit"].waitForExistence(timeout: 10))
        XCTAssertFalse(element("home.ramadanHero").exists)

        app.buttons["Ayarlar"].tap()
        XCTAssertTrue(element("settings.ramadan").waitForExistence(timeout: 5), "Ayarlar'da Ramazan satırı yok")
        XCTAssertFalse(element("settings.imsakiye").exists, "İmsakiye satırı 30 gün kala görünmeli")
    }

    /// Kararlar 3: Ramazan'a 30 gün kala Ayarlar'da İmsakiye satırı görünür.
    func testImsakiyeRowVisibleThirtyDaysBefore() throws {
        launch(at: "2027-01-20T12:00:00+03:00")

        XCTAssertTrue(app.buttons["Ayarlar"].waitForExistence(timeout: 10))
        app.buttons["Ayarlar"].tap()
        XCTAssertTrue(element("settings.imsakiye").waitForExistence(timeout: 5), "İmsakiye satırı görünmüyor")
    }
}
