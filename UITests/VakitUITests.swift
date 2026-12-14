import XCTest

/// Onboarding → ana ekran ve Ayarlar → yeniden planlama akışlarının UI testleri (#25).
final class VakitUITests: XCTestCase {
    private var app: XCUIApplication!

    private static let prayerKeys = ["imsak", "gunes", "ogle", "ikindi", "aksam", "yatsi"]

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        try app.useRemoteFixture(flags: ["qibla": true, "greetings": true, "dhikr": true])
        // Her test temiz bir durumla başlar (yalnızca Debug derlemesinde etkin).
        app.launchArguments += ["-uiTestReset", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
    }

    override func tearDownWithError() throws {
        app?.terminate()
        app = nil
    }

    func testFirstLaunchOfflineShowsWaitingScreenBeforeOnboarding() {
        app.launchEnvironment.removeValue(forKey: "VAKIT_UI_TEST_REMOTE_FIXTURE")
        app.launchArguments.append("-uiTestRemoteOffline")
        app.launch()

        let title = app.staticTexts["remoteBootstrap.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "İnternete bağlanın")
        XCTAssertTrue(app.staticTexts[
            "İlk kurulum için internet gerekiyor. Sonrasında Vakit’i çevrimdışı da kullanabilirsiniz."
        ].exists)
        XCTAssertTrue(app.staticTexts["Bağlanınca indirme kendiliğinden devam eder."].exists)
        XCTAssertFalse(app.buttons["Şehri listeden seç"].exists)

        let retry = app.buttons["remoteBootstrap.retry"]
        XCTAssertTrue(retry.exists)
        XCTAssertEqual(retry.label, "Tekrar dene")
        retry.tap()
        XCTAssertTrue(title.exists)
    }

    func testBootstrapLoadingKeepsCityButtonsDisabledWithoutRetry() {
        app.launchArguments += ["-uiTestBootstrapState", "loading"]
        app.launch()

        let progress = app.descendants(matching: .any)["remoteBootstrap.progress"].firstMatch
        XCTAssertTrue(progress.waitForExistence(timeout: 5))
        XCTAssertEqual(progress.value as? String, "8 paketten 5 tanesi")
        XCTAssertFalse(app.buttons["Konumumu kullan"].isEnabled)
        XCTAssertFalse(app.buttons["Şehri listeden seç"].isEnabled)
        XCTAssertFalse(app.buttons["remoteBootstrap.retry"].exists)
    }

    func testBootstrapServerErrorShowsLiveCountdownAndRetry() {
        app.launchArguments += ["-uiTestBootstrapState", "error"]
        app.launch()

        let title = app.staticTexts["remoteBootstrap.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "İndirme tamamlanamadı")

        let countdown = app.staticTexts["remoteBootstrap.countdown"]
        XCTAssertTrue(countdown.exists)
        XCTAssertTrue(countdown.label.hasSuffix("saniye sonra tekrar denenecek"))
        let changes = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", countdown.label), object: countdown)
        XCTAssertEqual(XCTWaiter.wait(for: [changes], timeout: 3), .completed)

        let retry = app.buttons["remoteBootstrap.retry"]
        XCTAssertTrue(retry.isHittable)
        XCTAssertEqual(retry.label, "Şimdi tekrar dene")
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
        app.launchArguments += ["-uiTestNow", "2027-01-15T14:00:00+03:00"]
        app.launch()
        completeOnboarding(city: "Ankara")

        let imsakRow = app.descendants(matching: .any)["home.prayerRow.imsak"]
        XCTAssertTrue(imsakRow.waitForExistence(timeout: 10))

        let baseline = waitForIdleRescheduleCount(greaterThan: 0)

        // Kontrol: değişiklik yapmadan Ayarlar'a gidip dönmek yeniden planlama tetiklemez.
        openSettings()
        openTimes()
        XCTAssertTrue(imsakRow.waitForExistence(timeout: 10))
        XCTAssertEqual(
            waitForIdleRescheduleCount(greaterThan: 0),
            baseline,
            "Değişiklik olmadan yeniden planlama yapıldı"
        )

        // Kişisel bir tercihi (İmsak bildirimi) değiştir; hesaplama yöntemi artık panelden gelir.
        openSettings()
        let notificationsRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Bildirimler")).firstMatch
        XCTAssertTrue(notificationsRow.waitForExistence(timeout: 10))
        notificationsRow.tap()
        let imsakPref = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "İmsak")).firstMatch
        XCTAssertTrue(imsakPref.waitForExistence(timeout: 10))
        imsakPref.tap()
        let toggle = app.switches["Bildirim"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let initialToggleValue = try XCTUnwrap(toggle.value as? String)
        // Form satırının dokunma alanı anahtarı da kapsar. Anahtar sağ uçtadır.
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        let changed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value != %@", initialToggleValue),
            object: toggle
        )
        wait(for: [changed], timeout: 5)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap() // Ayarlar köküne dön
        openTimes()

        // Yeniden planlama gözlemlenir: sayaç artar.
        XCTAssertTrue(imsakRow.waitForExistence(timeout: 10))
        waitForIdleRescheduleCount(greaterThan: baseline)
    }

