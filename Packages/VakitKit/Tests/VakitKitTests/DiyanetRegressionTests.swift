import Foundation
import VakitKit
import Testing

/// NFR-002 / T-040: Diyanet yöntemiyle hesaplanan vakitler 81 il merkezinde Diyanet resmi takvimiyle ±2 dk içinde olmalı.
///
/// Referans: `Fixtures/diyanet_81_il.json` — namazvakitleri.diyanet.gov.tr yıllık tablolarından
/// `scripts/fetch_diyanet_reference.py` ile alınmış örneklem (81 il × 28 gün × 6 vakit).
/// `VAKIT_DIYANET_FULL=<yol>` ortam değişkeniyle betiğin `--full` çıktısı (tüm yıl) da denetlenebilir.
@Suite("Diyanet 81 il regresyonu (NFR-002)")
struct DiyanetRegressionTests {
    static let toleranceMinutes = 2

    struct Fixture: Decodable {
        struct City: Decodable {
            let plate: Int
            let name: String
            let latitude: Double
            let longitude: Double
            /// "yyyy-MM-dd" → ["HH:mm" × 6], sıra `columns` ile aynı.
            let rows: [String: [String]]
        }
        let fetchedAt: String
        let columns: [String]?
        let cities: [City]
    }

    struct Deviation: CustomStringConvertible {
        let city: String
        let date: String
        let prayer: Prayer
        let expected: String
        let actual: String
        let minutes: Int
        var description: String {
            "\(city) \(date) \(prayer.displayName): Diyanet \(expected), Vakit \(actual), sapma \(minutes > 0 ? "+" : "")\(minutes) dk"
        }
    }

    static func loadFixture(_ url: URL) throws -> Fixture {
        try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
    }

