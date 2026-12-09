import Foundation
import Testing
@testable import HuzurKit

/// Issue #117: hesaplama ve Ramazan modu seçenekleri kullanıcıdan alınmıştır; değerler calc paketinden/bayraktan gelir.
struct SettingsRemovedOptionsTests {
    private static let istanbul = SavedLocation(
        name: "İstanbul", coordinates: Coordinates(latitude: 41.0082, longitude: 28.9784),
        timeZoneIdentifier: "Europe/Istanbul"
    )

    private static func calcBundle(method: String, asr: String) throws -> CalcBundle {
        let original = try #require(String(data: EmbeddedDefaults.standard.data(for: .calc), encoding: .utf8))
        let edited = original
            .replacingOccurrences(of: #""method": "diyanet""#, with: #""method": "\#(method)""#)
            .replacingOccurrences(of: #""asr": "standard""#, with: #""asr": "\#(asr)""#)
        return try CalcBundle.decode(Data(edited.utf8))
    }

    @Test func calcValuesApplyWithoutUserSetting() throws {
        let calc = try Self.calcBundle(method: "ummAlQura", asr: "hanafi")
        var settings = UserSettings()
        settings.calc = calc
        settings.location = Self.istanbul
        #expect(settings.method == .ummAlQura)
        #expect(settings.asrMethod == .hanafi)
        let calculator = try #require(settings.calculator())
        #expect(calculator.asrMethod == .hanafi)
        #expect(calculator.parameters == calc.parameters(for: .ummAlQura))
    }

    @Test func oldStoredUserValuesAreIgnored() throws {
        let legacy = #"{"method":"isna","asrMethod":"hanafi","adjustments":{"ogle":20},"ramadanModeEnabled":false,"ramadanModeDisabledYear":1448,"ramadanOffset":{"1448":1},"sahurReminderMinutes":45}"#
        var decoded = try JSONDecoder().decode(UserSettings.self, from: Data(legacy.utf8))
        decoded.calc = try Self.calcBundle(method: "diyanet", asr: "standard")
        #expect(decoded.method == .diyanet)
        #expect(decoded.asrMethod == .standard)
        #expect(decoded.sahurReminderMinutes == 45) // kişisel tercih korunur
        let reencoded = String(decoding: try JSONEncoder().encode(decoded), as: UTF8.self)
        for key in ["asrMethod", "adjustments", "ramadanModeEnabled", "ramadanModeDisabledYear", "ramadanOffset", "\"method\""] {
            #expect(!reencoded.contains(key), "\(key) eski anahtarı yeniden yazılmamalı")
        }
    }

    @Test func ramadanModeOpensOnlyWithFlagAndDates() throws {
        let day = RamadanCalendar.ummAlQuraPeriod(hijriYear: 1448).start.adding(days: 3)
        var settings = UserSettings()
        settings.location = Self.istanbul
        // Bayrak (`flags.ramadanMode`, Shared/HuzurShared.swift) dışında tek girdi tarihtir; kullanıcı ayarı yoktur.
        #expect(RamadanMode(settings: settings).activePeriod(on: day) != nil)
        // Tarih dışında bayrak açık olsa da mod kapalı.
        #expect(RamadanMode(settings: settings).activePeriod(on: day.adding(days: 40)) == nil)
    }
}
