import Foundation

/// Günün altı vakti. Sıralama kronolojiktir. (FR-001)
public enum Prayer: String, CaseIterable, Codable, CodingKeyRepresentable, Sendable, Comparable, Identifiable {
    case imsak, gunes, ogle, ikindi, aksam, yatsi

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .imsak: PanelText.string("İmsak")
        case .gunes: PanelText.string("Güneş")
        case .ogle: PanelText.string("Öğle")
        case .ikindi: PanelText.string("İkindi")
        case .aksam: PanelText.string("Akşam")
        case .yatsi: PanelText.string("Yatsı")
        }
    }

    /// Güneş bir namaz vakti değildir; varsayılan olarak bildirim gönderilmez.
    public var isObligatoryPrayer: Bool { self != .gunes }

    private var order: Int { Self.allCases.firstIndex(of: self)! }
    public static func < (lhs: Prayer, rhs: Prayer) -> Bool { lhs.order < rhs.order }
}
