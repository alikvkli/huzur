import XCTest

@testable import SessionReplay

@MainActor final class ExperimentsTests: XCTestCase {
  private var disk: Data?
  private var told: [[String: Any]] = []
  private var session = "s1"
  private var recording = true
  private var path = "/odeme"
  private var now = Date(timeIntervalSince1970: 0)

  private func experiments() -> Experiments {
    let made = Experiments(
      load: { self.disk },
      save: {
        self.disk = $0
        return true
      })
    made.place = { .init(device: "mobile", language: "tr", path: self.path) }
    made.session = { self.session }
    made.emit = {
      if self.recording { self.told.append($0) }
      return self.recording
    }
    made.clock = { self.now }
    return made
  }
  private func test(_ key: String = "button", rollout: String? = nil) -> Experiment {
    Experiment(
      key: key, traffic: 100, audience: [],
      variants: [.init(key: "control", weight: 50), .init(key: "b", weight: 50)], rollout: rollout)
  }
  private func fixture<T: Decodable>(_ name: String, _ type: T.Type) throws -> T {
    let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent("docs/specs/fixtures/\(name).json")
    guard let data = try? Data(contentsOf: file) else { throw XCTSkip("Only in the repository") }
    return try JSONDecoder().decode(type, from: data)
  }

  func testAC220_04SharedVectors() throws {
    struct File: Decodable {
      struct Bucket: Decodable { let text: String, bucket: Int }
      struct Seen: Decodable { let visitor: String, variant: String? }
      struct Assignment: Decodable {
        let key: String, traffic: Int, variants: [Experiment.Variant], visitors: [Seen]
      }
      let buckets: [Bucket], assignments: [Assignment]
    }
    let file = try fixture("experiment-buckets", File.self)
    for b in file.buckets { XCTAssertEqual(Experiment.bucket(b.text), b.bucket, b.text) }
    for a in file.assignments {
      let e = Experiment(key: a.key, traffic: a.traffic, audience: [], variants: a.variants)
      for v in a.visitors { XCTAssertEqual(e.assign(v.visitor), v.variant) }
    }
  }

  func testAC220_23AudienceCases() throws {
    struct File: Decodable {
      struct At: Decodable { let platform, device, language, visitor, path: String }
      struct Case: Decodable {
        let why: String, audience: [Experiment.Rule], at: At, seen: Bool, match: Bool
      }
      let cases: [Case]
    }
    let cases = try fixture("experiment-audience", File.self).cases.filter {
      $0.at.platform != "web" || $0.audience.allSatisfy { $0.field != "query" }
    }
    XCTAssertGreaterThan(cases.count, 25)
    let all = experiments()
    all.update([test()])
    _ = all.variant("button")
    let run = try JSONDecoder().decode(Experiments.Saved.self, from: XCTUnwrap(disk)).visitor!.first
    for c in cases {
      let e = Experiment(key: "k", traffic: 100, audience: c.audience, variants: [])
      let who = Experiments.Visitor(
        id: "x", first: c.at.visitor == "new" ? run : "earlier", seen: c.seen ? ["k": "b"] : [:])
      let at = Experiments.Place(
        platform: c.at.platform, device: c.at.device, language: c.at.language, path: c.at.path)
      XCTAssertEqual(all.meets(e, who, at), c.match, c.why)
    }
  }

  func testAC220_23CountedOnceAndAgainInTheNextSession() throws {
    let first = experiments()
    XCTAssertNil(first.variant("button"))
    XCTAssertNil(disk, "Nobody has an id before there is a test")
    var ready = 0
    first.whenReady { ready += 1 }
    first.update([test()])
    first.whenReady { ready += 1 }
    XCTAssertEqual(ready, 2)
    XCTAssertNil(first.variant("other"))
    // Not recorded yet: shown, and told as soon as there is a recording.
    recording = false
    let variant = try XCTUnwrap(first.variant("button"))
    recording = true
    XCTAssertEqual(first.variant("button"), variant)
    XCTAssertEqual(first.variant("button"), variant)
    XCTAssertEqual(told.count, 1)
    XCTAssertEqual(told[0]["experiment"] as? String, "button")
    XCTAssertNotNil(
      (told[0]["visitor"] as? String)?.range(of: "^[a-f0-9]{32}$", options: .regularExpression))

    session = "s2"
    let next = experiments()
    next.update([test()])
    XCTAssertEqual(told.count, 2)
    XCTAssertEqual(told[1]["seen"] as? Bool, true)
    XCTAssertEqual(told[1]["visitor"] as? String, told[0]["visitor"] as? String)
    XCTAssertEqual(next.variant("button"), variant)
    XCTAssertEqual(told.count, 3)

    session = "s3"
    next.update([test(rollout: "b")])
    XCTAssertEqual(next.variant("button"), "b")
    next.force("draft", "c")
    XCTAssertEqual(next.variant("draft"), "c")
    next.force("draft", nil)
    XCTAssertNil(next.variant("draft"))
    XCTAssertEqual(told.count, 3)
  }

