import Foundation
import Testing
@testable import HuzurKit

struct PanelV2Tests {
    @Test func embeddedV2Bundles() throws {
        let remote = EffectiveRemoteConfig.embedded
        #expect(remote.cities?.items.count == 81)
        #expect(remote.content?.items.count == 28)
        let calc = try #require(remote.calc)
        #expect(calc.parameters(for: .diyanet)?.temkin[.gunes] == -7)
        #expect(calc.defaults.verseTime == TimeOfDay(hour: 8, minute: 0))
    }

    @Test func copyUsesCatalogFallback() throws {
        let data = Data(#"{"strings":{"first":{"tr":"Uzak","group":"Test"},"second":{"tr":"","group":"Test"},"formatted":{"tr":"%2$lld · %1$@","group":"Test"}}}"#.utf8)
        let copy = RemoteCopy(bundle: try CopyBundle.decode(data))
        #expect(copy.string("first", default: "Yerel") == "Uzak")
        #expect(copy.string("second", default: "Yerel") == "Yerel")
        #expect(copy.string("missing", default: "Yerel") == "Yerel")
        #expect(copy.string("formatted", arguments: [.text("İmsak"), .integer(5)], default: "Yerel") == "5 · İmsak")
    }

    @Test func calcOverridesDefaultsAndDurationsButPreservesUserChoices() throws {
        let embedded = EmbeddedDefaults.standard.data(for: .calc)
        let original = try #require(String(data: embedded, encoding: .utf8))
        let edited = original.replacingOccurrences(of: #""08:00""#, with: #""09:30""#)
            .replacingOccurrences(of: #""afterSunrise": 45"#, with: #""afterSunrise": 20"#)
            .replacingOccurrences(of: #""fajrAngle": 18.0"#, with: #""fajrAngle": 16.0"#)
        let calc = try CalcBundle.decode(Data(edited.utf8))
        var settings = UserSettings()
        settings.calc = calc
        settings.location = SavedLocation(name: "Ankara", coordinates: Coordinates(latitude: 39.9, longitude: 32.8),
                                         timeZoneIdentifier: "Europe/Istanbul")
        #expect(settings.verseTime == TimeOfDay(hour: 9, minute: 30))
        #expect(settings.calculator()?.parameters.fajrAngle == 16)
        #expect(calc.kerahat.afterSunriseMinutes == 20)
        settings.verseTime = TimeOfDay(hour: 10, minute: 0)
        settings.method = .isna
        var restored = try JSONDecoder().decode(UserSettings.self, from: JSONEncoder().encode(settings))
        restored.calc = calc
        #expect(restored.verseTime == TimeOfDay(hour: 10, minute: 0))
        #expect(restored.method == .isna)
        let invalid = edited.replacingOccurrences(of: #""afterSunrise": 20"#, with: #""afterSunrise": 61"#)
        #expect(!RemoteBundleValidation.typed(.calc, Data(invalid.utf8)))
    }

    @Test func explicitFeatureFlagsOverrideEmbeddedDefaults() {
        let data = Data(#"{"flags":{"kerahat":true,"dailyContent":false,"tracking":false,"widgets":false},"minSupportedAppVersion":"1.0.0"}"#.utf8)
        let remote = EffectiveRemoteConfig(values: RemoteValues(values: [.config: .init(data: data, source: .cache(version: 2))]))
        #expect(remote.flags.kerahat)
        #expect(!remote.flags.dailyContent)
        #expect(!remote.flags.tracking)
        #expect(!remote.flags.widgets)
        #expect(remote.flags.favorites)
    }

    @Test func pinnedContentUsesLocalCivilDate() throws {
        let data = Data(#"{"items":[{"id":"a","kind":"ayet","text":"A","reference":"A","source":"A","reviewed":true,"date":"2026-12-10"}]}"#.utf8)
        let bundle = try ContentBundle.decode(data)
        let repository = ContentRepository(items: bundle.items.map(\.dailyItem))
        let selector = DailyContentSelector(repository: repository, timeZone: TimeZone(identifier: "Europe/Istanbul")!)
        let evening = try #require(ISO8601DateFormatter().date(from: "2026-12-09T22:00:00Z"))
        #expect(selector.item(.ayet, on: evening)?.id == "a")
        #expect(selector.item(.ayet, on: evening.addingTimeInterval(-7_200)) == nil)
    }
}
