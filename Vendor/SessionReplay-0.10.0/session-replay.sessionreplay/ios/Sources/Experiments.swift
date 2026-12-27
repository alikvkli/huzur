import Foundation

/// SPEC-220 §6, as the collector serves it. Only what a device needs to decide on its own.
struct Experiment: Codable {
  struct Rule: Codable {
    let field: String
    var op: String? = nil
    var name: String? = nil
    let values: [String]
    /// For what is behind the visitor (§12.1): in so many days, so many times, or not.
    var days: Int? = nil
    var times: Int? = nil
    var not: Bool? = nil

    func same(_ other: Rule) -> Bool {
      field == other.field && op == other.op && values == other.values
    }
    /// `counts`: how often it happened, by day.
    func met(_ counts: [String: Int], today: Int) -> Bool {
      let count = counts.reduce(0) {
        today - (Int($1.key) ?? 0) < days ?? Experiments.keptDays ? $0 + $1.value : $0
      }
      return (count >= times ?? 1) != (not ?? false)
    }
  }
  /// SPEC-213: what a variant gives a name of the app.
  enum Value: Codable, Equatable {
    case flag(Bool)
    case number(Double)
    case text(String)
    /// Nothing this version knows; it must not cost the visitor the test.
    case unknown

    init(from decoder: Decoder) throws {
      let one = try decoder.singleValueContainer()
      if let value = try? one.decode(Bool.self) {
        self = .flag(value)
      } else if let value = try? one.decode(Double.self) {
        self = .number(value)
      } else if let value = try? one.decode(String.self) {
        self = .text(value)
      } else {
        self = .unknown
      }
    }
    func encode(to encoder: Encoder) throws {
      var one = encoder.singleValueContainer()
      switch self {
      case .flag(let value): try one.encode(value)
      case .number(let value): try one.encode(value)
      case .text(let value): try one.encode(value)
      case .unknown: try one.encodeNil()
      }
    }
  }
  struct Variant: Codable {
    let key: String
    let weight: Int
    var values: [String: Value]? = nil
  }
  let key: String
  let traffic: Int
  let audience: [Rule]
  let variants: [Variant]
  var rollout: String? = nil
  /// Not a test: whoever is shown it is told of, and asked again every time (SPEC-220 §12.3).
  var personal: Bool? = nil
  /// A visitor meets only one of these (§12.2).
  var exclusive: Bool? = nil

  /// Of the tests that share no visitor, the one this visitor belongs to.
  static func owner(_ keys: [String], _ visitor: String) -> String? {
    var own: (key: String, at: Int)?
    for key in keys {
      let at = bucket("\(key):own:\(visitor)")
      if at > own?.at ?? -1 { own = (key, at) }
    }
    return own?.key
  }

  private static func fnv1a(_ text: String) -> UInt32 {
    text.utf8.reduce(0x811c_9dc5) { ($0 ^ UInt32($1)) &* 0x0100_0193 }
  }
  /// 0…9999. Hashed twice: once leaves the groups of two experiments alike.
  static func bucket(_ text: String) -> Int { Int(fnv1a(String(fnv1a(text))) % 10_000) }

  /// The same visitor gets the same answer on every device that can count (SPEC-220 §5).
  func assign(_ visitor: String) -> String? {
    guard Self.bucket("\(key):in:\(visitor)") < traffic * 100 else { return nil }
    let at = Self.bucket("\(key):\(visitor)")
    var upTo = 0
    return variants.first {
      upTo += $0.weight * 100
      return at < upTo
    }?.key
  }

  /// Digits as they are, so that no number is too long: `[2, 4, 1]` for `2.4.1-beta+7`.
  private static func parts(_ version: String) -> [String]? {
    let numbers = version.prefix { $0 != "-" && $0 != "+" }
      .split(separator: ".", omittingEmptySubsequences: false)
    guard numbers.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { 48...57 ~= $0 } }) else {
      return nil
    }
    return numbers.map { String($0.drop { $0 == "0" }) }
  }

  /// AC-213-24: the app's version or build number against one of the audience.
  static func compares(_ mine: String?, _ op: String?, _ asked: String, build: Bool) -> Bool {
    guard let mine, let a = parts(mine), let b = parts(asked),
      !build || [mine, asked].allSatisfy({ $0.utf8.allSatisfy { 48...57 ~= $0 } })
    else { return false }
    var order = 0
    for i in 0..<max(a.count, b.count) where order == 0 {
      let (x, y) = (i < a.count ? a[i] : "", i < b.count ? b[i] : "")
      if x != y { order = (x.count, x) < (y.count, y) ? -1 : 1 }
    }
    switch op {
    case "exact": return order == 0
    case "atLeast": return order >= 0
    case "atMost": return order <= 0
    default: return false
    }
  }

  static func matches(_ path: String, op: String?, pattern: String) -> Bool {
    func bare(_ p: String) -> String { p.hasSuffix("/") ? String(p.dropLast()) : p }
    switch op {
    case "prefix": return path.hasPrefix(pattern)
    case "exact": return bare(path) == bare(pattern)
    case "wildcard":
      let parts = pattern.dropFirst().split(separator: "/", omittingEmptySubsequences: false).map {
        $0 == "**"
          ? "(?:/[^/]+)*"
          : $0 == "*" ? "/[^/]+" : "/" + NSRegularExpression.escapedPattern(for: String($0))
      }
      return path.range(of: "^" + parts.joined() + "/?$", options: .regularExpression) != nil
    default: return false
    }
  }
}

