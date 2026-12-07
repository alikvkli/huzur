import Foundation
import HuzurKit
import Testing

@Suite("ContentRepository & DailyContentSelector Tests")
struct ContentTests {
    // MARK: - AC-6 / FR-033: Filtering unreviewed & empty-reference items, and bundled JSON validation

    @Test("AC-6 / FR-033: ContentRepository drops reviewed == false and empty/whitespace-reference items")
    func ac6_fr033_repositoryFiltersUnreviewedAndEmptyReferences() throws {
        let items = [
            DailyItem(id: "a1", kind: .ayet, text: "Valid verse", reference: "Bakara 2:286", reviewed: true),
            DailyItem(id: "a2", kind: .ayet, text: "Unreviewed verse", reference: "Bakara 2:1", reviewed: false),
            DailyItem(id: "a3", kind: .ayet, text: "Empty ref verse", reference: "", reviewed: true),
            DailyItem(id: "a4", kind: .ayet, text: "Whitespace ref verse", reference: "   ", reviewed: true),
            DailyItem(id: "h1", kind: .hadis, text: "Valid hadith", reference: "Buhârî, Îmân 4", reviewed: true),
            DailyItem(id: "h2", kind: .hadis, text: "Unreviewed hadith", reference: "Müslim, Îmân 1", reviewed: false),
        ]

        let repo = ContentRepository(items: items)
        #expect(repo.items.map(\.id) == ["a1", "h1"])
        #expect(repo.items(of: .ayet).map(\.id) == ["a1"])
        #expect(repo.items(of: .hadis).map(\.id) == ["h1"])

        // Verify selector never surfaces an unreviewed item across many days
        let tz = try #require(TimeZone(identifier: "Europe/Istanbul"))
        let selector = DailyContentSelector(repository: repo, seed: 42, timeZone: tz)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let start = cal.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 12))!

        for offset in 0..<30 {
            let day = cal.date(byAdding: .day, value: offset, to: start)!
            let verse = try #require(selector.item(.ayet, on: day))
            let hadith = try #require(selector.item(.hadis, on: day))
            #expect(verse.reviewed)
            #expect(verse.id == "a1")
            #expect(hadith.reviewed)
            #expect(hadith.id == "h1")
        }
    }

    @Test("AC-6 / FR-033: ContentRepository.bundled() loads bundled JSON and contains reviewed items of both kinds")
    func ac6_fr033_bundledRepositoryLoadsBothKinds() throws {
        let repo = try ContentRepository.bundled()
        let verses = repo.items(of: .ayet)
        let hadiths = repo.items(of: .hadis)

        #expect(!verses.isEmpty)
        #expect(!hadiths.isEmpty)

        for item in repo.items {
            #expect(item.reviewed)
            #expect(!item.reference.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            #expect(!item.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    // MARK: - AC-4 / FR-030: Deterministic, non-repeating daily selection

    @Test("AC-4 / FR-030: 400-item pool yields 365 distinct consecutive daily selections and deterministic same-day results")
    func ac4_fr030_fourHundredPoolNoRepeatsOver365DaysAndDeterministic() throws {
        let pool = (0..<400).map { idx in
            DailyItem(
                id: String(format: "a%03d", idx),
                kind: .ayet,
                text: "Ayet metni \(idx)",
                reference: "Sure 1:\(idx + 1)",
                reviewed: true
            )
        }
        let repo = ContentRepository(items: pool)

        // Test across multiple timezones including DST-observing zones
        for tzID in ["Europe/Istanbul", "Europe/London", "Australia/Sydney"] {
            let tz = try #require(TimeZone(identifier: tzID))
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = tz

            let selector = DailyContentSelector(repository: repo, seed: 1234, timeZone: tz)
            let startNoon = cal.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 12))!

            var seenIDs = Set<String>()
            for offset in 0..<365 {
                let dayNoon = cal.date(byAdding: .day, value: offset, to: startNoon)!
                let firstCall = try #require(selector.item(.ayet, on: dayNoon))
                let secondCall = try #require(selector.item(.ayet, on: dayNoon))

                // Same day twice -> same item (including different hour within same local day)
                #expect(firstCall == secondCall)
                let eveningSameDay = cal.date(bySettingHour: 21, minute: 30, second: 0, of: dayNoon)!
                #expect(selector.item(.ayet, on: eveningSameDay) == firstCall)

                seenIDs.insert(firstCall.id)
            }

            #expect(seenIDs.count == 365, "Expected 365 unique items in \(tzID), got \(seenIDs.count)")
        }
    }

    @Test("AC-4 / FR-030: 14-item pool yields 14 distinct items across 14 consecutive days")
    func ac4_fr030_fourteenItemPoolAllDistinctOver14Days() throws {
        let pool = (0..<14).map { idx in
            DailyItem(
                id: String(format: "h%02d", idx),
                kind: .hadis,
                text: "Hadis metni \(idx)",
                reference: "Buhârî, Îmân \(idx + 1)",
                reviewed: true
            )
        }
        let repo = ContentRepository(items: pool)
        let tz = try #require(TimeZone(identifier: "Europe/Istanbul"))
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz

        let selector = DailyContentSelector(repository: repo, seed: 77, timeZone: tz)
        let startNoon = cal.date(from: DateComponents(year: 2026, month: 6, day: 1, hour: 12))!

        var seenIDs = Set<String>()
        for offset in 0..<14 {
            let day = cal.date(byAdding: .day, value: offset, to: startNoon)!
            let item = try #require(selector.item(.hadis, on: day))
            seenIDs.insert(item.id)
        }

        #expect(seenIDs.count == 14)
    }

    @Test("FR-030: DailyContentSelector handles pre-2000 dates, negative seeds, and midnight-DST timezones without repeats")
    func fr030_preEpochNegativeSeedAndMidnightDST() throws {
        let pool = (0..<30).map { idx in
            DailyItem(
                id: String(format: "a%02d", idx),
                kind: .ayet,
                text: "Ayet \(idx)",
                reference: "Bakara 2:\(idx + 1)",
                reviewed: true
            )
        }
        let repo = ContentRepository(items: pool)
        let tz = try #require(TimeZone(identifier: "America/Havana"))
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz

        let selector = DailyContentSelector(repository: repo, seed: -999, timeZone: tz)
        let preEpochStart = cal.date(from: DateComponents(year: 1999, month: 3, day: 15, hour: 12))!

        var seenIDs = Set<String>()
        for offset in 0..<30 {
            let day = cal.date(byAdding: .day, value: offset, to: preEpochStart)!
            let item = try #require(selector.item(.ayet, on: day))
            seenIDs.insert(item.id)
        }
        #expect(seenIDs.count == 30)
    }

    // MARK: - AC-3 / UX-FR-033: DailyItem.fits(maxCharacters:)

    @Test("AC-3 / UX-FR-033: DailyItem.fits(maxCharacters:) checks character count without truncating")
    func ac3_uxFr033_dailyItemFitsMaxCharacters() {
        let exact70 = String(repeating: "ş", count: 70)
        let item70 = DailyItem(id: "a70", kind: .ayet, text: exact70, reference: "İnşirah 94:5", reviewed: true)

        #expect(item70.fits(maxCharacters: 70))
        #expect(item70.fits(maxCharacters: 150))
        #expect(!item70.fits(maxCharacters: 69))

        let exact150 = String(repeating: "ğ", count: 150)
        let item150 = DailyItem(id: "a150", kind: .ayet, text: exact150, reference: "Bakara 2:286", reviewed: true)

        #expect(!item150.fits(maxCharacters: 70))
        #expect(item150.fits(maxCharacters: 150))
        #expect(!item150.fits(maxCharacters: 149))
    }
}
