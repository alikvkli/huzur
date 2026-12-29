import Foundation
import Testing
@testable import VakitKit

/// Sözleşme §13: Kur'an metni.
@Suite("Kur'an metni")
struct QuranTests {
    static let verseCounts = [
        7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135, 112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54,
        45, 83, 182, 88, 75, 85, 54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60, 49, 62, 55,
        78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42, 29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11, 11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6,
    ]
    static let starts: [[Int]] = [
        [1, 1], [2, 142], [2, 253], [3, 93], [4, 24], [4, 148], [5, 82], [6, 111], [7, 88], [8, 41], [9, 93], [11, 6], [12, 53], [15, 1], [17, 1], [18, 75], [21, 1], [23, 1], [25, 21], [27, 56], [29, 46], [33, 31], [36, 28], [39, 32], [41, 47], [46, 1], [51, 31], [58, 1], [67, 1], [78, 1],
    ]

    static func file(dropping sura: Int? = nil) throws -> Data {
        let suras: [[String: Any]] = verseCounts.enumerated().map { index, count in
            let last = index + 1 == sura ? count - 1 : count
            return ["name": "Sure \(index + 1)", "verses": (1...last).map { ["ع\(index + 1):\($0)", "meal \($0)"] }]
        }
        return try JSONSerialization.data(withJSONObject: ["suras": suras])
    }

    static func edition(_ data: Data, juz: [[Int]] = starts) throws -> QuranBundle.Edition? {
        try QuranBundle.decode(JSONSerialization.data(withJSONObject: [
            "file": ["sha256": SHA256Hex.hash(data), "bytes": data.count] as [String: Any],
            "credit": ["name": "QuranEnc.com", "version": "1.0.1"], "juz": juz,
        ])).edition
    }

    @Test func bundleWithoutApprovedTextIsEmptyAndBadBoundariesAreRejected() throws {
        #expect(try QuranBundle.decode(Data("{}".utf8)).edition == nil)
        let data = Data("a".utf8)
        #expect(try Self.edition(data)?.juz.count == 30)
        #expect(throws: (any Error).self) { try Self.edition(data, juz: Array(Self.starts.dropLast())) }
        var unordered = Self.starts
        unordered.swapAt(3, 4)
        #expect(throws: (any Error).self) { try Self.edition(data, juz: unordered) }
    }

    @Test func thirtyJuzCoverEveryVerseOnceInOrder() throws {
        let data = try Self.file()
        let text = try JSONDecoder().decode(QuranText.self, from: data)
        let starts = try #require(try Self.edition(data)).juz
        let all = (1...30).flatMap { text.juz($0, starts: starts) }.flatMap(\.verses).map(\.id)
        #expect(all.count == QuranText.verseCount)
        #expect(zip(all, all.dropFirst()).allSatisfy { $0 < $1 })

        #expect(text.juz(2, starts: starts).map(\.sura) == [2])
        #expect(text.juz(2, starts: starts)[0].verses.first?.id == VerseID(sura: 2, ayah: 142))
        #expect(text.juz(2, starts: starts)[0].verses.last?.id == VerseID(sura: 2, ayah: 252))
        // Cüz 14 sure başında başlar; cüz 13 İbrâhîm'in son ayetinde biter.
        #expect(text.juz(13, starts: starts).last?.verses.last?.id == VerseID(sura: 14, ayah: 52))
        #expect(text.juz(30, starts: starts).last?.verses.last?.id == VerseID(sura: 114, ayah: 6))
        #expect(text.juz(31, starts: starts).isEmpty)
        let edition = try #require(try Self.edition(data))
        #expect(edition.contains(VerseID(sura: 2, ayah: 252), inJuz: 2) && !edition.contains(VerseID(sura: 2, ayah: 253), inJuz: 2))
        #expect(edition.contains(VerseID(sura: 114, ayah: 6), inJuz: 30))
    }

    @Test func indexMatchesTheJuzOfTheText() throws {
        let text = try JSONDecoder().decode(QuranText.self, from: Self.file())
        let starts = Self.starts.map { VerseID(sura: $0[0], ayah: $0[1]) }
        for juz in 1...30 {
            let verses = text.juz(juz, starts: starts).flatMap(\.verses)
            #expect(verses.last?.id == QuranIndex.lastVerse(ofJuz: juz, starts: starts))
            #expect(verses.allSatisfy { QuranIndex.juz(of: $0.id, starts: starts) == juz })
            #expect(verses.count == QuranIndex.size(ofJuz: juz, starts: starts))
        }
        #expect(QuranIndex.label(QuranIndex.lastVerse(ofJuz: 15, starts: starts)) == "Kehf 74")
        #expect(QuranIndex.size(ofJuz: 15, starts: starts) == 185)
    }