/// Which variants this installation sees, and what the recording is told about it.
@MainActor final class Experiments {
  struct Visitor: Codable {
    let id: String
    /// The run of the app that made the id.
    let first: String
    /// Experiments met so far.
    var seen: [String: String]
  }
  /// Kept on the device: the visitor, and the last list for when the collector cannot be reached.
  struct Saved: Codable {
    var visitor: Visitor?
    var list: [Experiment]?
    var past: [Watched]?
    /// The session that was last counted as a visit.
    var visit: String?
  }
  /// SPEC-220 §12.1: what a test asks about, a number for each day, on this device only.
  struct Watched: Codable {
    let rule: Experiment.Rule
    var days: [String: Int] = [:]
  }
  struct Place {
    var platform = "ios"
    let device: String
    let language: String
    let path: String
    var release: String? = nil
    var build: String? = nil
  }

  static let lifetime: TimeInterval = 600
  nonisolated static let keptDays = 90
  private static let mostEarly = 50
  private let run = UUID().uuidString
  private let load: () -> Data?
  private let save: (Data) -> Bool
  /// Set by the recorder: where the visitor is, and the way into the recording.
  var place: () -> Place? = { nil }
  var session: () -> String? = { nil }
  var emit: ([String: Any]) -> Bool = { _ in false }
  var refresh: () -> Void = {}
  var clock: () -> Date = { Date() }

  private var list: [Experiment] = []
  private var fetchedAt = Date.distantFuture
  private var settled = false
  private var waiting: [() -> Void] = []
  private var forced: [String: String] = [:]
  private var sent = Set<String>()
  private var forSession: String?
  private var begun = false
  private var lastViewed: String?
  /// What happened before the first answer said what to remember.
  private var early: [(String, String)] = []

  init(load: @escaping () -> Data?, save: @escaping (Data) -> Bool) {
    self.load = load
    self.save = save
  }

  /// `nil`: the collector could not be reached, so a visitor keeps the variant they have.
  func update(_ fresh: [Experiment]?, watch: [Experiment.Rule] = []) {
    fetchedAt = clock()
    var saved = read()
    if fresh != nil, !watch.isEmpty || saved.past != nil {
      saved.past =
        watch.isEmpty
        ? nil
        : watch.map { rule in
          Watched(rule: rule, days: saved.past?.first { $0.rule.same(rule) }?.days ?? [:])
        }
      if watch.isEmpty { saved.visit = nil }
      write(saved)
    }
    list = fresh ?? (settled ? list : saved.list ?? [])
    if fresh != nil, saved.list != nil || !list.isEmpty {
      saved.list = list
      write(saved)
    }
    settled = true
    early.forEach { note($0.0, $0.1) }
    early = []
    if let path = place()?.path { viewed(path) }
    open()
    let callbacks = waiting
    waiting = []
    callbacks.forEach { $0() }
  }

  func clear() {
    list = []
    settled = false
    begun = false
    early = []
    lastViewed = nil
    fetchedAt = .distantFuture
  }

  /// From here on, with the visitor's consent, what the tests ask about is remembered.
  func begin() { begun = true }

  func viewed(_ path: String) {
    guard begun, path != lastViewed else { return }
    lastViewed = path
    note("viewed", path)
  }

  func did(_ event: String) { note("did", event) }

  private var today: Int { Int(clock().timeIntervalSince1970 / 86_400) }

  private func note(_ field: String, _ what: String) {
    guard begun else { return }
    guard settled else {
      if early.count < Self.mostEarly { early.append((field, what)) }
      return
    }
    var saved = read()
    guard var past = saved.past, field != "visits" || saved.visit != what else { return }
    let day = today
    var found = false
    for i in past.indices where past[i].rule.field == field {
      let rule = past[i].rule
      guard
        field == "visits"
          || rule.values.contains(where: {
            field == "did" ? $0 == what : Experiment.matches(what, op: rule.op, pattern: $0)
          })
      else { continue }
      found = true
      past[i].days[String(day), default: 0] += 1
      past[i].days = past[i].days.filter { day - (Int($0.key) ?? 0) < Self.keptDays }
    }
    guard found else { return }
    saved.past = past
    if field == "visits" { saved.visit = what }
    write(saved)
  }

  /// Whoever met one of the exclusive tests stays there; the others are shared out.
  private func free(_ e: Experiment, _ who: Visitor) -> Bool {
    guard e.exclusive == true, e.rollout == nil, who.seen[e.key] == nil else { return true }
    let rivals = list.filter { $0.exclusive == true && $0.rollout == nil }.map(\.key)
    return !rivals.contains { who.seen[$0] != nil } && Experiment.owner(rivals, who.id) == e.key
  }

