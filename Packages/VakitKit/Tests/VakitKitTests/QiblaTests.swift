import Foundation
import VakitKit
import Testing

@Suite("Qibla Tests")
struct QiblaTests {
    private static func bearing(_ lat: Double, _ lon: Double) -> Double? {
        if case let .bearing(value) = Qibla.bearing(from: Coordinates(latitude: lat, longitude: lon)) {
            return value
        }
        return nil
    }

    // MARK: K-T01

    @Test(
        "K-AC-1 / K-FR-001: Kıble açısı bilinen şehirlerde ±0.5° içinde",
        arguments: [
            (41.0082, 28.9784, 151.6),   // İstanbul
            (39.9334, 32.8597, 160.2),   // Ankara
            (38.5012, 43.3729, 191.1),   // Van
            (40.7128, -74.0060, 58.5),   // New York
            (-6.2088, 106.8456, 295.2),  // Cakarta
            (24.4672, 39.6111, 176.2),   // Medine
        ]
    )
    func knownCities(lat: Double, lon: Double, expected: Double) throws {
        let value = try #require(Self.bearing(lat, lon))
        #expect(abs(value - expected) <= 0.5, "\(lat),\(lon) → \(value), beklenen \(expected)")
    }

    @Test("K-AC-2 / K-FR-001: Çıktı [0, 360) aralığında, kutup ve antimeridyende NaN yok")
    func rangeAndNoNaN() {
        let samples: [(Double, Double)] = [
            (90, 0), (-90, 0), (89.9999, 179.9999), (-89.9999, -179.9999),
            (0, 180), (0, -180), (10, 179.999), (-10, -179.999),
            (-21.4225, -140.1738), // Kâbe'nin antipodu
            (0, 0), (60, 100), (-45, -60),
        ]
        for (lat, lon) in samples {
            switch Qibla.bearing(from: Coordinates(latitude: lat, longitude: lon)) {
            case let .bearing(value):
                #expect(!value.isNaN, "\(lat),\(lon) NaN")
                #expect(value >= 0 && value < 360, "\(lat),\(lon) → \(value)")
            case .nearKaaba:
                Issue.record("\(lat),\(lon) yanlışlıkla yakın")
            }
        }
    }

    @Test("K-FR-002: Aynı girdi aynı çıktıyı verir")
    func deterministic() {
        let c = Coordinates(latitude: 41.0082, longitude: 28.9784)
        #expect(Qibla.bearing(from: c) == Qibla.bearing(from: c))
    }

    // MARK: K-T02

    @Test("K-AC-3 / K-FR-003: Kâbe'de ve 500 m uzağında yakın sonucu")
    func nearKaaba() {
        #expect(Qibla.bearing(from: Qibla.kaaba) == .nearKaaba)
        // ~500 m kuzey (1° enlem ≈ 111.2 km)
        let north500 = Coordinates(latitude: Qibla.kaaba.latitude + 0.0045, longitude: Qibla.kaaba.longitude)
        #expect(Qibla.distanceToKaaba(from: north500) < 1_000)
        #expect(Qibla.bearing(from: north500) == .nearKaaba)
        // ~2 km uzakta açı döner
        let north2km = Coordinates(latitude: Qibla.kaaba.latitude + 0.018, longitude: Qibla.kaaba.longitude)
        guard case let .bearing(value) = Qibla.bearing(from: north2km) else {
            Issue.record("2 km uzakta açı beklenirdi")
            return
        }
        #expect(abs(value - 180) < 0.5)
    }

    @Test("K-FR-003: Haversine mesafesi makul")
    func haversine() {
        let istanbul = Coordinates(latitude: 41.0082, longitude: 28.9784)
        let km = Qibla.distanceToKaaba(from: istanbul) / 1_000
        #expect(km > 2_350 && km < 2_420, "İstanbul–Kâbe \(km) km")
    }

    // MARK: K-T03

    @Test("K-FR-011: Göreli açı (−180, 180], + sağ")
    func relativeAngle() {
        #expect(Qibla.relativeAngle(qibla: 152, heading: 122) == 30)
        #expect(Qibla.relativeAngle(qibla: 152, heading: 182) == -30)
        #expect(Qibla.relativeAngle(qibla: 10, heading: 350) == 20)
        #expect(Qibla.relativeAngle(qibla: 350, heading: 10) == -20)
        #expect(Qibla.relativeAngle(qibla: 180, heading: 0) == 180)
        #expect(Qibla.relativeAngle(qibla: 0, heading: 180) == 180)
        #expect(Qibla.relativeAngle(qibla: 45, heading: 45) == 0)
        #expect(Qibla.relativeAngle(qibla: 0, heading: 720) == 0)
    }