    static var bundledFixtureURL: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("Fixtures/diyanet_81_il.json")
    }

    /// Her il/gün/vakit için sapmayı (Vakit − Diyanet, dk) hesaplar.
    static func deviations(for fixture: Fixture, elevation: Double = 0) throws -> (all: [Deviation], checked: Int) {
        let tz = try #require(TimeZone(identifier: "Europe/Istanbul"))
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let columns = (fixture.columns ?? Prayer.allCases.map(\.rawValue)).map { Prayer(rawValue: $0)! }
        let hm = DateFormatter()
        hm.calendar = cal
        hm.timeZone = tz
        hm.locale = Locale(identifier: "en_US_POSIX")
        hm.dateFormat = "HH:mm"

        var result: [Deviation] = []
        var checked = 0
        for city in fixture.cities {
            let calc = PrayerTimeCalculator(
                coordinates: Coordinates(latitude: city.latitude, longitude: city.longitude, elevation: elevation),
                parameters: CalculationMethod.diyanet.parameters,
                asrMethod: .standard,
                timeZone: tz
            )
            for (dateString, values) in city.rows.sorted(by: { $0.key < $1.key }) {
                let ymd = dateString.split(separator: "-").map { Int($0)! }
                let noon = cal.date(from: DateComponents(year: ymd[0], month: ymd[1], day: ymd[2], hour: 12))!
                let day = calc.times(on: noon)
                for (prayer, expected) in zip(columns, values) {
                    let parts = expected.split(separator: ":").map { Int($0)! }
                    let reference = cal.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: noon)!
                    let minutes = Int((day[prayer].timeIntervalSince(reference) / 60).rounded())
                    checked += 1
                    result.append(Deviation(
                        city: city.name, date: dateString, prayer: prayer,
                        expected: expected, actual: hm.string(from: day[prayer]), minutes: minutes
                    ))
                }
            }
        }
        return (result, checked)
    }

    static func report(_ all: [Deviation], checked: Int, label: String) -> [Deviation] {
        let failures = all.filter { abs($0.minutes) > toleranceMinutes }
        var lines = ["[NFR-002] \(label): \(checked) vakit karşılaştırıldı, >±\(toleranceMinutes) dk sapma: \(failures.count)"]
        let histogram = Dictionary(grouping: all, by: { abs($0.minutes) }).mapValues(\.count)
        lines.append("  |sapma| dağılımı: " + histogram.keys.sorted().map { "\($0) dk: \(histogram[$0]!)" }.joined(separator: ", "))
        for prayer in Prayer.allCases {
            let m = all.filter { $0.prayer == prayer }.map(\.minutes)
            guard let lo = m.min(), let hi = m.max() else { continue }
            let mean = Double(m.reduce(0, +)) / Double(m.count)
            lines.append("  \(prayer.displayName): min \(lo) / max \(hi) / ort. \(String(format: "%.2f", mean)) dk")
        }
        // İl bazında sistematik kayma (koordinat/rakım kaynaklı sapmaları ayırt etmek için).
        for (city, devs) in Dictionary(grouping: all, by: \.city).sorted(by: { $0.key < $1.key }) {
            let mean = Double(devs.map(\.minutes).reduce(0, +)) / Double(devs.count)
            if abs(mean) >= 0.5 {
                lines.append("  ~ \(city): ortalama kayma \(String(format: "%+.2f", mean)) dk")
            }
        }
        lines += failures.map { "  ✗ \($0)" }
        print(lines.joined(separator: "\n"))
        return failures
    }

    @Test("81 il merkezi × 28 gün × 6 vakit: Diyanet takvimiyle ±2 dk")
    func eightyOneProvincesWithinTolerance() throws {
        let fixture = try Self.loadFixture(Self.bundledFixtureURL)
        #expect(fixture.cities.count == 81)
        #expect(Set(fixture.cities.map(\.plate)) == Set(1...81))

        let (all, checked) = try Self.deviations(for: fixture)
        #expect(checked == 81 * 28 * 6)
        let failures = Self.report(all, checked: checked, label: "örneklem (\(fixture.fetchedAt))")
        for f in failures {
            Issue.record("\(f)")
        }
        // Günlük 0h UT efemeris ile ~%94 birebir eşleşme; vakit-anı efemerisinde ~%68'di. Gerilemeyi yakala.
        let exactShare = Double(all.filter { $0.minutes == 0 }.count) / Double(checked)
        #expect(exactShare >= 0.9, "Birebir eşleşme oranı düştü: \(String(format: "%.1f", exactShare * 100))%")
    }

    @Test("Cihaz konumundan gelen rakım Diyanet vakitlerini değiştirmez (#256)")
    func deviceElevationWithinTolerance() throws {
        let fixture = try Self.loadFixture(Self.bundledFixtureURL)
        let (all, checked) = try Self.deviations(for: fixture, elevation: 1_000)
        for f in Self.report(all, checked: checked, label: "rakım 1000 m") {
            Issue.record("\(f)")
        }
    }

    @Test("Uzak calc paketi de Diyanet'te rakımı yok sayar, diğer yöntemlerde uygular (#256)")
    func remoteParametersElevation() throws {
        let url = Self.bundledFixtureURL.deletingLastPathComponent().appendingPathComponent("RemoteBundles/calc.json")
        let bundle = try CalcBundle.decode(Data(contentsOf: url))
        for method in CalculationMethod.allCases {
            let remote = try #require(bundle.parameters(for: method))
            #expect(remote.usesElevation == (method != .diyanet))
            #expect(method.parameters.usesElevation == remote.usesElevation)
        }
    }

    @Test(
        "Tüm yıl (isteğe bağlı, VAKIT_DIYANET_FULL)",
        .enabled(if: ProcessInfo.processInfo.environment["VAKIT_DIYANET_FULL"] != nil)
    )
    func fullYearWithinTolerance() throws {
        let path = try #require(ProcessInfo.processInfo.environment["VAKIT_DIYANET_FULL"])
        let fixture = try Self.loadFixture(URL(fileURLWithPath: path))
        let (all, checked) = try Self.deviations(for: fixture)
        let failures = Self.report(all, checked: checked, label: "tüm yıl")
        for f in failures.prefix(200) {
            Issue.record("\(f)")
        }
        #expect(failures.isEmpty, "toplam \(failures.count) sapma")
    }
}
