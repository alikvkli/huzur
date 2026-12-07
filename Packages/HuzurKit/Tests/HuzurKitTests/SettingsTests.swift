import Foundation
import HuzurKit
import Testing

@Suite("UserSettings & SettingsStore Tests")
struct SettingsTests {
    @Test("FR-003 / FR-021 / FR-031: UserSettings Codable round-trip preserves all customized fields")
    func userSettings_codableRoundTrip() throws {
        var original = UserSettings()
        original.location = SavedLocation(
            name: "Ankara",
            coordinates: Coordinates(latitude: 39.9334, longitude: 32.8597, elevation: 938),
            timeZoneIdentifier: "Europe/Istanbul"
        )
        original.method = .ummAlQura
        original.asrMethod = .hanafi
        original.adjustments = [.imsak: -5, .ogle: 2, .aksam: 4]
        original.prayerPreferences = [
            .imsak: PrayerPreference(enabled: true, reminderMinutes: 15, sound: .adhan),
            .gunes: PrayerPreference(enabled: true, reminderMinutes: 5, sound: .system),
            .ogle: PrayerPreference(enabled: false, reminderMinutes: 0, sound: .silent),
            .ikindi: PrayerPreference(enabled: true, reminderMinutes: 30, sound: .adhan),
            .aksam: PrayerPreference(enabled: true, reminderMinutes: 10, sound: .adhan),
            .yatsi: PrayerPreference(enabled: true, reminderMinutes: 45, sound: .system),
        ]
        original.verseEnabled = false
        original.verseTime = TimeOfDay(hour: 7, minute: 30)
        original.hadithEnabled = true
        original.hadithTime = TimeOfDay(hour: 21, minute: 15)
        original.liveActivityEnabled = true
        original.contentSeed = 4321
        original.onboardingCompleted = true

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(UserSettings.self, from: encoded)

        #expect(decoded == original)
    }

    @Test("FR-002 / FR-021 / FR-031: Decoding empty JSON {} yields forward-compatible UserSettings defaults")
    func userSettings_decodingEmptyObjectYieldsDefaults() throws {
        let decoded = try JSONDecoder().decode(UserSettings.self, from: Data("{}".utf8))

        #expect(decoded.location == nil)
        #expect(decoded.method == .diyanet)
        #expect(decoded.asrMethod == .standard)
        #expect(decoded.adjustments.isEmpty)
        #expect(!decoded.preference(for: .gunes).enabled)
        for prayer in [Prayer.imsak, .ogle, .ikindi, .aksam, .yatsi] {
            let pref = decoded.preference(for: prayer)
            #expect(pref.enabled)
            #expect(pref.reminderMinutes == 0)
            #expect(pref.sound == .adhan)
        }
        #expect(decoded.verseEnabled)
        #expect(decoded.verseTime == TimeOfDay(hour: 8, minute: 0))
        #expect(decoded.hadithEnabled)
        #expect(decoded.hadithTime == TimeOfDay(hour: 20, minute: 0))
        #expect(!decoded.liveActivityEnabled)
        #expect((0..<10_000).contains(decoded.contentSeed))
        #expect(!decoded.onboardingCompleted)
    }

    @Test("FR-003: UserSettings.calculator() clamps per-prayer adjustments to [-30, +30] minutes")
    func userSettings_calculatorClampsAdjustments() throws {
        var settings = UserSettings()
        settings.location = SavedLocation(
            name: "İstanbul",
            coordinates: Coordinates(latitude: 41.0082, longitude: 28.9784),
            timeZoneIdentifier: "Europe/Istanbul"
        )
        settings.adjustments = [.ogle: 90, .ikindi: -75]

        let calc = try #require(settings.calculator())
        #expect(calc.adjustments[.ogle] == 30)
        #expect(calc.adjustments[.ikindi] == -30)
    }

    @Test("SettingsStore persists and reloads UserSettings via isolated UserDefaults")
    func settingsStore_saveAndLoad() throws {
        let suiteName = "com.huzur.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = SettingsStore(defaults: defaults)
        var settings = UserSettings()
        settings.method = .muslimWorldLeague
        settings.contentSeed = 888
        settings.onboardingCompleted = true

        store.save(settings)
        let loaded = store.load()
        #expect(loaded == settings)
    }
}