  func whenReady(_ callback: @escaping () -> Void) {
    if settled { callback() } else { waiting.append(callback) }
  }

  func force(_ experiment: String, _ variant: String?) { forced[experiment] = variant }

  private func renew() {
    guard clock().timeIntervalSince(fetchedAt) > Self.lifetime else { return }
    fetchedAt = clock()
    refresh()
  }

  /// AC-213-23: the first test that knows the name, and that the visitor is in, answers.
  func value(_ name: String) -> Experiment.Value? {
    // Also while no test knows the name: the next one may.
    renew()
    for e in list where e.variants.contains(where: { $0.values?[name] != nil }) {
      if let mine = variant(e.key) {
        return e.variants.first { $0.key == mine }?.values?[name]
      }
    }
    return nil
  }

  func variant(_ key: String) -> String? {
    renew()
    if let variant = forced[key] { return variant }
    guard let e = list.first(where: { $0.key == key }), let place = place(),
      var who = visitor(), meets(e, who, place), free(e, who)
    else { return nil }
    if let rollout = e.rollout {
      if e.personal == true {
        tell(key, ["experiment": key, "variant": rollout, "visitor": who.id])
      }
      return rollout
    }
    guard let variant = e.assign(who.id) else { return nil }
    if who.seen[key] != variant {
      who.seen[key] = variant
      var saved = read()
      saved.visitor = who
      write(saved)
    }
    tell(key, ["experiment": key, "variant": variant, "visitor": who.id])
    return variant
  }

  /// Once in every session, so that a goal reached days later still finds its variant.
  func open() {
    if settled { note("visits", session() ?? run) }
    guard list.contains(where: { $0.rollout == nil }), let who = read().visitor else { return }
    for e in list where e.rollout == nil {
      guard let variant = who.seen[e.key], !has(e.key) else { continue }
      tell(
        "~" + e.key,
        ["experiment": e.key, "variant": variant, "visitor": who.id, "seen": true])
    }
  }

  private func has(_ mark: String) -> Bool { forSession == session() && sent.contains(mark) }

  private func tell(_ mark: String, _ props: [String: Any]) {
    guard let now = session() else { return }
    if forSession != now {
      forSession = now
      sent = []
    }
    if !sent.contains(mark), emit(props) { sent.insert(mark) }
  }

  func meets(_ e: Experiment, _ who: Visitor, _ at: Place) -> Bool {
    e.audience.allSatisfy { rule in
      if rule.field == "path" {
        return rule.values.contains { Experiment.matches(at.path, op: rule.op, pattern: $0) }
      }
      if rule.field == "release" || rule.field == "build" {
        let build = rule.field == "build"
        return at.platform != "web"
          && rule.values.contains {
            Experiment.compares(build ? at.build : at.release, rule.op, $0, build: build)
          }
      }
      let past = ["viewed", "did", "visits"].contains(rule.field)
      guard past || ["device", "visitor", "language", "platform"].contains(rule.field) else {
        return false
      }
      if who.seen[e.key] != nil { return true }
      if past {
        let days = read().past?.first { $0.rule.same(rule) }?.days ?? [:]
        return rule.met(days, today: today)
      }
      switch rule.field {
      case "device": return rule.values.contains(at.device)
      case "language": return rule.values.contains(at.language)
      case "visitor": return rule.values.contains(who.first == run ? "new" : "returning")
      default:
        return rule.values.contains(at.platform)
          || at.platform != "web" && rule.values.contains("app")
      }
    }
  }

  /// Whether the open screen and this visitor are covered (SPEC-227 §2.1); asked anew every time.
  func fits(_ audience: [Experiment.Rule]?) -> Bool {
    guard let audience else { return true }
    guard let place = place(), let who = visitor() else { return false }
    return meets(Experiment(key: "", traffic: 0, audience: audience, variants: []), who, place)
  }

  /// Without a test nobody needs an identity, so it is made with the first one asked about.
  private func visitor() -> Visitor? {
    var saved = read()
    if let who = saved.visitor { return who }
    let fresh = Visitor(
      id: UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased(), first: run,
      seen: [:])
    saved.visitor = fresh
    // Somebody who changes with every start would see the variants change too.
    return write(saved) ? fresh : nil
  }

  private func read() -> Saved {
    load().flatMap { try? JSONDecoder().decode(Saved.self, from: $0) } ?? Saved()
  }
  @discardableResult private func write(_ saved: Saved) -> Bool {
    (try? JSONEncoder().encode(saved)).map(save) ?? false
  }

  /// A file of the app, left out of backups: a restored one would make two phones one visitor.
  static func onDisk() -> Experiments {
    let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
      .first?.appendingPathComponent("SessionReplay", isDirectory: true)
    let file = folder?.appendingPathComponent("experiments.json")
    return Experiments(
      load: { file.flatMap { try? Data(contentsOf: $0) } },
      save: { data in
        guard var folder, let file else { return false }
        do {
          try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
          var values = URLResourceValues()
          values.isExcludedFromBackup = true
          try folder.setResourceValues(values)
          try data.write(to: file, options: .atomic)
          return true
        } catch { return false }
      })
  }
}
