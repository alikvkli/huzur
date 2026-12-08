import CryptoKit
import Foundation

/// RFC 8785 (JSON Canonicalization Scheme — JCS) kanonikleştirme hataları.
public enum CanonicalJSONError: Error, Sendable, Equatable {
    case invalidUTF8
    case invalidJSON(String)
    case duplicateObjectKey(String)
    case loneSurrogate
    case nonFiniteNumber
    case nestingTooDeep
}

/// RFC 8785 (JCS) kanonik JSON üreticisi. (RC-FR-005, RC-AC-2)
///
/// Kurallar:
/// - Nesne anahtarları UTF-16 kod birimi (`UInt16`) sırasına göre dizilir; Unicode normalizasyonu yapılmaz.
/// - Sayılar IEEE 754 ikili64 (`Double`) olarak çözülür ve ECMAScript `Number::toString` kurallarıyla yazılır.
/// - Dizgilerde yalnızca zorunlu kontrol karakterleri (`\b`, `\t`, `\n`, `\f`, `\r`, küçük harf `\u00xx`),
///   `\"` ve `\\` kaçırılır; `/` dahil diğer tüm karakterler ham UTF-8 baytları olarak yazılır.
/// - Boşluk bırakılmaz.
public enum CanonicalJSON {
    static let maxNestingDepth = 512

    enum Node: Sendable {
        case null
        case bool(Bool)
        case number(Double)
        case string(String)
        case array([Node])
        case object([(key: String, value: Node)])
    }

    /// Verilen UTF-8 JSON baytlarını RFC 8785 kanonik UTF-8 bayt dizisine dönüştürür.
    public static func canonicalBytes(of data: Data) throws -> Data {
        try canonicalBytes(of: data, excluding: Set<String>())
    }

    /// Kök JSON nesnesinden belirtilen üst seviye alanı (ör. `"signature"`) çıkararak kanonik UTF-8 baytlarını üretir.
    public static func canonicalBytes(of data: Data, excluding excludedKey: String) throws -> Data {
        try canonicalBytes(of: data, excluding: Set([excludedKey]))
    }

    /// Kök JSON nesnesinden belirtilen üst seviye alanları çıkararak kanonik UTF-8 baytlarını üretir.
    public static func canonicalBytes(of data: Data, excluding excludedKeys: Set<String>) throws -> Data {
        let root = try parseRoot(from: data)
        return serializeRoot(root, excludingTopLevelKeys: excludedKeys)
    }

    /// Kanonik JSON çıktısını UTF-8 `String` olarak döner.
    public static func canonicalString(of data: Data, excluding excludedKeys: Set<String> = []) throws -> String {
        let bytes = try canonicalBytes(of: data, excluding: excludedKeys)
        return String(decoding: bytes, as: UTF8.self)
    }

    // MARK: - Internal AST Entry Points (used by SignatureVerifier to avoid double parsing)

    static func parseRoot(from data: Data) throws -> Node {
        let bytes = [UInt8](data)
        guard isValidUTF8(bytes) else {
            throw CanonicalJSONError.invalidUTF8
        }
        var parser = Parser(bytes: bytes)
        let node = try parser.parseRoot()
        return node
    }

    static func serializeRoot(_ root: Node, excludingTopLevelKeys excludedKeys: Set<String> = []) -> Data {
        let filtered: Node
        if !excludedKeys.isEmpty, case .object(let entries) = root {
            let excludedUTF16 = Set(excludedKeys.map { Array($0.utf16) })
            filtered = .object(entries.filter { !excludedUTF16.contains(Array($0.key.utf16)) })
        } else {
            filtered = root
        }
        var output: [UInt8] = []
        output.reserveCapacity(256)
        appendCanonical(filtered, to: &output)
        return Data(output)
    }

    // MARK: - Strict UTF-8 Validation

    private static func isValidUTF8(_ bytes: [UInt8]) -> Bool {
        var iterator = bytes.makeIterator()
        var codec = UTF8()
        while true {
            switch codec.decode(&iterator) {
            case .scalarValue:
                continue
            case .emptyInput:
                return true
            case .error:
                return false
            }
        }
    }

    // MARK: - RFC 8785 Serializer

