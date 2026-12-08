import Foundation
import HuzurKit
import Testing

@Suite("RemainingTimeFormatter Tests")
struct RemainingTimeFormatterTests {
    private static let baseDate = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("AC-1 / UX-FR-010: RemainingTimeFormatter formats seconds, minutes, and hours without seconds")
    func ac1_uxFr010_remainingTimeFormatting() {
        let now = Self.baseDate

        // Negative and zero -> "1 dakikadan az"
        #expect(RemainingTimeFormatter.string(from: now, to: now.addingTimeInterval(-45)) == "1 dakikadan az")
        #expect(RemainingTimeFormatter.string(from: now, to: now) == "1 dakikadan az")

        // < 60 s -> "1 dakikadan az"
        #expect(RemainingTimeFormatter.string(from: now, to: now.addingTimeInterval(30)) == "1 dakikadan az")
        #expect(RemainingTimeFormatter.string(from: now, to: now.addingTimeInterval(59)) == "1 dakikadan az")

        // Exact 1 min and < 60 min (rounded down)
        #expect(RemainingTimeFormatter.string(from: now, to: now.addingTimeInterval(60)) == "1 dk sonra")
        #expect(RemainingTimeFormatter.string(from: now, to: now.addingTimeInterval(12 * 60)) == "12 dk sonra")
        #expect(RemainingTimeFormatter.string(from: now, to: now.addingTimeInterval(12 * 60 + 59)) == "12 dk sonra")
        #expect(RemainingTimeFormatter.string(from: now, to: now.addingTimeInterval(59 * 60 + 59)) == "59 dk sonra")

        // >= 60 min with m > 0 -> "\(h) sa \(m) dk sonra"
        #expect(RemainingTimeFormatter.string(from: now, to: now.addingTimeInterval(72 * 60)) == "1 sa 12 dk sonra")
        #expect(RemainingTimeFormatter.string(from: now, to: now.addingTimeInterval(72 * 60 + 59)) == "1 sa 12 dk sonra")

        // >= 60 min with m == 0 -> "\(h) sa sonra"
        #expect(RemainingTimeFormatter.string(from: now, to: now.addingTimeInterval(60 * 60)) == "1 sa sonra")
        #expect(RemainingTimeFormatter.string(from: now, to: now.addingTimeInterval(120 * 60)) == "2 sa sonra")
        #expect(RemainingTimeFormatter.string(from: now, to: now.addingTimeInterval(120 * 60 + 45)) == "2 sa sonra")
    }

    @Test("RM-NFR-002: RemainingTimeFormatter.accessibilityString spells out hours and minutes for VoiceOver")
    func rmNfr002_accessibilityStringSpellsOutUnits() {
        let now = Self.baseDate

        #expect(RemainingTimeFormatter.accessibilityString(from: now, to: now.addingTimeInterval(45)) == "1 dakikadan az")
        #expect(RemainingTimeFormatter.accessibilityString(from: now, to: now.addingTimeInterval(14 * 60)) == "14 dakika sonra")
        #expect(RemainingTimeFormatter.accessibilityString(from: now, to: now.addingTimeInterval(120 * 60)) == "2 saat sonra")
        #expect(RemainingTimeFormatter.accessibilityString(from: now, to: now.addingTimeInterval(134 * 60)) == "2 saat 14 dakika sonra")
    }
}
