import Foundation

/// The recorded content of one request; nil parts were not recorded.
struct NetworkExchange {
  var url: String?
  var reqHeaders: [String: String]?
  var resHeaders: [String: String]?
  var reqBody: String?
  var resBody: String?
}

/// What the project allows to be recorded of a request besides its summary, and the on-device
/// scrubbing it goes through (AC-213-13). Follows the web SDK's rules: SPEC-201 §3.3 and §3.6.
struct NetworkContent: Decodable, Sendable {
  static let redacted = "[redacted]"
  static let limit = 16 * 1024
  /// Nothing the server did not send is allowed.
  static let none = NetworkContent(network: true, bodies: false, headers: [], urls: [], keys: [])

  let network, bodies: Bool
  let headerNames, urls, keys: [String]

  private static let allowedHeaders: Set<String> = [
    "content-type", "content-length", "content-encoding", "cache-control", "age", "etag",
    "x-request-id", "x-correlation-id", "traceparent", "server-timing", "retry-after",
  ]
  private enum Key: String, CodingKey { case network, bodies, headers, bodyUrls, redactKeys }

  init(network: Bool, bodies: Bool, headers: [String], urls: [String], keys: [String]) {
    self.network = network
    self.bodies = bodies
    headerNames = Array(headers.filter(Self.allowedHeaders.contains).prefix(10))
    self.urls = urls
    self.keys = keys.filter { !$0.isEmpty }.map { $0.lowercased() }
  }

  init(from decoder: Decoder) throws {
    let box = try decoder.container(keyedBy: Key.self)
    let urls = try? box.decode([String].self, forKey: .bodyUrls)
    self.init(
      network: (try? box.decode(Bool.self, forKey: .network)) ?? true,
      bodies: urls != nil && (try? box.decode(Bool.self, forKey: .bodies)) == true,
      headers: (try? box.decode([String].self, forKey: .headers)) ?? [],
      urls: urls ?? [],
      keys: (try? box.decode([String].self, forKey: .redactKeys)) ?? [])
  }

  var any: Bool { bodies || !headerNames.isEmpty }

  static func origin(_ url: URL) -> String? {
    guard let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
      let host = url.host, !host.isEmpty
    else { return nil }
    var parts = URLComponents()
    parts.scheme = scheme
    parts.host = host
    parts.port = url.port
    return parts.string
  }

  private static func path(_ url: URL) -> String {
    URLComponents(url: url, resolvingAgainstBaseURL: true)?.percentEncodedPath ?? ""
  }

  /// An empty address list means every HTTPS request.
  func allows(_ url: URL?) -> Bool {
    guard bodies, let url, let origin = Self.origin(url), origin.hasPrefix("https://") else {
      return false
    }
    let path = Self.path(url)
    return urls.isEmpty || urls.contains { Self.matches($0, origin, path) }
  }

  private static func matches(_ pattern: String, _ origin: String, _ path: String) -> Bool {
    if pattern.contains("?") || pattern.contains("#") { return false }
    func split(_ text: String) -> [Substring] {
      (text.hasSuffix("/") ? text.dropLast() : text[...])
        .split(separator: "/", omittingEmptySubsequences: false)
    }
    let target = split(origin + path)
    var at: Set<Int> = [0]
    for part in split(pattern) {
      var next: Set<Int> = []
      for i in at {
        if part == "**", i >= 3 {
          next.formUnion(i...target.count)
        } else if i < target.count,
          part == target[i] || (part == "*" && i >= 3 && !target[i].isEmpty)
        {
          next.insert(i + 1)
        }
      }
      at = next
    }
    return pattern.hasSuffix("/")
      ? at.contains { $0 < target.count || path.hasSuffix("/") } : at.contains(target.count)
  }

  func headers(_ read: (String) -> String?) -> [String: String]? {
    guard !headerNames.isEmpty else { return nil }
    var out: [String: String] = [:]
    for name in headerNames { if let value = read(name) { out[name] = text(value) } }
    return out
  }

  /// The address with every personal value in its path replaced, no query.
  static func address(_ url: URL) -> String? {
    guard let origin = origin(url) else { return nil }
    let parts = path(url).components(separatedBy: "/").map { part -> String in
      guard let decoded = part.removingPercentEncoding else { return redacted }
      let clean = values(decoded)
      return clean == decoded
        ? part
        : clean.replacingOccurrences(of: "[\\s?#/]", with: "-", options: .regularExpression)
    }
    return origin + parts.joined(separator: "/")
  }

  private static func json(_ type: String) -> Bool {
    type.range(
      of: "^application/json(\\s*;|$)", options: [.regularExpression, .caseInsensitive]) != nil
  }

  static func readable(_ type: String?) -> Bool {
    guard let type = type?.lowercased() else { return false }
    return json(type) || (type.hasPrefix("text/") && !type.hasPrefix("text/event-stream"))
  }

