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
        app.launch()
    }

    override func tearDownWithError() throws {
        app?.terminate()
        app = nil
    }

    // MARK: - (a) Onboarding

    func testOnboardingWithCityListShowsSixPrayerTimes() throws {
        completeOnboarding(city: "Ankara")

        for key in Self.prayerKeys {
            let row = app.descendants(matching: .any)["home.prayerRow.\(key)"]
            XCTAssertTrue(row.waitForExistence(timeout: 5), "Ana ekranda \(key) vakti görünmüyor")
        }
        XCTAssertTrue(app.buttons["Şehir: Ankara"].exists, "Ana ekranda seçilen şehir görünmüyor")
    }

    // MARK: - (b) Ayarlar → yeniden planlama

    func testSettingsChangeTriggersReschedule() throws {
        completeOnboarding(city: "Ankara")

        let imsakRow = app.descendants(matching: .any)["home.prayerRow.imsak"]
        XCTAssertTrue(imsakRow.waitForExistence(timeout: 5))
        let imsakBefore = imsakRow.label

        let baseline = waitForStableRescheduleCount()

        // Kontrol: değişiklik yapmadan Ayarlar'ı açıp kapatmak yeniden planlama tetiklemez.
        openSettings()
        app.buttons["Tamam"].tap()
        XCTAssertTrue(imsakRow.waitForExistence(timeout: 5))
        XCTAssertEqual(waitForStableRescheduleCount(), baseline, "Değişiklik olmadan yeniden planlama yapıldı")

        // Hesaplama yöntemini değiştir.
        openSettings()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Vakit hesaplama")).firstMatch.tap()
        let isna = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "ISNA")).firstMatch
        XCTAssertTrue(isna.waitForExistence(timeout: 5))
        isna.tap()
        XCTAssertTrue(isna.isSelected, "ISNA seçili görünmüyor")

        app.navigationBars.buttons.element(boundBy: 0).tap() // Ayarlar köküne dön
        let methodRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Vakit hesaplama")).firstMatch
        XCTAssertTrue(methodRow.waitForExistence(timeout: 5))
        XCTAssertTrue(methodRow.label.contains("ISNA"), "Ayarlar özeti güncellenmedi: \(methodRow.label)")
        app.buttons["Tamam"].tap()

        // Yeniden planlama gözlemlenir: sayaç artar ve ana ekrandaki imsak vakti yeni yönteme göre değişir.
        XCTAssertTrue(imsakRow.waitForExistence(timeout: 5))
        let probe = rescheduleProbe
        let increased = NSPredicate { _, _ in
            Self.rescheduleCount(from: probe) > baseline
        }
        wait(for: [expectation(for: increased, evaluatedWith: probe)], timeout: 5)

        let changed = NSPredicate(format: "label != %@", imsakBefore)
        wait(for: [expectation(for: changed, evaluatedWith: imsakRow)], timeout: 5)
    }

    // MARK: - Helpers

    private func completeOnboarding(city: String) {
        let pickFromList = app.buttons["Şehri listeden seç"]
        XCTAssertTrue(pickFromList.waitForExistence(timeout: 10), "Onboarding şehir adımı açılmadı")
        pickFromList.tap()

        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5), "Şehir seçicide arama alanı yok")
        search.tap()
        search.typeText(city)

        let cityRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "\(city),")).firstMatch
        XCTAssertTrue(cityRow.waitForExistence(timeout: 5), "\(city) listede bulunamadı")
        cityRow.tap()

        let next = app.buttons["Devam et"]
        XCTAssertTrue(next.waitForExistence(timeout: 5), "Şehir seçildikten sonra 'Devam et' çıkmadı")
        next.tap()

        // Bildirim adımı: sistem izin uyarısı çıkmasın diye "Şimdi değil" yolu kullanılır.
        // Simülatörde izin önceden verilmiş/reddedilmişse adımda yalnızca "Başla" bulunur.
        let notNow = app.buttons["Şimdi değil"]
        let start = app.buttons["Başla"]
        let stepShown = NSPredicate { _, _ in notNow.exists || start.exists }
        wait(for: [expectation(for: stepShown, evaluatedWith: app)], timeout: 5)
        (notNow.exists ? notNow : start).tap()

        XCTAssertTrue(
            app.buttons["Ayarlar"].waitForExistence(timeout: 5),
            "Onboarding tamamlandıktan sonra ana ekran açılmadı"
        )
    }

    private func openSettings() {
        let settings = app.buttons["Ayarlar"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
        XCTAssertTrue(app.buttons["Tamam"].waitForExistence(timeout: 5), "Ayarlar açılmadı")
    }

    private var rescheduleProbe: XCUIElement {
        app.descendants(matching: .any)["uitest.rescheduleProbe"]
    }

    private static func rescheduleCount(from probe: XCUIElement) -> Int {
        guard probe.exists, let value = probe.value as? String,
              let first = value.split(separator: "|").first else { return -1 }
        return Int(first) ?? -1
    }

    /// Yeniden planlama sayacı en az 1 sn değişmeyene kadar bekler ve son değeri döndürür.
    private func waitForStableRescheduleCount(timeout: TimeInterval = 10) -> Int {
        let probe = rescheduleProbe
        XCTAssertTrue(probe.waitForExistence(timeout: 5), "Yeniden planlama sondası bulunamadı")
        let deadline = Date().addingTimeInterval(timeout)
        var last = Self.rescheduleCount(from: probe)
        var stableSince = Date()
        while Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            let current = Self.rescheduleCount(from: probe)
            if current != last {
                last = current
                stableSince = Date()
            } else if current > 0, Date().timeIntervalSince(stableSince) >= 1.0 {
                return current
            }
        }
        XCTFail("Yeniden planlama sayacı kararlı hale gelmedi (son: \(last))")
        return last
    }
}