    @Test("K-AC-4 / K-FR-015: 350° → 10° geçişinde yumuşatma 0° üzerinden geçer")
    func smootherWraps() {
        var smoother = HeadingSmoother()
        do { let r = smoother.add(350); #expect(r == 350) }
        var previous = 350.0
        for _ in 0..<60 {
            let value = smoother.add(10)
            #expect(value >= 0 && value < 360)
            // 180° civarına asla savrulmaz: 350–360 veya 0–10 aralığında kalır.
            #expect(value >= 349.999 || value <= 10.001, "savrulma: \(value)")
            // Her adım küçük (sıçrama yok).
            #expect(abs(Qibla.relativeAngle(qibla: value, heading: previous)) < 5)
            previous = value
        }
        #expect(abs(Qibla.relativeAngle(qibla: 10, heading: previous)) < 0.01)
    }

    @Test("K-FR-015: α = 0.2 üstel ortalama")
    func smootherAlpha() {
        var smoother = HeadingSmoother()
        _ = smoother.add(0)
        let value = smoother.add(90)
        // sin/cos bileşenleri: (0.2, 0.8) → atan2 ≈ 14.04°
        #expect(abs(value - 14.036) < 0.01)
        smoother.reset()
        do { let r = smoother.add(200); #expect(r == 200) }
    }

    // MARK: K-T04

    @Test("K-AC-6 / K-FR-012: Doğruluk sınıflandırması")
    func accuracy() {
        #expect(HeadingAccuracy.classify(-1) == .unreliable)
        #expect(HeadingAccuracy.classify(10) == .good)
        #expect(HeadingAccuracy.classify(15) == .good)
        #expect(HeadingAccuracy.classify(20) == .weak)
        #expect(HeadingAccuracy.classify(30) == .weak)
        #expect(HeadingAccuracy.classify(40) == .unreliable)
        #expect(HeadingAccuracy.classify(.nan) == .unreliable)
    }

    // MARK: K-T05

    @Test("K-AC-5 / K-FR-020, K-FR-021: Histerezisli hizalama")
    func alignmentHysteresis() {
        var tracker = AlignmentTracker()
        do { let r = tracker.update(relative: 6, accuracy: .good); #expect(r == nil) }
        do { let r = tracker.update(relative: 4, accuracy: .good); #expect(r == .entered) }
        #expect(tracker.isAligned)
        for value in [7.0, 4, -7, 7, 4, 5, 8] {
            do { let r = tracker.update(relative: value, accuracy: .good); #expect(r == nil, "salınımda olay: \(value)") }
        }
        do { let r = tracker.update(relative: 9, accuracy: .good); #expect(r == .exited) }
        #expect(!tracker.isAligned)
        do { let r = tracker.update(relative: 7, accuracy: .good); #expect(r == nil) }
        do { let r = tracker.update(relative: 3, accuracy: .good); #expect(r == .entered) }
        do { let r = tracker.update(relative: -9, accuracy: .good); #expect(r == .exited) }
        do { let r = tracker.update(relative: -5, accuracy: .weak); #expect(r == .entered) }
    }

    @Test("K-FR-022: Güvenilmez doğrulukta hizalı durum yok")
    func alignmentUnreliable() {
        var tracker = AlignmentTracker()
        do { let r = tracker.update(relative: 0, accuracy: .unreliable); #expect(r == nil) }
        #expect(!tracker.isAligned)
        do { let r = tracker.update(relative: 0, accuracy: .good); #expect(r == .entered) }
        do { let r = tracker.update(relative: 0, accuracy: .unreliable); #expect(r == .exited) }
        #expect(!tracker.isAligned)
        do { let r = tracker.update(relative: 0, accuracy: .good); #expect(r == .entered) }
    }

    // MARK: K-T06

    @Test("K-AC-7 / K-FR-023: Dönüş talimatı")
    func turnInstruction() {
        #expect(QiblaTurn(relative: 35, isAligned: false) == .right(degrees: 35))
        #expect(QiblaTurn(relative: -12.4, isAligned: false) == .left(degrees: 12))
        #expect(QiblaTurn(relative: 180, isAligned: false) == .right(degrees: 180))
        #expect(QiblaTurn(relative: -180, isAligned: false) == .right(degrees: 180))
        #expect(QiblaTurn(relative: 340, isAligned: false) == .left(degrees: 20))
        #expect(QiblaTurn(relative: 7, isAligned: true) == .aligned)
        #expect(QiblaTurn(relative: 0.2, isAligned: false) == .right(degrees: 1))
        #expect(QiblaTurn(relative: 3, isAligned: false, accuracy: .unreliable) == .calibrate)
        #expect(QiblaTurn(relative: 40, isAligned: false, accuracy: .unreliable) == .right(degrees: 40))
    }

    @Test("K-AC-7 / K-FR-020: Talimat histerezisle birlikte kenarda titremez")
    func turnWithHysteresis() {
        var tracker = AlignmentTracker()
        var entries = 0
        let turns = [12.0, 5, 6, 4.8, 7.9, 8.5, 6].map { relative in
            if tracker.update(relative: relative, accuracy: .good) == .entered { entries += 1 }
            return QiblaTurn(relative: relative, isAligned: tracker.isAligned)
        }
        #expect(turns == [.right(degrees: 12), .aligned, .aligned, .aligned, .aligned, .right(degrees: 9), .right(degrees: 6)])
        #expect(entries == 1)
    }

    @Test("K-FR-021: Hizalı yeşili tüm vakit zeminlerinde okunaklı")
    func alignedColorContrast() {
        for prayer in Prayer.allCases {
            for system in AtmospherePalette.Appearance.allCases {
                // Ekranın etkin görünümü: imsak/akşam/yatsı her zaman koyu.
                let appearance: AtmospherePalette.Appearance = [.imsak, .aksam, .yatsi].contains(prayer) ? .dark : system
                let palette = AtmospherePalette.forPrayer(prayer, appearance: appearance)
                let green = AtmospherePalette.alignedHex(appearance: appearance)
                for background in [palette.top, palette.bottom] {
                    #expect(AtmospherePalette.contrastRatio(green, background) >= 4.5, "\(prayer) \(appearance)")
                }
                #expect(AtmospherePalette.contrastRatio(green, AtmospherePalette.onAlignedHex(appearance: appearance)) >= 4.5)
            }
        }
    }

    @Test("K-FR-040: 10° dilim")
    func buckets() {
        #expect(QiblaAnnouncement.bucket(relative: 0) == 0)
        #expect(QiblaAnnouncement.bucket(relative: 9.9) == 0)
        #expect(QiblaAnnouncement.bucket(relative: 10) == 1)
        #expect(QiblaAnnouncement.bucket(relative: 30) == 3)
        #expect(QiblaAnnouncement.bucket(relative: -0.1) == -1)
        #expect(QiblaAnnouncement.bucket(relative: -47) == -5)
        #expect(QiblaAnnouncement.bucket(relative: 180) == 18)
    }

    @Test("K-AC-7: Duyuru yalnızca dilim değişince ve en sık 2 sn'de bir")
    func announcementThrottle() {
        var throttle = AnnouncementThrottle()
        let t0 = Date(timeIntervalSince1970: 1_000)
        do { let r = throttle.shouldAnnounce(bucket: 3, at: t0); #expect(r) }
        do { let r = throttle.shouldAnnounce(bucket: 3, at: t0.addingTimeInterval(5)); #expect(!r) }  // aynı dilim
        do { let r = throttle.shouldAnnounce(bucket: 4, at: t0.addingTimeInterval(1)); #expect(!r) }  // çok erken
        do { let r = throttle.shouldAnnounce(bucket: 4, at: t0.addingTimeInterval(2)); #expect(r) }
        do { let r = throttle.shouldAnnounce(bucket: 4, at: t0.addingTimeInterval(10)); #expect(!r) }
        do { let r = throttle.shouldAnnounce(bucket: 5, at: t0.addingTimeInterval(3.5)); #expect(!r) }
        do { let r = throttle.shouldAnnounce(bucket: 5, at: t0.addingTimeInterval(4.1)); #expect(r) }
    }
}
