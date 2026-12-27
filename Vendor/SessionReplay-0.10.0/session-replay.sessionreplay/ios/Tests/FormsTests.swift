import UIKit
import XCTest

@testable import SessionReplay

@MainActor final class FormsTests: XCTestCase {
  private let mail = FormLog.Input(key: "email", label: "E-posta", type: "email", pos: 0)
  private let person = FormLog.Input(key: "name", label: nil, type: "text", pos: 1)

  func testAC222_17AttemptsAreToldApartAndHoldNoValue() throws {
    var log = FormLog()
    log.enter(mail, at: 1_000)
    XCTAssertNil(log.take(at: 1_500), "Looking at a form is not an attempt")
    log.edit(path: "/pay", pv: 2, at: 2_000)
    log.enter(person, at: 4_000)
    let left = try XCTUnwrap(log.take(at: 6_000))
    XCTAssertEqual(
      Set(left.keys), ["pv", "path", "form", "n", "sent", "dur", "ago", "last", "fields"])
    XCTAssertEqual(left["path"] as? String, "/pay")
    XCTAssertEqual(left["sent"] as? Bool, false)
    XCTAssertEqual(left["dur"] as? Int64, 1_000)
    XCTAssertEqual(left["ago"] as? Int64, 5_000)
    XCTAssertEqual(left["last"] as? String, "name")
    let fields = try XCTUnwrap(left["fields"] as? [Wire.Object])
    XCTAssertEqual(fields.map { $0["dur"] as? Int64 }, [3_000, 2_000])
    XCTAssertEqual(fields.map { $0["edits"] as? Int }, [1, 0])
    XCTAssertEqual(Set(fields[0].keys), ["key", "label", "type", "pos", "dur", "edits", "error"])
    XCTAssertNil(log.take(at: 7_000), "Nothing changed")

    log.edit(path: "/pay", pv: 2, at: 8_000)
    XCTAssertTrue(log.send(path: "/pay", pv: 2, at: 9_000))
    let sent = try XCTUnwrap(log.take(at: 9_000))
    XCTAssertEqual(sent["sent"] as? Bool, true)
    XCTAssertEqual(sent["n"] as? Int, 1, "The last word on the same attempt")
    XCTAssertFalse(log.send(path: "/pay", pv: 2, at: 9_100), "Said twice")
    log.edit(path: "/pay", pv: 2, at: 10_000)
    let again = try XCTUnwrap(log.take(at: 11_000))
    XCTAssertEqual(again["n"] as? Int, 2)
    XCTAssertEqual(again["sent"] as? Bool, false)
  }

  func testAC222_17ManyAttemptsAndLongPausesAreBounded() throws {
    var log = FormLog()
    for i in 0..<12 {
      log.enter(mail, at: Int64(i) * 10)
      log.edit(path: "/", pv: 1, at: Int64(i) * 10)
      _ = log.send(path: "/", pv: 1, at: Int64(i) * 10 + 1)
    }
    XCTAssertEqual(log.take(at: 200)?["n"] as? Int, 10)
    log = FormLog()
    log.enter(mail, at: 0)
    log.edit(path: "/", pv: 1, at: 0)
    let fields = log.take(at: 9_000_000)?["fields"] as? [Wire.Object]
    XCTAssertEqual(fields?.first?["dur"] as? Int64, 300_000)
  }