    private static func appendCanonical(_ node: Node, to out: inout [UInt8]) {
        switch node {
        case .null:
            out.append(contentsOf: [0x6E, 0x75, 0x6C, 0x6C]) // null
        case .bool(true):
            out.append(contentsOf: [0x74, 0x72, 0x75, 0x65]) // true
        case .bool(false):
            out.append(contentsOf: [0x66, 0x61, 0x6C, 0x73, 0x65]) // false
        case .number(let value):
            let formatted = formatECMANumber(value)
            out.append(contentsOf: formatted.utf8)
        case .string(let string):
            appendCanonicalString(string, to: &out)
        case .array(let elements):
            out.append(0x5B) // [
            for (idx, element) in elements.enumerated() {
                if idx > 0 { out.append(0x2C) } // ,
                appendCanonical(element, to: &out)
            }
            out.append(0x5D) // ]
        case .object(let entries):
            let sorted = entries.sorted { lhs, rhs in
                lhs.key.utf16.lexicographicallyPrecedes(rhs.key.utf16)
            }
            out.append(0x7B) // {
            for (idx, entry) in sorted.enumerated() {
                if idx > 0 { out.append(0x2C) } // ,
                appendCanonicalString(entry.key, to: &out)
                out.append(0x3A) // :
                appendCanonical(entry.value, to: &out)
            }
            out.append(0x7D) // }
        }
    }

    private static let lowercaseHexDigits: [UInt8] = Array("0123456789abcdef".utf8)

    private static func appendCanonicalString(_ string: String, to out: inout [UInt8]) {
        out.append(0x22) // "
        for scalar in string.unicodeScalars {
            let v = scalar.value
            switch v {
            case 0x08:
                out.append(contentsOf: [0x5C, 0x62]) // \b
            case 0x09:
                out.append(contentsOf: [0x5C, 0x74]) // \t
            case 0x0A:
                out.append(contentsOf: [0x5C, 0x6E]) // \n
            case 0x0C:
                out.append(contentsOf: [0x5C, 0x66]) // \f
            case 0x0D:
                out.append(contentsOf: [0x5C, 0x72]) // \r
            case 0x22:
                out.append(contentsOf: [0x5C, 0x22]) // \"
            case 0x5C:
                out.append(contentsOf: [0x5C, 0x5C]) // \\
            case 0x00...0x1F:
                let hi = lowercaseHexDigits[Int((v >> 4) & 0x0F)]
                let lo = lowercaseHexDigits[Int(v & 0x0F)]
                out.append(contentsOf: [0x5C, 0x75, 0x30, 0x30, hi, lo]) // \u00xx
            default:
                out.append(contentsOf: scalar.utf8)
            }
        }
        out.append(0x22) // "
    }

    /// ECMA-262 `Number::toString` (RFC 8785 §3.2.2.3).
    static func formatECMANumber(_ value: Double) -> String {
        precondition(value.isFinite)
        if value == 0.0 {
            // IEEE 754 +0.0 ve -0.0 ikisi de "0" olarak yazılır.
            return "0"
        }
        if value < 0.0 {
            return "-" + formatECMANumber(-value)
        }

        // Swift'in en kısa yuvarlama-korumalı (shortest round-trip, even-rounding) gösteriminden
        // anlamlı basamakları (s, k) ve üssü (n) çıkarıp ECMA-262 §6.1.6.1.20 adım 6–10'u uygula.
        let raw = String(value)
        var mantissaPart = Substring(raw)
        var sciExp = 0
        if let eIndex = raw.firstIndex(where: { $0 == "e" || $0 == "E" }) {
            mantissaPart = raw[..<eIndex]
            sciExp = Int(raw[raw.index(after: eIndex)...]) ?? 0
        }

        var digits: [Character] = []
        digits.reserveCapacity(mantissaPart.count)
        var intDigitCount = 0
        var seenDot = false
        for ch in mantissaPart {
            if ch == "." {
                seenDot = true
            } else {
                digits.append(ch)
                if !seenDot { intDigitCount += 1 }
            }
        }

        var firstNonZero = 0
        while firstNonZero < digits.count, digits[firstNonZero] == "0" {
            firstNonZero += 1
        }

        let n = sciExp + intDigitCount - firstNonZero
        var significand = Array(digits[firstNonZero...])
        while significand.count > 1, significand.last == "0" {
            significand.removeLast()
        }

        let k = significand.count
        let s = String(significand)

        if k <= n, n <= 21 {
            return s + String(repeating: "0", count: n - k)
        } else if n > 0, n <= 21 {
            let splitIndex = s.index(s.startIndex, offsetBy: n)
            return String(s[..<splitIndex]) + "." + String(s[splitIndex...])
        } else if n > -6, n <= 0 {
            return "0." + String(repeating: "0", count: -n) + s
        } else if k == 1 {
            let expValue = n - 1
            let sign = expValue > 0 ? "+" : "-"
            return s + "e" + sign + String(abs(expValue))
        } else {
            let secondIndex = s.index(after: s.startIndex)
            let expValue = n - 1
            let sign = expValue > 0 ? "+" : "-"
            return String(s[..<secondIndex]) + "." + String(s[secondIndex...]) + "e" + sign + String(abs(expValue))
        }
    }