  func testAC220_48PersonalizationIsToldOfOncePerSession() {
    var greeting = test(rollout: "b")
    greeting.personal = true
    session = "s1"
    let first = experiments()
    first.update([greeting])
    XCTAssertEqual(told.count, 0)
    XCTAssertEqual(first.variant("button"), "b")
    XCTAssertEqual(first.variant("button"), "b")
    XCTAssertEqual(told.count, 1)
    XCTAssertEqual(told[0]["variant"] as? String, "b")
    XCTAssertEqual((told[0]["visitor"] as? String)?.count, 32)
    session = "s2"
    let next = experiments()
    next.update([greeting])
    // Nobody is bound to it: it is told of again only when shown again.
    XCTAssertEqual(told.count, 1)
    XCTAssertEqual(next.variant("button"), "b")
    XCTAssertEqual(told.count, 2)
    XCTAssertNil(told[1]["seen"])
  }

  func testAC220_23UnreachableCollectorAndBrokenDisk() {
    experiments().update([test(rollout: "b")])
    let offline = experiments()
    offline.update(nil)
    XCTAssertEqual(offline.variant("button"), "b")
    var asked = 0
    offline.refresh = { asked += 1 }
    now += 601
    XCTAssertEqual(offline.variant("button"), "b")
    _ = offline.variant("button")
    XCTAssertEqual(asked, 1)
    offline.update([])
    XCTAssertNil(offline.variant("button"))
    offline.clear()
    XCTAssertNil(offline.variant("button"))

    let broken = Experiments(load: { Data("no".utf8) }, save: { _ in false })
    broken.place = { .init(device: "mobile", language: "tr", path: "/") }
    broken.update([test()])
    XCTAssertNil(broken.variant("button"))
  }