  /// At most `limit` scrubbed bytes.
  func body(_ raw: Data, _ type: String?) -> String? {
    guard let type, Self.readable(type) else { return nil }
    let tooLong = raw.count > Self.limit
    if !Self.json(type) {
      var value = String(decoding: raw.prefix(Self.limit), as: UTF8.self)
      // An incomplete last word could evade the patterns.
      if tooLong {
        value = value.replacingOccurrences(of: "\\S*$", with: "", options: .regularExpression)
      }
      let clean = text(value)
      return clean.utf8.count <= Self.limit
        ? clean : String(decoding: clean.utf8.prefix(Self.limit), as: UTF8.self)
    }
    // Half a document cannot be searched for the fields to hide.
    if tooLong { return Self.redacted }
    if raw.isEmpty { return "" }
    guard let value = try? JSONSerialization.jsonObject(with: raw, options: .fragmentsAllowed),
      let out = try? JSONSerialization.data(
        withJSONObject: clean(value), options: [.fragmentsAllowed, .withoutEscapingSlashes]),
      out.count <= Self.limit
    else { return Self.redacted }
    return String(decoding: out, as: UTF8.self)
  }

  private func clean(_ value: Any) -> Any {
    switch value {
    case let value as String: return text(value)
    case let value as NSNumber:
      if CFGetTypeID(value) == CFBooleanGetTypeID() { return value }
      let raw = value.stringValue
      let clean = Self.values(raw)
      return clean == raw ? value : clean
    case let value as [Any]: return value.map(clean)
    case let value as [String: Any]:
      var out: [String: Any] = [:]
      for (key, item) in value { out[Self.values(key)] = denied(key) ? Self.redacted : clean(item) }
      return out
    default: return value
    }
  }

  private func denied(_ key: String) -> Bool {
    let lower = key.lowercased()
    return Self.denied.firstMatch(in: key, range: NSRange(key.startIndex..., in: key)) != nil
      || keys.contains { lower.contains($0) }
  }

  func text(_ raw: String) -> String {
    let urls = Self.replace(Self.query, in: Self.replace(Self.userinfo, in: raw) { $0[1] }) {
      $0[1]
    }
    return Self.replace(Self.pair, in: Self.values(urls)) {
      denied($0[1]) ? $0[1] + $0[2] + Self.redacted : $0[0]
    }
  }

  static func values(_ raw: String) -> String {
    var text = raw
    for (pattern, mark) in [(bearer, "bearer"), (jwt, "jwt"), (email, "email"), (iban, "iban")] {
      text = replace(pattern, in: text) { _ in "[redacted:\(mark)]" }
    }
    text = replace(ipv6, in: text) {
      // "12:34:56" is a time; a real address has "::" or more groups.
      let hit = $0[0]
      return hit.hasPrefix("[") || hit.contains("::")
        || hit.components(separatedBy: ":").count > 3 ? "[redacted:ip]" : hit
    }
    text = replace(ipv4, in: text) { _ in "[redacted:ip]" }
    text = replace(phone, in: text) { _ in "[redacted:phone]" }
    return replace(digits, in: text) {
      let hit = $0[0]
      if tckn(hit) { return "[redacted:tckn]" }
      return luhn(hit.filter(\.isNumber)) ? "[redacted:card]" : hit
    }
  }

  private static func replace(
    _ pattern: NSRegularExpression, in text: String, with replacement: ([String]) -> String
  ) -> String {
    let source = text as NSString
    var out = ""
    var end = 0
    for match in pattern.matches(in: text, range: NSRange(location: 0, length: source.length)) {
      out += source.substring(with: NSRange(location: end, length: match.range.location - end))
      out += replacement(
        (0..<match.numberOfRanges).map {
          let range = match.range(at: $0)
          return range.location == NSNotFound ? "" : source.substring(with: range)
        })
      end = match.range.location + match.range.length
    }
    return end == 0 ? text : out + source.substring(from: end)
  }