    // MARK: - Strict RFC 8259 / I-JSON Parser

    private struct Parser {
        let bytes: [UInt8]
        var index: Int = 0

        mutating func parseRoot() throws -> Node {
            skipWhitespace()
            guard index < bytes.count else {
                throw CanonicalJSONError.invalidJSON("Empty input")
            }
            let node = try parseValue(depth: 0)
            skipWhitespace()
            guard index == bytes.count else {
                throw CanonicalJSONError.invalidJSON("Trailing content after root JSON value")
            }
            return node
        }

        private mutating func skipWhitespace() {
            while index < bytes.count {
                switch bytes[index] {
                case 0x20, 0x09, 0x0A, 0x0D:
                    index += 1
                default:
                    return
                }
            }
        }

        private mutating func parseValue(depth: Int) throws -> Node {
            guard depth < CanonicalJSON.maxNestingDepth else {
                throw CanonicalJSONError.nestingTooDeep
            }
            skipWhitespace()
            guard index < bytes.count else {
                throw CanonicalJSONError.invalidJSON("Unexpected end of input")
            }

            switch bytes[index] {
            case 0x7B: // {
                return try parseObject(depth: depth + 1)
            case 0x5B: // [
                return try parseArray(depth: depth + 1)
            case 0x22: // "
                return .string(try parseString())
            case 0x74: // true
                try consumeLiteral([0x74, 0x72, 0x75, 0x65])
                return .bool(true)
            case 0x66: // false
                try consumeLiteral([0x66, 0x61, 0x6C, 0x73, 0x65])
                return .bool(false)
            case 0x6E: // null
                try consumeLiteral([0x6E, 0x75, 0x6C, 0x6C])
                return .null
            case 0x2D, 0x30...0x39:
                return .number(try parseNumber())
            default:
                throw CanonicalJSONError.invalidJSON("Unexpected byte \(bytes[index]) at offset \(index)")
            }
        }

        private mutating func consumeLiteral(_ expected: [UInt8]) throws {
            guard index + expected.count <= bytes.count else {
                throw CanonicalJSONError.invalidJSON("Truncated literal")
            }
            for offset in 0..<expected.count {
                guard bytes[index + offset] == expected[offset] else {
                    throw CanonicalJSONError.invalidJSON("Invalid literal")
                }
            }
            index += expected.count
        }

        private mutating func parseObject(depth: Int) throws -> Node {
            index += 1 // {
            skipWhitespace()
            if index < bytes.count, bytes[index] == 0x7D {
                index += 1
                return .object([])
            }

            var entries: [(key: String, value: Node)] = []
            var seenKeys = Set<[UInt16]>()

            while true {
                skipWhitespace()
                guard index < bytes.count, bytes[index] == 0x22 else {
                    throw CanonicalJSONError.invalidJSON("Expected string key in object")
                }
                let key = try parseString()
                let utf16Key = Array(key.utf16)
                guard seenKeys.insert(utf16Key).inserted else {
                    throw CanonicalJSONError.duplicateObjectKey(key)
                }

                skipWhitespace()
                guard index < bytes.count, bytes[index] == 0x3A else {
                    throw CanonicalJSONError.invalidJSON("Expected ':' after object key")
                }
                index += 1

                let value = try parseValue(depth: depth)
                entries.append((key: key, value: value))

                skipWhitespace()
                guard index < bytes.count else {
                    throw CanonicalJSONError.invalidJSON("Unterminated object")
                }
                if bytes[index] == 0x7D {
                    index += 1
                    return .object(entries)
                }
                guard bytes[index] == 0x2C else {
                    throw CanonicalJSONError.invalidJSON("Expected ',' or '}' in object")
                }
                index += 1
            }
        }