  func testAC222_18FieldsAreKnownByWhatTheAppCallsThem() {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 300, height: 600))
    window.isHidden = false
    defer { window.isHidden = true }
    let reader = LayoutReader()
    func add<V: UIView>(_ view: V) -> V {
      window.addSubview(view)
      return view
    }
    let mail = add(UITextField())
    mail.placeholder = "E-posta"
    mail.keyboardType = .emailAddress
    mail.text = "ada@example.com"
    let password = add(UITextField())
    password.isSecureTextEntry = true
    password.accessibilityIdentifier = "password"
    password.placeholder = "ada@example.com"
    let search = add(UISearchTextField())
    let secret = add(UITextField())
    reader.blocked.add(secret)
    let area = add(UITextView())
    XCTAssertEqual(
      reader.input(mail, unnamed: false),
      .init(key: "email:0", label: "E-posta", type: "email", pos: 0))
    XCTAssertEqual(
      reader.input(password, unnamed: false),
      .init(key: "password", label: nil, type: "password", pos: 1))
    XCTAssertNil(reader.input(mail, unnamed: true)?.label)
    XCTAssertNil(reader.input(search, unnamed: false))
    XCTAssertNil(reader.input(secret, unnamed: false))
    XCTAssertEqual(reader.input(area, unnamed: false)?.type, "textarea")
  }

  func testAC222_18TypingOnAScreenIsReportedWhenItIsLeft() throws {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 300, height: 600))
    let field = UITextField()
    window.addSubview(field)
    let recorder = Recorder(
      key: "pk_test", base: URL(string: "https://c.test")!, window: window)
    defer { recorder.stop() }
    recorder.wire.screen("/pay", at: 1)
    for name in [
      UITextField.textDidBeginEditingNotification, UITextField.textDidChangeNotification,
    ] { recorder.typing(Notification(name: name, object: field)) }
    let elsewhere = UITextField()
    recorder.typing(
      Notification(name: UITextField.textDidChangeNotification, object: elsewhere))
    recorder.moved(to: "/pay")
    XCTAssertTrue(forms(recorder).isEmpty, "Still there")
    recorder.moved(to: "/home")
    let event = try XCTUnwrap(forms(recorder).first?["props"] as? Wire.Object)
    XCTAssertEqual(event["path"] as? String, "/pay")
    XCTAssertEqual(event["last"] as? String, "text:0")
  }

  private func forms(_ recorder: Recorder) -> [Wire.Object] {
    recorder.wire.records.filter { $0["name"] as? String == "$form" }
  }

  func testAC221_18FeedbackIsCoveredAndNeedsAWordOrAMood() throws {
    XCTAssertNil(SessionReplay.feedbackProps(mood: "great", comment: "  "))
    XCTAssertEqual(SessionReplay.feedbackProps(mood: "bad", comment: nil)?.count, 1)
    // AC-221-31
    XCTAssertNil(SessionReplay.feedbackProps(mood: nil, comment: nil, after: "a"))
    XCTAssertEqual(
      SessionReplay.feedbackProps(mood: "bad", comment: nil, after: "a")?["after"] as? String, "a")
    let long = SessionReplay.feedbackProps(mood: nil, comment: String(repeating: "a", count: 2_000))
    XCTAssertEqual((long?["comment"] as? String)?.count, 1_000)
    let props = SessionReplay.feedbackProps(
      mood: "ok", comment: "Yazın: ada@example.com\n0532 123 45 67, sürüm 1.4.0, telefon: bozuk")
    XCTAssertEqual(
      props?["comment"] as? String,
      "Yazın: ***************\n**************, sürüm 1.4.0, telefon: bozuk")
    XCTAssertFalse(SessionReplay.openFeedback(), "Not recorded")
    XCTAssertFalse(SessionReplay.sendFeedback(mood: "bad"))
  }

  func testAC221_18TheFormSaysWhatIsMissingAndSendsOnce() {
    var sent: [(String?, String)] = []
    let form = FeedbackForm(.tr, question: nil) { sent.append(($0, $1)) }
    form.loadViewIfNeeded()
    form.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
    form.view.layoutIfNeeded()
    form.submit()
    XCTAssertFalse(form.missing.isHidden)
    XCTAssertTrue(sent.isEmpty)
    form.mood.selectedSegmentIndex = 2
    form.comment.text = " Güzel "
    form.submit()
    XCTAssertEqual(sent.count, 1)
    XCTAssertEqual(sent.first?.0, "good")
    XCTAssertEqual(sent.first?.1, "Güzel")
  }

  func testAC221_26SecretsAreKeptUntilTheReplyIsClosed() {
    var disk: Data?
    let replies = Replies(load: { disk }, save: { disk = $0 })
    XCTAssertEqual(replies.due(at: 1_000), [], "Nothing was sent")
    let first = replies.key(at: 1_000)
    XCTAssertNotNil(first.range(of: "^[0-9a-f]{32}$", options: .regularExpression))
    let second = replies.key(at: 1_001)
    XCTAssertEqual(replies.due(at: 1_002), [first, second])
    XCTAssertEqual(replies.due(at: 1_100), [], "Asked a moment ago")
    replies.shown()
    XCTAssertEqual(replies.due(at: 1_101), [first, second], "Shown until it is closed")
    replies.closed(first)
    XCTAssertEqual(replies.due(at: 2_000), [second])
    XCTAssertEqual(replies.due(at: 1_001 + 90 * 86_400), [], "Too old")
    for i in 0..<7 { _ = replies.key(at: 3_000 + Double(i)) }
    XCTAssertEqual(replies.due(at: 4_000).count, 5)
    replies.clear()
    XCTAssertNil(disk)
  }

  func testAC221_26TheReplyCardFitsAndOffersToWriteAgain() {
    for writes in [true, false] {
      let card = ReplyCard(
        turkish: true, text: String(repeating: "Düzelttik. ", count: 200), writes: writes)
      card.loadViewIfNeeded()
      card.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
      card.view.layoutIfNeeded()
      let buttons = card.card.arrangedSubviews.last as? UIStackView
      XCTAssertEqual(buttons?.arrangedSubviews.count, writes ? 2 : 1)
      XCTAssertLessThan(card.card.frame.height, 844)
    }
  }

  func testAC221_19TheCardIsGlass() {
    let panel = Glass.panel()
    if #available(iOS 26.0, *) {
      XCTAssertTrue(panel.effect is UIGlassEffect)
    } else {
      XCTAssertTrue(panel.effect is UIBlurEffect)
    }
  }

  func testAC221_18TheSettingArrivesWithTheConfig() throws {
    func read(_ json: String) throws -> Configuration {
      try JSONDecoder().decode(Configuration.self, from: Data(json.utf8))
    }
    XCTAssertNil(try read(#"{"enabled":true,"sampleRate":1}"#).feedback)
    let asked = try read(
      #"{"enabled":true,"sampleRate":1,"feedback":{"side":"left","question":"Nasıl?"}}"#)
    XCTAssertEqual(asked.feedback?.question, "Nasıl?")
  }

  func testAC227_08AVisitorIsAskedOnceAndAtMostOnceAWeek() throws {
    let config = try JSONDecoder().decode(
      Configuration.self,
      from: Data(
        #"{"enabled":true,"sampleRate":1,"surveys":[{"id":"?"},{"id":4,"pages":["/pay/*"],"device":"mobile","delay":5,"share":50,"questions":[{"kind":"nps","text":"?"}]}]}"#
          .utf8))
    let list = try XCTUnwrap(config.surveys?.list)
    XCTAssertEqual(list.count, 1, "What cannot be read is left out")
    let now: Double = 1_800_000_000
    func due(_ met: inout Surveys.Met, _ path: String = "/pay/card", _ draw: Double = 0) -> Int? {
      Surveys.due(list, &met, now: now, device: "mobile", path: path, draw: { draw })?.id
    }
    var met: Surveys.Met = [:]
    XCTAssertNil(due(&met, "/home"))
    XCTAssertEqual(met, [:])
    XCTAssertEqual(due(&met, "/pay/card", 0.4), 4)
    XCTAssertEqual(met, ["4": -1])
    XCTAssertEqual(due(&met, "/pay/card", 0.9), 4, "Drawn already")
    met = ["4": 1]
    XCTAssertNil(due(&met))
    met = ["9": now - 86_400]
    XCTAssertNil(due(&met))
    met = [:]
    XCTAssertNil(due(&met, "/pay/card", 0.6))
    XCTAssertEqual(met, ["4": 0])
    met = [:]
    var web = list[0]
    web.place = "web"
    XCTAssertNil(
      Surveys.due([web], &met, now: now, device: "mobile", path: "/pay/card", draw: { 0 }))
  }

  func testAC227_08TheSurveyWaitsAndIsRemembered() async throws {
    var kept: Data?
    let surveys = Surveys(load: { kept }, save: { kept = $0 })
    let one = Survey(id: 4, questions: [.init(kind: "text", text: "?")], pages: ["/pay"], delay: 0)
    var asked: [Int] = []
    let shown = expectation(description: "shown")
    surveys.show = {
      asked.append($0.id)
      shown.fulfill()
      return true
    }
    surveys.update([one], at: "/home")
    surveys.page("/pay")
    await fulfillment(of: [shown], timeout: 2)
    await Task.yield()
    XCTAssertEqual(asked, [4])
    XCTAssertGreaterThan(surveys.met["4"] ?? 0, 0)
  }

  func testAC227_10ItWaitsForWhatWasDone() async throws {
    var kept: Data?
    let surveys = Surveys(load: { kept }, save: { kept = $0 })
    let one = Survey(
      id: 4, questions: [.init(kind: "text", text: "?")], pages: ["/pay"], delay: 0.2,
      event: "purchase")
    let shown = expectation(description: "shown")
    surveys.show = { _ in
      shown.fulfill()
      return true
    }
    surveys.update([one], at: "/pay")
    XCTAssertTrue(surveys.met.isEmpty, "Nothing was done yet")
    surveys.did("purchase", at: "/home")
    surveys.did("other", at: "/pay")
    XCTAssertTrue(surveys.met.isEmpty)
    surveys.did("purchase", at: "/pay")
    surveys.page("/thanks")
    await fulfillment(of: [shown], timeout: 2)
  }

  func testAC227_11OnlyWhomTheRulesCover() throws {
    let config = try JSONDecoder().decode(
      Configuration.self,
      from: Data(
        #"{"enabled":true,"sampleRate":1,"surveys":[{"id":4,"questions":[],"audience":[{"field":"visitor","values":["returning"]}]}]}"#
          .utf8))
    let list = try XCTUnwrap(config.surveys?.list)
    var kept: Data?
    func run() -> Experiments {
      let run = Experiments(
        load: { kept },
        save: {
          kept = $0
          return true
        })
      run.place = { .init(device: "mobile", language: "tr", path: "/") }
      return run
    }
    func due(_ run: Experiments, _ met: inout Surveys.Met) -> Int? {
      Surveys.due(
        list, &met, now: 1, device: "mobile", path: "/", fits: run.fits, draw: { 0 })?.id
    }
    var met: Surveys.Met = [:]
    XCTAssertNil(due(run(), &met))
    XCTAssertEqual(met, [:], "Whoever is not covered is not drawn")
    XCTAssertEqual(due(run(), &met), 4)
    XCTAssertFalse(run().fits([.init(field: "mood", values: ["good"])]))
  }

  func testAC227_19WhatDependsOnAnAnswerIsAskedOnlyThen() throws {
    let questions = try JSONDecoder().decode(
      [Survey.Question].self,
      from: Data(
        #"[{"kind":"nps","text":"?"},{"kind":"text","text":"Neyi düzeltelim?","when":{"q":0,"values":[0,1]}},{"kind":"mood","text":"?","when":{"q":0,"values":[9,10]}},{"kind":"text","text":"?","when":{"q":2,"values":[0]}}]"#
          .utf8))
    func at(_ value: Int) -> Int {
      let form = SurveyForm(turkish: true, questions: questions) { _ in true }
      form.loadViewIfNeeded()
      form.answer(["value": value])
      return form.at
    }
    XCTAssertEqual(at(1), 1)
    XCTAssertEqual(at(9), 2)
    XCTAssertEqual(at(5), 4, "What depends on a question not asked is not asked either")
  }

  func testAC227_08EveryAnswerIsTold() {
    var sent: [Wire.Object] = []
    let form = SurveyForm(
      turkish: true,
      questions: [
        .init(kind: "nps", text: "Önerir misiniz?"),
        .init(kind: "choice", text: "Neyi beğendiniz?", choices: ["Fiyat", "Hız"]),
        .init(kind: "text", text: "Neden?"), .init(kind: "text", text: "Başka?"),
      ]
    ) {
      sent.append($0)
      return true
    }
    form.loadViewIfNeeded()
    form.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
    form.view.layoutIfNeeded()
    func buttons(_ view: UIView) -> [UIButton] {
      (view as? UIButton).map { [$0] } ?? view.subviews.flatMap(buttons)
    }
    func press(_ title: String) {
      let found = buttons(form.card).first { ($0.configuration?.title ?? $0.currentTitle) == title }
      XCTAssertNotNil(found, title)
      found?.sendActions(for: .primaryActionTriggered)
    }
    press("9")
    press("Hız")
    form.comment.text = " ada@example.com yazın "
    form.submit()
    form.submit()
    XCTAssertEqual(sent.count, 3, "An empty answer is left out")
    XCTAssertEqual(sent[0]["value"] as? Int, 9)
    XCTAssertEqual(sent[1]["value"] as? Int, 1)
    XCTAssertEqual(sent[1]["q"] as? Int, 1)
    XCTAssertEqual(sent[2]["comment"] as? String, "*************** yazın")
    XCTAssertEqual(form.at, 4)
  }
}