  /// AC-213-15: an e-mail address, a phone, card, IBAN or national ID number shown on the screen.
  static func personal(_ raw: String) -> Bool {
    let digitCount = raw.utf8.reduce(0) { $0 + ((48...57).contains($1) ? 1 : 0) }
    let at = raw.utf8.contains(64)
    guard at || digitCount >= 8 else { return false }
    // Typographic spaces and dashes keep a number on one line.
    let text = raw.replacingOccurrences(of: "\\s", with: " ", options: .regularExpression)
      .replacingOccurrences(
        of: "[\u{2010}-\u{2013}]", with: "-", options: .regularExpression)
    let whole = NSRange(location: 0, length: (text as NSString).length)
    func found(_ pattern: NSRegularExpression) -> Bool {
      pattern.firstMatch(in: text, range: whole) != nil
    }
    // "web@1.4.0" is a version: the last part of an address begins with a letter.
    if at,
      email.matches(in: text, range: whole).contains(where: {
        (text as NSString).substring(with: $0.range)
          .range(of: #"\.[A-Za-z][\w-]*$"#, options: .regularExpression) != nil
      })
    {
      return true
    }
    guard digitCount >= 8 else { return false }
    if found(iban) || found(phone) || found(screenPhone) { return true }
    return digits.matches(in: text, range: whole).contains {
      let hit = (text as NSString).substring(with: $0.range)
      return tckn(hit) || luhn(hit.filter(\.isNumber))
    }
  }

  /// Written text with everything `personal` finds behind stars, one for each character.
  static func covered(_ raw: String) -> String {
    guard personal(raw) else { return raw }
    var text = raw.replacingOccurrences(
      of: "[\\t \u{00A0}\u{2000}-\u{200A}\u{202F}]", with: " ", options: .regularExpression
    ).replacingOccurrences(of: "[\u{2010}-\u{2013}]", with: "-", options: .regularExpression)
    let stars = { (hit: [String]) in String(repeating: "*", count: hit[0].count) }
    text = replace(email, in: text) {
      $0[0].range(of: #"\.[A-Za-z][\w-]*$"#, options: .regularExpression) != nil ? stars($0) : $0[0]
    }
    for pattern in [iban, phone, screenPhone] { text = replace(pattern, in: text, with: stars) }
    return replace(digits, in: text) {
      tckn($0[0]) || luhn($0[0].filter(\.isNumber)) ? stars($0) : $0[0]
    }
  }

  private static func tckn(_ value: String) -> Bool {
    let d = value.compactMap(\.wholeNumberValue)
    guard d.count == 11, value.count == 11, d[0] != 0 else { return false }
    let odd = d[0] + d[2] + d[4] + d[6] + d[8]
    let even = d[1] + d[3] + d[5] + d[7]
    return ((7 * odd - even) % 10 + 10) % 10 == d[9] && (odd + even + d[9]) % 10 == d[10]
  }

  private static func luhn(_ value: String) -> Bool {
    guard (13...19).contains(value.count) else { return false }
    var sum = 0
    for (i, digit) in value.reversed().compactMap(\.wholeNumberValue).enumerated() {
      let n = i % 2 == 1 ? digit * 2 : digit
      sum += n > 9 ? n - 9 : n
    }
    return sum % 10 == 0
  }

  private static func regex(_ pattern: String, _ options: NSRegularExpression.Options = [])
    -> NSRegularExpression
  {
    // Constant patterns, covered by the tests.
    try! NSRegularExpression(pattern: pattern, options: options)
  }
  private static let denied = regex(
    #"password|passwd|pass|pwd|secret|token|auth|cookie|session|card|cvv|cvc|iban|tckn|tc_kimlik|identity|ssn|email|e_posta|phone|telefon|gsm|address|adres|birth|dogum|user.?id|(^|[_-])ip([_-]|$)"#,
    .caseInsensitive)
  private static let bearer = regex(#"\bBearer[ \t]+[^\s"'<>;,]+"#, .caseInsensitive)
  private static let jwt = regex(#"\beyJ[\w-]*\.[\w-]+\.[\w-]+\b"#)
  private static let email = regex(
    #"(?<![\w.!#$%&'*+/=?^`{|}~-])[\w.!#$%&'*+/=?^`{|}~-]+@[\w-]+(?:\.[\w-]+)+"#)
  private static let iban = regex(#"\bTR(?:[ -]?\d){24}(?![ -]?\d)"#, .caseInsensitive)
  private static let ipv6 = regex(
    #"\[[\da-f:.]*:[\da-f:.]+\]|(?<![\w:])(?:[\da-f]{0,4}:){2,}(?:\d{1,3}(?:\.\d{1,3}){3}|[\da-f]{0,4})(?![\w:])"#,
    .caseInsensitive)
  private static let ipv4 = regex(#"\b\d{1,3}(?:\.\d{1,3}){3}\b"#)
  private static let phone = regex(
    #"(?<![\d+])(?:\+?90[ -]?|0)?5\d{2}[ -]?\d{3}[ -]?\d{2}[ -]?\d{2}(?!\d)"#)
  private static let digits = regex(#"(?<!\d)\d{11,}(?!\d)|\b\d{1,6}(?:[ -]\d{2,6}){2,6}\b"#)
  /// On a screen any country's number, not only a Turkish mobile one.
  private static let screenPhone = regex(
    #"(?<![\w+])\+[1-9](?:[ ()-]{0,2}\d){7,13}(?!\d)"#
      + #"|(?<![\d.,])(?:0 ?\(?[2-5]\d{2}\)?[ .-]?|\(0?[2-5]\d{2}\)[ .-]?|[2-5]\d{2}[ .-])\d{3}[ .-]?\d{2}[ .-]?\d{2}(?!\d)"#)
  private static let userinfo = regex(#"(https?://)[^\s/"'<>@]+@"#, .caseInsensitive)
  private static let query = regex(
    #"((?:https?://|(?<![\w/])/)[^\s"'<>?)]*)\?[^\s"'<>)]*"#, .caseInsensitive)
  private static let pair = regex(
    #"\b([\w-]+)(["']?\s*[:=]\s*)("[^"]*"|'[^']*'|[^\s"',;}<>]+)"#)
}
