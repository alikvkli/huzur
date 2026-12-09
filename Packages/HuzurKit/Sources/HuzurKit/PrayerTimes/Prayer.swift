import Foundation

/// Günün altı vakti. Sıralama kronolojiktir. (FR-001)
public enum Prayer: String, CaseIterable, Codable, CodingKeyRepresentable, Sendable, Comparable, Identifiable {
    case imsak, gunes, ogle, ikindi, aksam, yatsi

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .imsak: String(localized: "İmsak")
        case .gunes: String(localized: "Güneş")
        case .ogle: String(localized: "Öğle")
        case .ikindi: String(localized: "İkindi")
        case .aksam: String(localized: "Akşam")
        case .yatsi: String(localized: "Yatsı")
        }
    }

    /// Güneş bir namaz vakti değildir; varsayılan olarak bildirim gönderilmez.
    public var isObligatoryPrayer: Bool { self != .gunes }

    private var order: Int { Self.allCases.firstIndex(of: self)! }
    public static func < (lhs: Prayer, rhs: Prayer) -> Bool { lhs.order < rhs.order }
}
