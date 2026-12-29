import Foundation

/// Kartın altında açılan metin: hadisin açıklaması ya da ayetin tamamı. (sözleşme §12.1, GD-FR-002)
public struct DailyDetail: Codable, Sendable, Hashable {
    public struct Verse: Codable, Sendable, Hashable {
        public let sura: Int
        public let ayah: Int
        public let arabic: String
        public let text: String

        public init(sura: Int, ayah: Int, arabic: String, text: String) {
            self.sura = sura
            self.ayah = ayah
            self.arabic = arabic
            self.text = text
        }

        fileprivate var isValid: Bool {
            (1...114).contains(sura) && (1...286).contains(ayah) && !arabic.isBlank && !text.isBlank
        }
    }

    public struct Credit: Codable, Sendable, Hashable {
        public let name: String
        public let version: String?

        public init(name: String, version: String? = nil) {
            self.name = name
            self.version = version
        }

        /// "QuranEnc.com, 1.0.1"
        public var label: String { [name, version].compactMap(\.self).joined(separator: ", ") }
    }

    public let grade: String?
    public let fullText: String?
    public let explanation: String?
    public let lessons: [String]
    public let passage: [Verse]
    public let credit: Credit

    public init(
        grade: String? = nil,
        fullText: String? = nil,
        explanation: String? = nil,
        lessons: [String] = [],
        passage: [Verse] = [],
        credit: Credit
    ) {
        self.grade = grade
        self.fullText = fullText
        self.explanation = explanation
        self.lessons = lessons
        self.passage = passage
        self.credit = credit
    }

    private enum CodingKeys: String, CodingKey { case grade, fullText, explanation, lessons, passage, credit }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func text(_ key: CodingKeys) throws -> String? {
            try c.decodeIfPresent(String.self, forKey: key).flatMap { $0.isBlank ? nil : $0 }
        }
        grade = try text(.grade)
        fullText = try text(.fullText)
        explanation = try text(.explanation)
        lessons = try c.decodeIfPresent([String].self, forKey: .lessons)?.filter { !$0.isBlank } ?? []
        passage = try c.decodeIfPresent([Verse].self, forKey: .passage) ?? []
        credit = try c.decode(Credit.self, forKey: .credit)
        // Eksik ayetli ya da kaynaksız metin gösterilmez (Anayasa III).
        guard !credit.name.isBlank, passage.allSatisfy(\.isValid),
              fullText != nil || explanation != nil || !lessons.isEmpty || !passage.isEmpty
        else { throw RemoteBundleValidationError("Geçersiz içerik detayı") }
    }
}

private extension String {
    var isBlank: Bool { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}