        private mutating func parseArray(depth: Int) throws -> Node {
            index += 1 // [
            skipWhitespace()
            if index < bytes.count, bytes[index] == 0x5D {
                index += 1
                return .array([])
            }

            var elements: [Node] = []
            while true {
                let element = try parseValue(depth: depth)
                elements.append(element)

                skipWhitespace()
                guard index < bytes.count else {
                    throw CanonicalJSONError.invalidJSON("Unterminated array")
                }
                if bytes[index] == 0x5D {
                    index += 1
                    return .array(elements)
                }
                guard bytes[index] == 0x2C else {
                    throw CanonicalJSONError.invalidJSON("Expected ',' or ']' in array")
                }
                index += 1
            }
        }

        private mutating func parseString() throws -> String {
            index += 1 // opening "
            var out: [UInt8] = []
            while index < bytes.count {
                let b = bytes[index]
                if b == 0x22 { // closing "
                    index += 1
                    return String(decoding: out, as: UTF8.self)
                }
                if b < 0x20 {
                    throw CanonicalJSONError.invalidJSON("Unescaped control character in string")
                }
                if b == 0x5C { // \
                    index += 1
                    guard index < bytes.count else {
                        throw CanonicalJSONError.invalidJSON("Unterminated escape sequence")
                    }
                    let esc = bytes[index]
                    index += 1
                    switch esc {
                    case 0x22: out.append(0x22)
                    case 0x5C: out.append(0x5C)
                    case 0x2F: out.append(0x2F)
                    case 0x62: out.append(0x08)
                    case 0x66: out.append(0x0C)
                    case 0x6E: out.append(0x0A)
                    case 0x72: out.append(0x0D)
                    case 0x74: out.append(0x09)
                    case 0x75:
                        let codeUnit = try parseHexQuad()
                        if (0xD800...0xDBFF).contains(codeUnit) {
                            guard index + 6 <= bytes.count,
                                  bytes[index] == 0x5C,
                                  bytes[index + 1] == 0x75
                            else {
                                throw CanonicalJSONError.loneSurrogate
                            }
                            index += 2
                            let low = try parseHexQuad()
                            guard (0xDC00...0xDFFF).contains(low) else {
                                throw CanonicalJSONError.loneSurrogate
                            }
                            let combined = 0x10000 + ((codeUnit - 0xD800) << 10) + (low - 0xDC00)
                            guard let scalar = UnicodeScalar(combined) else {
                                throw CanonicalJSONError.loneSurrogate
                            }
                            out.append(contentsOf: scalar.utf8)
                        } else if (0xDC00...0xDFFF).contains(codeUnit) {
                            throw CanonicalJSONError.loneSurrogate
                        } else {
                            guard let scalar = UnicodeScalar(codeUnit) else {
                                throw CanonicalJSONError.loneSurrogate
                            }
                            out.append(contentsOf: scalar.utf8)
                        }
                    default:
                        throw CanonicalJSONError.invalidJSON("Invalid escape character")
                    }
                } else {
                    out.append(b)
                    index += 1
                }
            }
            throw CanonicalJSONError.invalidJSON("Unterminated string")
        }

        private mutating func parseHexQuad() throws -> UInt32 {
            guard index + 4 <= bytes.count else {
                throw CanonicalJSONError.invalidJSON("Truncated \\uXXXX escape")
            }
            var value: UInt32 = 0
            for offset in 0..<4 {
                guard let nibble = Self.hexNibble(bytes[index + offset]) else {
                    throw CanonicalJSONError.invalidJSON("Invalid hex digit in \\uXXXX escape")
                }
                value = (value << 4) | UInt32(nibble)
            }
            index += 4
            return value
        }

