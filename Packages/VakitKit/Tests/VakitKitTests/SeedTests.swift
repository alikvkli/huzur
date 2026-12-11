import Foundation
import Testing
import VakitKit

/// `docs/platform/seed/*.json` şema ve sayı testi (sözleşme §8.2, PV-T02).
/// Dosyalar `scripts/export-seed.py` ile üretilir.
@Suite struct SeedTests {
    private func seed(_ name: String) throws -> [String: Any] {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() } // → repo kökü
        url.appendPathComponent("docs/platform/seed/\(name).json")
        let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
        return try #require(object as? [String: Any])
    }

    private func items(_ name: String) throws -> [[String: Any]] {
        try #require(seed(name)["items"] as? [[String: Any]])
    }

    @Test func content() throws {
        let list = try items("content")
        #expect(list.count == 28)
        for item in list {
            #expect(["ayet", "hadis", "dua"].contains(item["kind"] as? String ?? ""))
            for key in ["id", "text", "reference", "source", "reviewedAt"] {
                #expect(!((item[key] as? String) ?? "").isEmpty, "\(key) boş")
            }
            #expect(item["reviewed"] as? Bool == true)
        }
        #expect(Set(list.compactMap { $0["id"] as? String }).count == 28)
    }

    @Test func dhikr() throws {
        let list = try items("dhikr")
        #expect(list.count == 5)
        for (index, item) in list.enumerated() {
            #expect(!((item["key"] as? String) ?? "").isEmpty)
            #expect(!((item["name"] as? String) ?? "").isEmpty)
            #expect((0...9999).contains(item["target"] as? Int ?? -1))
            #expect(item["sortOrder"] as? Int == index)
        }
    }

    @Test func cities() throws {
        let list = try items("cities")
        #expect(list.count == 81)
        #expect(Set(list.compactMap { $0["plateCode"] as? Int }) == Set(1...81))
        for city in list {
            #expect((35.5...42.5).contains(city["latitude"] as? Double ?? 0))
            #expect((25.5...45.0).contains(city["longitude"] as? Double ?? 0))
            #expect(city["elevation"] is NSNumber)
            #expect(city["featured"] is Bool)
        }
    }

    @Test func ramadan() throws {
        let years = try #require(seed("ramadan")["years"] as? [[String: Any]])
        #expect(years.count == 5)
        for year in years {
            let start = try #require(year["start"] as? String), end = try #require(year["end"] as? String)
            let f = DateFormatter()
            f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "UTC")
            let days = Calendar(identifier: .gregorian).dateComponents([.day], from: f.date(from: start)!, to: f.date(from: end)!).day
            #expect([29, 30].contains(days ?? 0))
            let special = try #require(year["specialDays"] as? [[String: String]])
            #expect(Set(special.compactMap { $0["key"] }) == ["kadir", "arife", "bayram"])
            #expect(year["reviewed"] as? Bool == false)
        }
    }

    @Test func calc() throws {
        let doc = try seed("calc")
        let methods = try #require(doc["methods"] as? [[String: Any]])
        #expect(methods.compactMap { $0["id"] as? String } == ["diyanet", "muslimWorldLeague", "isna", "ummAlQura", "egypt"])
        for method in methods {
            #expect((10.0...20.0).contains(method["fajrAngle"] as? Double ?? 0))
            #expect(method["ishaAngle"] != nil || method["ishaInterval"] != nil)
            let temkin = try #require(method["temkin"] as? [String: Int])
            #expect(Set(temkin.keys) == ["imsak", "gunes", "ogle", "ikindi", "aksam", "yatsi"])
            #expect(temkin.values.allSatisfy { (-10...10).contains($0) })
        }
        let kerahat = try #require(doc["kerahat"] as? [String: Int])
        #expect(kerahat == ["afterSunrise": 45, "beforeNoon": 10, "beforeSunset": 45])
        let defaults = try #require(doc["defaults"] as? [String: String])
        #expect(defaults["method"] == "diyanet" && defaults["asr"] == "standard")
        #expect(defaults["verseTime"] == "08:00" && defaults["hadithTime"] == "20:00")
        #expect(doc["reminderOptions"] as? [Int] == [0, 5, 10, 15, 30, 45])
        #expect(doc["sahurReminderOptions"] as? [Int] == [0, 30, 45, 60, 90])
    }

    @Test func copy() throws {
        let strings = try #require(seed("copy")["strings"] as? [String: [String: String]])
        #expect(strings.count >= 300)
        for (key, entry) in strings {
            #expect(!key.isEmpty)
            #expect(!(entry["tr"] ?? "").isEmpty, "tr boş: \(key)")
            #expect(!(entry["group"] ?? "").isEmpty, "group boş: \(key)")
        }
    }

    @Test func qiblaCopyUsesStringCatalogKeys() throws {
        let seed = try seed("copy")
        let data = try JSONSerialization.data(withJSONObject: seed)
        let copy = RemoteCopy(bundle: try CopyBundle.decode(data))
        let entries = try #require(seed["strings"] as? [String: [String: String]])
        let degrees = 27
        let caption = "Seçili şehir: Ankara"
        let resources: [(LocalizedStringResource, [RemoteCopy.Argument])] = [
            ("B", []),
            ("D", []),
            ("G", []),
            ("Kuzeyden saat yönünde · \(caption)", [.text(caption)]),
            ("Kıble yönündesiniz", []),
            ("Kıble: \(degrees)°", [.integer(degrees)]),
            ("Kıble: \(degrees)° · \(caption)", [.integer(degrees), .text(caption)]),
            ("Pusulayı ayarlayın", []),
            ("Sağa \(degrees)° dönün", [.integer(degrees)]),
            ("Sola \(degrees)° dönün", [.integer(degrees)]),
        ]
        for (resource, arguments) in resources {
            #expect(entries[resource.key]?["group"] == "Kıble")
            let text = copy.string(resource.key, arguments: arguments, default: "")
            #expect(text == String(localized: resource))
        }
    }

    @Test func config() throws {
        let flags = try #require(seed("config")["flags"] as? [String: Bool])
        for key in ["ramadanMode", "liveActivity", "qibla", "metrics", "tracking", "kerahat",
                    "dailyContent", "favorites", "widgets", "announcements", "dhikr"] {
            #expect(flags[key] != nil, "bayrak yok: \(key)")
        }
    }
}