    @Test func openTanwinUsesTheUnicodeMarksAndTheVerseNumberDoesNotWrapAlone() {
        let source = "\u{0644}\u{0657}\u{0627} \u{0631}\u{065E} \u{0629}\u{0656}"
        let shown = "\u{0644}\u{08F0}\u{0627} \u{0631}\u{08F1} \u{0629}\u{08F2}"
        #expect(Array(ArabicText.forDisplay(source).unicodeScalars) == Array(shown.unicodeScalars))
        #expect(ArabicText.opening("a b c d e f") == "a b c d e …" && ArabicText.opening("a b") == "a b")
        #expect(Array(ArabicText.verse("\u{0639}", ayah: 12).unicodeScalars)
            == Array("\u{0639}\u{00A0}\u{06DD}\u{0661}\u{0662}".unicodeScalars))
    }

    @Test func basmalaIsShownOnlyWhereTheSuraOpens() throws {
        let text = try JSONDecoder().decode(QuranText.self, from: Self.file())
        let starts = Self.starts.map { VerseID(sura: $0[0], ayah: $0[1]) }
        #expect(text.juz(1, starts: starts).map(\.basmala) == [nil, "ع1:1"])
        #expect(text.juz(2, starts: starts)[0].basmala == nil)
        #expect(text.juz(10, starts: starts).first { $0.sura == 9 }?.basmala == nil)
    }

    @Test func incompleteTextIsRejected() throws {
        let data = try Self.file(dropping: 50)
        #expect(throws: (any Error).self) { try JSONDecoder().decode(QuranText.self, from: data) }
    }

    private actor Server {
        var answer: Data?
        var requests: [String] = []
        init(_ answer: Data?) { self.answer = answer }
        func set(_ data: Data?) { answer = data }
        func get(_ path: String) throws -> Data {
            requests.append(path)
            guard let answer else { throw URLError(.notConnectedToInternet) }
            return answer
        }
    }

    @Test func textIsDownloadedOnceAndThenReadOffline() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let data = try Self.file()
        let edition = try #require(try Self.edition(data))
        let server = Server(data)
        let store = QuranStore(directory: directory) { try await server.get($0) }
        async let first = store.text(edition)
        async let second = store.text(edition)
        #expect(try await first == second)
        #expect(await server.requests == ["v1/quran/\(edition.sha256).json"])

        await server.set(nil)
        _ = try await QuranStore(directory: directory) { try await server.get($0) }.text(edition)
        #expect(await server.requests.count == 1)
    }

    @Test func wrongOrMissingFileIsNotKept() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let data = try Self.file()
        let edition = try #require(try Self.edition(data))
        let server = Server(Data("bozuk".utf8))
        let store = QuranStore(directory: directory) { try await server.get($0) }
        await #expect(throws: QuranStore.StoreError.mismatch) { try await store.text(edition) }
        #expect(!FileManager.default.fileExists(atPath: directory.path))
        // Hata sonrası yeniden denenebilir.
        await server.set(data)
        _ = try await store.text(edition)
    }

    @Test func readerStateSurvivesDamageAndKeepsPreferencesOnDelete() throws {
        let damaged = Data(#"{"showsMeaning":true,"textStep":99,"positions":"x"}"#.utf8)
        let state = try JSONDecoder().decode(QuranReaderState.self, from: damaged)
        #expect(state.showsMeaning && !QuranReaderState().showsMeaning && state.textStep == 0 && state.positions.isEmpty)

        // Olmayan ayete ayraç açılmaz.
        let stray = Data(#"{"bookmarks":[{"sura":115,"ayah":1},{"sura":1,"ayah":8},{"sura":1,"ayah":7}]}"#.utf8)
        #expect(try JSONDecoder().decode(QuranReaderState.self, from: stray).bookmarks == [VerseID(sura: 1, ayah: 7)])

        let name = "quran.tests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = QuranReaderStore(defaults: defaults)
        var saved = QuranReaderState()
        saved.textStep = 9
        saved.positions[3] = VerseID(sura: 3, ayah: 12)
        saved.lines[3] = .init(offset: 40, height: 310)
        saved.toggleBookmark(VerseID(sura: 2, ayah: 255))
        saved.toggleBookmark(VerseID(sura: 18, ayah: 75))
        saved.toggleBookmark(VerseID(sura: 36, ayah: 1))
        saved.toggleBookmark(VerseID(sura: 18, ayah: 75))
        #expect(saved.bookmarks == [VerseID(sura: 36, ayah: 1), VerseID(sura: 2, ayah: 255)])
        store.save(saved)
        #expect(store.load() == saved && store.load().textStep == 3)
        store.deletePlaces()
        #expect(store.load().positions.isEmpty && store.load().lines.isEmpty && store.load().bookmarks.isEmpty && store.load().textStep == 3)
    }

    @Test func pageFoldsFromTheLowerLeftCornerToTheRight() {
        let size = CGSize(width: 400, height: 800)
        let flat = PageFold(size: size, progress: 0), done = PageFold(size: size, progress: 1)
        // Başta yalnızca köşeye değer, sonda sayfa bütünüyle kalkmıştır.
        #expect(flat.lifted.allSatisfy { abs($0.x) < 0.01 && abs($0.y - 800) < 0.01 } && flat.front.count >= 4)
        #expect(done.front.allSatisfy { abs($0.x - 400) < 0.01 } && done.lifted.count == 4)
        #expect(done.lifted.allSatisfy { $0.applying(done.reflection).x >= 399.99 })
        let half = PageFold(size: size, progress: 0.5)
        // Alt köşe üst köşeden önde gider; kat çizgisi yansımada yerinde kalır.
        #expect(half.lifted.filter { $0.y == 800 }.map(\.x).max()! > half.lifted.filter { $0.y == 0 }.map(\.x).max()!)
        let center = half.center.applying(half.reflection)
        #expect(abs(center.x - half.center.x) < 0.01 && abs(center.y - half.center.y) < 0.01)
    }
}
