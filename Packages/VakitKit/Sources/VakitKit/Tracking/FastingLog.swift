import Foundation

/// Bir Ramazan günü için oruç işareti. İşaretsiz gün üçüncü durumdur. (KO-FR-021, 025)
public enum FastMark: String, Codable, Equatable, Hashable, Sendable {
    case fasted
    case missed
}

/// Ramazan günlerinin oruç işaretleri ve borca bağlanan günler. (KO-FR-020…026)
public struct FastingLog: Codable, Equatable, Sendable {
    public var marks: [DayKey: FastMark]
    public var linkedDays: Set<DayKey>

    public init(marks: [DayKey: FastMark] = [:], linkedDays: Set<DayKey> = []) {
        self.marks = marks
        self.linkedDays = linkedDays
    }

    private enum CodingKeys: String, CodingKey { case marks, linkedDays }

    private struct DynamicDayKey: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    private struct IgnoredElement: Decodable {
        init(from decoder: Decoder) throws {}
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)

        // KO-NFR-005: tek bir tanınmayan FastMark değeri bütün kaydı kaybettirmez; yalnızca o işaret atılır.
        var decodedMarks: [DayKey: FastMark] = [:]
        if c.contains(.marks), (try? c.decodeNil(forKey: .marks)) != true,
           let marksContainer = try? c.nestedContainer(keyedBy: DynamicDayKey.self, forKey: .marks) {
            for key in marksContainer.allKeys {
                guard let day = DayKey(string: key.stringValue),
                      let raw = try? marksContainer.decode(String.self, forKey: key),
                      let mark = FastMark(rawValue: raw)
                else { continue }
                decodedMarks[day] = mark
            }
        }
        marks = decodedMarks

        var decodedLinked: Set<DayKey> = []
        if c.contains(.linkedDays), (try? c.decodeNil(forKey: .linkedDays)) != true,
           var list = try? c.nestedUnkeyedContainer(forKey: .linkedDays) {
            while !list.isAtEnd {
                if let raw = try? list.decode(String.self), let day = DayKey(string: raw) {
                    decodedLinked.insert(day)
                } else {
                    _ = try? list.decode(IgnoredElement.self)
                }
            }
        }
        linkedDays = decodedLinked
    }

    /// Gelecek gün işaretlenemez; geçmiş gün işaretlenir; bugün `.fasted` yalnızca Akşam vakti girince seçilir. (KO-FR-021, AC-3)
    public static func canMark(
        _ mark: FastMark,
        on day: DayKey,
        now: Date,
        maghrib: Date?,
        timeZone: TimeZone
    ) -> Bool {
        let today = DayKey(date: now, timeZone: timeZone)
        if day > today { return false }
        if day < today { return true }
        switch mark {
        case .missed:
            return true
        case .fasted:
            guard let maghrib else { return false }
            return now >= maghrib
        }
    }
}

public extension DayKey {
    /// `CivilDate` değerinden saat diliminden bağımsız `DayKey` üretir. (KO-FR-026, AC-6)
    init(_ civil: CivilDate) {
        self.init(year: civil.year, month: civil.month, day: civil.day)
    }
}

public extension CivilDate {
    /// `DayKey` değerinden saat diliminden bağımsız `CivilDate` üretir. (KO-FR-026, AC-6)
    init(_ day: DayKey) {
        self.init(year: day.year, month: day.month, day: day.day)
    }
}
