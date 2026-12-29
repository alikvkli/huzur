import Foundation

/// Ayetin mushaftaki yeri.
public struct VerseID: Sendable, Hashable, Codable, Comparable {
    public let sura: Int
    public let ayah: Int

    public init(sura: Int, ayah: Int) {
        self.sura = sura
        self.ayah = ayah
    }

    public static func < (lhs: VerseID, rhs: VerseID) -> Bool {
        (lhs.sura, lhs.ayah) < (rhs.sura, rhs.ayah)
    }
}

/// Onaylı Kur'an metninin adresi (sözleşme §13.1). Onaylı metin yoksa paket `{}`dir.
public struct QuranBundle: RemoteBundle, Hashable {
    public static let kind = BundleKind.quran

    public struct Edition: Sendable, Hashable {
        public let sha256: String
        public let bytes: Int
        public let credit: DailyDetail.Credit
        /// 30 cüzün ilk ayeti.
        public let juz: [VerseID]

        public func contains(_ verse: VerseID, inJuz number: Int) -> Bool {
            juz.indices.contains(number - 1) && verse >= juz[number - 1] && (number == juz.count || verse < juz[number])
        }

        var path: String { "v1/quran/\(sha256).json" }
    }

    public let edition: Edition?

    private enum CodingKeys: String, CodingKey { case file, credit, juz }
    private struct File: Decodable { let sha256: String; let bytes: Int }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        guard let file = try c.decodeIfPresent(File.self, forKey: .file) else {
            edition = nil
            return
        }
        let starts = try c.decode([[Int]].self, forKey: .juz)
        let juz = starts.compactMap { $0.count == 2 ? VerseID(sura: $0[0], ayah: $0[1]) : nil }
        guard SHA256Hex.isValidLowercaseHex(file.sha256), (1...QuranStore.maximumBytes).contains(file.bytes),
              starts.count == Hatim.juzCount, juz.count == Hatim.juzCount, juz[0] == VerseID(sura: 1, ayah: 1),
              zip(juz, juz.dropFirst()).allSatisfy({ $0 < $1 }), juz.allSatisfy({ $0.sura <= QuranText.suraCount && $0.ayah >= 1 })
        else { throw RemoteBundleValidationError("Kur'an metni adresi geçersiz") }
        edition = Edition(sha256: file.sha256, bytes: file.bytes,
                          credit: try c.decode(DailyDetail.Credit.self, forKey: .credit), juz: juz)
    }
}

/// İndirilen metin: 114 sure, 6.236 ayet. Eksik dosya bütünüyle reddedilir (sözleşme §13.2).
public struct QuranText: Sendable, Equatable, Decodable {
    public static let suraCount = 114
    public static let verseCount = 6236

    public struct Verse: Sendable, Hashable, Identifiable {
        public let id: VerseID
        public let arabic: String
        public let meaning: String
    }

    /// Bir surenin cüze düşen ayetleri.
    public struct Section: Sendable, Hashable, Identifiable {
        public let sura: Int
        public let name: String
        /// Sure bu cüzde başlıyorsa ve besmele ayrı yazılıyorsa besmele.
        public let basmala: String?
        public let verses: [Verse]
        public var id: Int { sura }
    }

    private struct Sura: Sendable, Equatable, Decodable {
        let name: String
        let verses: [[String]]
    }

    private let suras: [Sura]

    public init(from decoder: Decoder) throws {
        enum CodingKeys: String, CodingKey { case suras }
        suras = try decoder.container(keyedBy: CodingKeys.self).decode([Sura].self, forKey: .suras)
        guard suras.count == Self.suraCount, suras.enumerated().allSatisfy({ $1.verses.count == QuranIndex.verseCount($0 + 1) }),
              suras.allSatisfy({ sura in
                  !sura.name.isEmpty && !sura.verses.isEmpty
                      && sura.verses.allSatisfy { $0.count == 2 && !$0[0].isEmpty && !$0[1].isEmpty }
              })
        else { throw RemoteBundleValidationError("Kur'an metni eksik") }
    }

    public func verse(_ id: VerseID) -> Verse? {
        guard suras.indices.contains(id.sura - 1), suras[id.sura - 1].verses.indices.contains(id.ayah - 1) else { return nil }
        let text = suras[id.sura - 1].verses[id.ayah - 1]
        return Verse(id: id, arabic: text[0], meaning: text[1])
    }

    /// `number`. cüzün ayetleri, surelere bölünmüş. Bir sonraki cüzün ilk ayetinde biter.
    public func juz(_ number: Int, starts: [VerseID]) -> [Section] {
        guard starts.indices.contains(number - 1) else { return [] }
        let first = starts[number - 1]
        let end = starts.indices.contains(number) ? starts[number] : VerseID(sura: Self.suraCount + 1, ayah: 1)
        return (first.sura...min(end.sura, Self.suraCount)).compactMap { number in
            let sura = suras[number - 1]
            let verses = sura.verses.enumerated().compactMap { index, text -> Verse? in
                let id = VerseID(sura: number, ayah: index + 1)
                return id >= first && id < end ? Verse(id: id, arabic: text[0], meaning: text[1]) : nil
            }
            guard let opening = verses.first else { return nil }
            // Fâtiha'nın ilk ayeti besmeledir; Tevbe besmelesiz başlar.
            let hasBasmala = opening.id.ayah == 1 && number != 1 && number != 9
            return Section(sura: number, name: sura.name, basmala: hasBasmala ? suras[0].verses[0][0] : nil, verses: verses)
        }
    }
}