    // MARK: - Helpers

    func testSkipTour() {
        app.launch()
        completeOnboarding(city: "Ankara", skip: true)
        app.terminate()
        app.launchArguments.removeAll { $0 == "-uiTestReset" }
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Vakitler"].waitForExistence(timeout: 10))
    }

    func testTourWithoutOptionalFeatures() throws {
        try app.useRemoteFixture(flags: [
            "qibla": false, "tracking": false, "greetings": false, "dhikr": false, "liveActivity": false,
        ])
        app.launch()
        completeOnboarding(city: "Ankara", features: ["city", "notifications", "appearance"])
    }

    private func completeOnboarding(
        city: String,
        features: [String] = [
            "city", "qibla", "tracking", "explore", "dhikrPicker", "dhikr",
            "notifications", "appearance", "countdown",
        ],
        skip: Bool = false
    ) {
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

        for feature in features {
            XCTAssertTrue(app.staticTexts["tour.\(feature)"].waitForExistence(timeout: 8))
            if skip {
                app.buttons["Turu atla"].tap()
                break
            }
            app.buttons["tour.next"].tap()
        }

        XCTAssertTrue(
            app.tabBars.buttons["Vakitler"].waitForExistence(timeout: 10),
            "Onboarding tamamlandıktan sonra ana ekran açılmadı"
        )
    }

    private func openSettings() {
        let settings = app.tabBars.buttons["Ayarlar"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(app.navigationBars["Ayarlar"].waitForExistence(timeout: 10), "Ayarlar açılmadı")
    }

    private func openTimes() {
        app.tabBars.buttons["Vakitler"].tap()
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
        let result = XCTWaiter.wait(for: [exp], timeout: timeout)
        XCTAssertEqual(result, .completed, "Beklenen sayaç > \(minimumCount), sonda: \(probe.value ?? "yok")")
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

    private func launch(at isoDate: String, city: String = "İstanbul") throws {
        app = XCUIApplication()
        try app.useRemoteFixture()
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
        try launch(at: "2027-02-15T12:00:00+03:00")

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

    /// AC-5: gece 03:00 → gömülü "Sahur sonu" etiketiyle İmsak vaktine geri sayım.
    func testRamadanNightCountsDownToImsak() throws {
        try launch(at: "2027-02-15T03:00:00+03:00")

        let hero = element("home.ramadanHero")
        XCTAssertTrue(hero.waitForExistence(timeout: 10), "Ramazan kahraman alanı görünmüyor")
        let imsak = element("home.prayerRow.imsak")
        XCTAssertTrue(imsak.exists, "İmsak satırı görünmüyor")
        let imsakTime = try XCTUnwrap(imsak.label.split(separator: ",").dropFirst().first)
        XCTAssertTrue(hero.label.hasPrefix("Sahur sonu,\(imsakTime), "), "Beklenmeyen etiket: \(hero.label)")
        XCTAssertTrue(hero.label.hasSuffix("sonra"), "Kalan süre yok: \(hero.label)")
    }

    /// AC-6: imsakiye bugünün satırını işaretler ve VoiceOver etiketini taşır.
    func testImsakiyeMarksToday() throws {
        try launch(at: "2027-02-15T12:00:00+03:00")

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

    /// RM-FR-010: Ramazan dışında normal görünüm; Ayarlar'da Ramazan ve İmsakiye satırları yok (30 günden uzak).
    func testOutsideRamadanShowsNormalHero() throws {
        try launch(at: "2026-12-07T12:00:00+03:00")

        XCTAssertTrue(app.staticTexts["Sıradaki vakit"].waitForExistence(timeout: 10))
        XCTAssertFalse(element("home.ramadanHero").exists)

        app.tabBars.buttons["Ayarlar"].tap()
        XCTAssertTrue(app.navigationBars["Ayarlar"].waitForExistence(timeout: 5))
        XCTAssertFalse(element("settings.ramadan").exists, "Ramazan satırı 30 gün kala görünmeli")
        XCTAssertFalse(element("settings.imsakiye").exists, "İmsakiye satırı 30 gün kala görünmeli")
    }

    /// Kararlar 3: Ramazan'a 30 gün kala Ayarlar'da İmsakiye satırı görünür.
    func testImsakiyeRowVisibleThirtyDaysBefore() throws {
        try launch(at: "2027-01-20T12:00:00+03:00")

        let settings = app.tabBars.buttons["Ayarlar"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(element("settings.imsakiye").waitForExistence(timeout: 5), "İmsakiye satırı görünmüyor")
        XCTAssertTrue(element("settings.ramadan").exists, "Ramazan satırı görünmüyor")
    }
}