        private static func hexNibble(_ byte: UInt8) -> UInt8? {
            switch byte {
            case 0x30...0x39: return byte - 0x30
            case 0x41...0x46: return byte - 0x41 + 10
            case 0x61...0x66: return byte - 0x61 + 10
            default: return nil
            }
        }

        private mutating func parseNumber() throws -> Double {
            let start = index
            if bytes[index] == 0x2D { // -
                index += 1
                guard index < bytes.count else {
                    throw CanonicalJSONError.invalidJSON("Bare '-' in number")
                }
            }

            // Tam sayı bölümü: '0' veya ('1'...'9' ardından '0'...'9'*)
            if bytes[index] == 0x30 {
                index += 1
                if index < bytes.count, (0x30...0x39).contains(bytes[index]) {
                    throw CanonicalJSONError.invalidJSON("Leading zero in number")
                }
            } else if (0x31...0x39).contains(bytes[index]) {
                index += 1
                while index < bytes.count, (0x30...0x39).contains(bytes[index]) {
                    index += 1
                }
            } else {
                throw CanonicalJSONError.invalidJSON("Invalid integer part in number")
            }

            // Kesir bölümü: '.' ardından en az bir rakam
            if index < bytes.count, bytes[index] == 0x2E {
                index += 1
                guard index < bytes.count, (0x30...0x39).contains(bytes[index]) else {
                    throw CanonicalJSONError.invalidJSON("Missing digits after decimal point")
                }
                while index < bytes.count, (0x30...0x39).contains(bytes[index]) {
                    index += 1
                }
            }

            // Üs bölümü: ('e' | 'E') ['+' | '-'] rakam+
            if index < bytes.count, bytes[index] == 0x65 || bytes[index] == 0x45 {
                index += 1
                if index < bytes.count, bytes[index] == 0x2B || bytes[index] == 0x2D {
                    index += 1
                }
                guard index < bytes.count, (0x30...0x39).contains(bytes[index]) else {
                    throw CanonicalJSONError.invalidJSON("Missing digits in exponent")
                }
                while index < bytes.count, (0x30...0x39).contains(bytes[index]) {
                    index += 1
                }
            }

            let numberString = String(decoding: bytes[start..<index], as: UTF8.self)
            guard let parsed = Double(numberString), parsed.isFinite else {
                throw CanonicalJSONError.nonFiniteNumber
            }
            return parsed
        }
    }
}

/// CryptoKit tabanlı SHA-256 küçük harf hex yardımcı türleri. (RC-FR-008, RC-FR-073, RC-AC-15)
public enum SHA256Hex {
    private static let hexDigits: [UInt8] = Array("0123456789abcdef".utf8)

    /// Verilen baytların SHA-256 özetini 64 karakterlik küçük harf hex dizgisi olarak döner.
    public static func hash(_ data: Data) -> String {
        let digest = SHA256.hash(data: data)
        var chars: [UInt8] = []
        chars.reserveCapacity(64)
        for byte in digest {
            chars.append(hexDigits[Int(byte >> 4)])
            chars.append(hexDigits[Int(byte & 0x0F)])
        }
        return String(decoding: chars, as: UTF8.self)
    }

    /// Dizginin sözleşme §7.1'e uygun 64 karakterlik küçük harf hex olup olmadığını denetler.
    public static func isValidLowercaseHex(_ string: String) -> Bool {
        let utf8 = string.utf8
        guard utf8.count == 64 else { return false }
        for byte in utf8 {
            let isDigit = (0x30...0x39).contains(byte)
            let isLowerHex = (0x61...0x66).contains(byte)
            if !isDigit && !isLowerHex {
                return false
            }
        }
        return true
    }

    /// Beklenen `expectedHex` küçük harf 64-hex biçimindeyse ve verinin SHA-256 özetiyle birebir eşleşiyorsa `true` döner.
    public static func matches(_ data: Data, expectedHex: String) -> Bool {
        guard isValidLowercaseHex(expectedHex) else { return false }
        return hash(data) == expectedHex
    }
}

extension Data {
    /// Verinin 64 karakterlik küçük harf hex biçiminde SHA-256 özeti.
    public var sha256Hex: String {
        SHA256Hex.hash(self)
    }
}
