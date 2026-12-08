import Foundation

/// Takip edilen beş vakit farz namaz. Güneş bir namaz değildir; vitir ilmi inceleme bekliyor. (#32, NT-FR-010)
public enum ObligatoryPrayer: String, CaseIterable, Codable, CodingKeyRepresentable, Sendable, Comparable, Identifiable {
    case sabah, ogle, ikindi, aksam, yatsi

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .sabah: "Sabah"
        case .ogle: "Öğle"
        case .ikindi: "İkindi"
        case .aksam: "Akşam"
        case .yatsi: "Yatsı"
        }
    }

    /// Vakit listesindeki karşılığı: `imsak → sabah`, `gunes → nil`.
    public init?(_ prayer: Prayer) {
        switch prayer {
        case .imsak: self = .sabah
        case .gunes: return nil
        case .ogle: self = .ogle
        case .ikindi: self = .ikindi
        case .aksam: self = .aksam
        case .yatsi: self = .yatsi
        }
    }

    /// Vaktin girişini veren `Prayer` (sabah namazı imsakla girer).
    public var timeKey: Prayer {
        switch self {
        case .sabah: .imsak
        case .ogle: .ogle
        case .ikindi: .ikindi
        case .aksam: .aksam
        case .yatsi: .yatsi
        }
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
    }
}
