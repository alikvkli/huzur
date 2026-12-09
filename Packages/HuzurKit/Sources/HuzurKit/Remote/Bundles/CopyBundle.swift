import Foundation

/// `copy` paketi (sözleşme §8.2). Boş metin katalogdan gelir. (RC-FR-034)
public struct CopyBundle: RemoteBundle, Hashable {
    public static let kind = BundleKind.copy

    struct Entry: Decodable {
        let tr: String
        let isPublished: Bool

        private enum CodingKeys: String, CodingKey { case tr, reviewed, group }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            tr = try c.decodeNonBlankString(forKey: .tr)
            isPublished = try c.decodeIfPresent(String.self, forKey: .group) != nil
                || (try c.decodeIfPresent(Bool.self, forKey: .reviewed)) == true
        }
    }

    /// Yayındaki anahtarların Türkçe metinleri.
    public let strings: [String: String]

    private enum CodingKeys: String, CodingKey { case strings }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let entries = try c.decode([String: LossyElement<Entry>].self, forKey: .strings)
        var strings: [String: String] = [:]
        for (key, element) in entries {
            if let entry = element.value, entry.isPublished { strings[key] = entry.tr }
        }
        self.strings = strings
    }
}

public struct RemoteCopy: Sendable, Hashable {
    private let strings: [String: String]

    public init(bundle: CopyBundle?) {
        strings = bundle?.strings ?? [:]
    }

    public func string(_ key: String, default fallback: @autoclosure () -> String) -> String {
        strings[key] ?? fallback()
    }

    public enum Argument {
        case text(String)
        case integer(Int)

        fileprivate var placeholder: String {
            switch self {
            case .text: "%@"
            case .integer: "%lld"
            }
        }

        fileprivate var value: String {
            switch self {
            case let .text(value): value
            case let .integer(value): String(value)
            }
        }
    }

    public func string(_ key: String, arguments: [Argument], default fallback: @autoclosure () -> String) -> String {
        guard let pattern = strings[key] else { return fallback() }
        let placeholders = pattern.matches(of: /%%|%(?:([1-9][0-9]*)\$)?(@|lld)/)
        var result = ""
        var cursor = pattern.startIndex
        var nextIndex = 0
        var usedIndices = Set<Int>()
        for match in placeholders {
            result += pattern[cursor..<match.range.lowerBound]
            if match.output.0 == "%%" {
                result += "%"
            } else {
                let index: Int
                if let position = match.output.1 {
                    guard let number = Int(position) else { return fallback() }
                    index = number - 1
                } else {
                    index = nextIndex
                    nextIndex += 1
                }
                guard arguments.indices.contains(index),
                      "%\(match.output.2 ?? "")" == arguments[index].placeholder
                else { return fallback() }
                result += arguments[index].value
                usedIndices.insert(index)
            }
            cursor = match.range.upperBound
        }
        guard usedIndices.count == arguments.count else { return fallback() }
        return result + pattern[cursor...]
    }
}