  func testAC220_23AnUnreadableTestIsLeftOut() throws {
    let json = """
      {"enabled":true,"sampleRate":1,"experiments":[{"key":1},{"key":"a","traffic":100,"audience":[],
      "variants":[{"key":"control","weight":50},{"key":"b","weight":50,"changes":[{"selector":"a"}]}]}]}
      """
    let config = try JSONDecoder().decode(Configuration.self, from: Data(json.utf8))
    XCTAssertEqual(config.tests.map(\.key), ["a"])
    let odd = try JSONDecoder().decode(
      Configuration.self, from: Data(#"{"enabled":true,"sampleRate":1,"experiments":7}"#.utf8))
    XCTAssertTrue(odd.tests.isEmpty)
  }

  func testAC220_23TheFileIsKept() {
    let one = Experiments.onDisk()
    one.place = { .init(device: "mobile", language: "tr", path: "/") }
    one.update([test("disk-test")])
    let variant = one.variant("disk-test")
    XCTAssertNotNil(variant)
    let two = Experiments.onDisk()
    two.place = one.place
    two.update(nil)
    XCTAssertEqual(two.variant("disk-test"), variant)
    two.update([])
  }

  private struct Values: Decodable {
    struct Case: Decodable {
      let why, name, type: String
      let fallback, value: Experiment.Value
      let counted: [String]
      let experiments: [Experiment]
    }
    struct Version: Decodable {
      let why, platform: String
      let release, build: String?
      let rule: Experiment.Rule
      let match: Bool
    }
    let visitor: String
    let values: [Case], versions: [Version]
  }

  func testAC213_24VersionAndBuildCases() throws {
    let cases = try fixture("experiment-values", Values.self).versions
    XCTAssertGreaterThan(cases.count, 20)
    let all = experiments()
    for c in cases {
      let e = Experiment(key: "k", traffic: 100, audience: [c.rule], variants: [])
      let at = Experiments.Place(
        platform: c.platform, device: "mobile", language: "tr", path: "/", release: c.release,
        build: c.build)
      for seen in [[:], ["k": "b"]] {
        XCTAssertEqual(
          all.meets(e, .init(id: "x", first: "earlier", seen: seen), at), c.match, c.why)
      }
    }
  }

  func testAC213_23ValueCases() throws {
    let file = try fixture("experiment-values", Values.self)
    XCTAssertGreaterThan(file.values.count, 15)
    for c in file.values {
      told = []
      var saved = Experiments.Saved()
      saved.visitor = .init(id: file.visitor, first: "x", seen: [:])
      disk = try JSONEncoder().encode(saved)
      let all = experiments()
      all.place = {
        .init(device: "mobile", language: "tr", path: "/odeme", release: "2.4.1", build: "318")
      }
      all.update(c.experiments)
      let found = all.value(c.name)
      let value: Experiment.Value
      switch (c.type, c.fallback) {
      case ("text", .text(let fallback)): value = .text(SessionReplay.typed(found, fallback))
      case ("flag", .flag(let fallback)): value = .flag(SessionReplay.typed(found, fallback))
      case ("int", .number(let fallback)):
        value = .number(Double(SessionReplay.typed(found, Int(fallback))))
      case (_, .number(let fallback)): value = .number(SessionReplay.typed(found, fallback))
      default: return XCTFail(c.why)
      }
      XCTAssertEqual(value, c.value, c.why)
      XCTAssertEqual(told.map { $0["experiment"] as? String }, c.counted, c.why)
    }
  }

  func testAC213_23AValueInTimeAndFromTheDisk() throws {
    let json = #"[{"key":"button","traffic":100,"audience":[],"variants":[{"key":"control","weight":100},{"key":"b","weight":0,"values":{"pay_text":"Al","gap":8,"odd":[1]}}]}]"#
    let list = try JSONDecoder().decode([Experiment].self, from: Data(json.utf8))
    let all = experiments()
    XCTAssertNil(all.value("pay_text"))
    all.update(list)
    XCTAssertNil(all.value("pay_text"), "The control has none")
    XCTAssertEqual(told.count, 1)
    var asked = 0
    all.refresh = { asked += 1 }
    now += 601
    XCTAssertNil(all.value("nobody_asks"))
    XCTAssertEqual(asked, 1, "A name no test knows yet asks again too")
    let offline = experiments()
    offline.update(nil)
    offline.force("button", "b")
    XCTAssertEqual(offline.value("pay_text"), .text("Al"))
    XCTAssertEqual(offline.value("gap"), .number(8))
    XCTAssertEqual(offline.value("odd"), .unknown)
    XCTAssertEqual(SessionReplay.value("pay_text", "Öde"), "Öde")
    XCTAssertEqual(SessionReplay.value("gap", 4), 4)
  }

  private struct Past: Decodable {
    struct Case: Decodable {
      let why: String, rule: Experiment.Rule, days: [String: Int], match: Bool
    }
    struct Own: Decodable { let visitor: String, keys: [String], own: String }
    let history: [Case], exclusive: [Own]
  }

  func testAC220_26PastCases() throws {
    for c in try fixture("experiment-history", Past.self).history {
      let days = Dictionary(uniqueKeysWithValues: c.days.map { (String(500 - Int($0)!), $1) })
      XCTAssertEqual(c.rule.met(days, today: 500), c.match, c.why)
    }
  }

  func testAC220_26OnlyWhatIsAskedAboutAndOnlyAfterTheStart() throws {
    let rules: [Experiment.Rule] = [
      .init(field: "did", values: ["paid"], days: 30),
      .init(field: "visits", values: [], days: 7, times: 2),
      .init(field: "viewed", op: "prefix", values: ["/odeme"], days: 7, times: 2),
    ]
    let watch = rules.map { Experiment.Rule(field: $0.field, op: $0.op, values: $0.values) }
    let list = [
      Experiment(key: "button", traffic: 100, audience: rules, variants: test().variants)
    ]
    func past() throws -> [[String: Int]]? {
      try disk.flatMap { try JSONDecoder().decode(Experiments.Saved.self, from: $0).past }?
        .map(\.days)
    }
    var all = experiments()
    all.did("paid")
    all.update(list, watch: watch)
    XCTAssertEqual(try past(), [[:], [:], [:]], "Not before the start")

    all = experiments()
    all.begin()
    all.did("paid")
    all.did("something_else")
    all.update(list, watch: watch)
    all.viewed("/odeme")
    XCTAssertEqual(try past(), [["0": 1], ["0": 1], ["0": 1]])
    XCTAssertNil(all.variant("button"), "One visit is not two")

    session = "s2"
    now += 3 * 86_400
    path = "/odeme/kart"
    all = experiments()
    all.begin()
    all.update(nil)
    XCTAssertNotNil(all.variant("button"))

    now += 95 * 86_400
    all.did("paid")
    XCTAssertEqual(try past()?.first, ["98": 1])
    all.clear()
    all.did("paid")
    XCTAssertEqual(try past()?.first, ["98": 1], "Nothing after the stop")
    all.begin()
    all.update([])
    XCTAssertNil(try past(), "Nobody asks any more")
  }

  func testAC220_27OneOfTheExclusiveTests() throws {
    for c in try fixture("experiment-history", Past.self).exclusive {
      XCTAssertEqual(Experiment.owner(c.keys, c.visitor), c.own)
      var saved = Experiments.Saved()
      saved.visitor = .init(id: c.visitor, first: "x", seen: [:])
      disk = try JSONEncoder().encode(saved)
      func one(_ key: String) -> Experiment {
        var e = test(key)
        e.exclusive = true
        return e
      }
      let all = experiments()
      all.update(c.keys.map(one))
      for key in c.keys { XCTAssertEqual(all.variant(key) != nil, key == c.own) }
      let later = "abcdef".map { "new-\($0)" }
      all.update((c.keys + later).map(one))
      XCTAssertNotNil(all.variant(c.own))
      for key in later { XCTAssertNil(all.variant(key)) }
    }
  }
}
