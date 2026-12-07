import Foundation

/// Günün altı vakti. Sıralama kronolojiktir. (FR-001)
public enum Prayer: String, CaseIterable, Codable, CodingKeyRepresentable, Sendable, Comparable, Identifiable {
    case imsak, gunes, ogle, ikindi, aksam, yatsi

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .imsak: "İmsak"
        case .gunes: "Güneş"
        case .ogle: "Öğle"
        case .ikindi: "İkindi"
        case .aksam: "Akşam"
        case .yatsi: "Yatsı"
        }
    }

    /// Güneş bir namaz vakti değildir; varsayılan olarak bildirim gönderilmez.
    public var isObligatoryPrayer: Bool { self != .gunes }

    private var order: Int { Self.allCases.firstIndex(of: self)! }
    public static func < (lhs: Prayer, rhs: Prayer) -> Bool { lhs.order < rhs.order }
}
