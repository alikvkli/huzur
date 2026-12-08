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
