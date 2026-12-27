import Foundation

struct Layout: Equatable {
  struct Box: Equatable {
    let x, y, w, h: Int
    let kind: Kind
    enum Kind: String {
      case label = "cbd5e1"
      case button = "498c85"
      case input = "e4e7eb"
      case image = "dbeafe"
      case panel = "f1f5f9"
      case toggle = "92b9b3"
    }
  }
  let width, height: Int
  var boxes: [Box] = []
}

struct Wire {
  typealias Object = [String: Any]
  static let sdkVersion = "0.10.0"
  private static let screenNodeId = 6

  var id = UUID().uuidString.lowercased()
  var seq = 0
  var previous: Layout?
  var records: [Object] = []
  var estimatedBytes = 0

  var viewportWidth = 0
  var viewportHeight = 0
  var screenWidth = 0
  var screenHeight = 0
  var release: String?
  var build: String?
  var language: String?
  var timezone: String?
  var deviceModel: String?
  var manufacturer: String?
  var osVersion: String?
  var userId: String?
  var userTraits: [String: Any]?
  var currentPath = "/"

  private(set) var pageviews = 0
  private var netId = 0
  private var lastScreenW = 0
  private var lastScreenH = 0
  private var lastScreenLen = -1
  private var lastScreenHash: UInt32 = 0
  private var recentTaps: [(ts: Int64, x: Int, y: Int)] = []
  private var lastRageAt: Int64 = 0
  /// How often somebody tapped in anger.
  private(set) var rages = 0
  private let urlBase = "https://ios.invalid"

  var currentUrl: String { urlBase + currentPath }

  static func normalizePath(_ raw: String) -> String {
    var path = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if path.isEmpty { return "/" }
    if let q = path.firstIndex(of: "?") { path = String(path[..<q]) }
    if let h = path.firstIndex(of: "#") { path = String(path[..<h]) }
    path = path.replacingOccurrences(of: "\\s+", with: "-", options: .regularExpression)
    if !path.hasPrefix("/") { path = "/" + path }
    return String(path.prefix(256))
  }

  static func scrubUrl(_ raw: String) -> String {
    guard var comps = URLComponents(string: raw), comps.scheme != nil, comps.host != nil else {
      return raw.split(separator: "?").first.map(String.init) ?? raw
    }
    comps.query = nil
    comps.fragment = nil
    return comps.string ?? raw
  }

  private static func fnv1a(_ data: Data) -> UInt32 {
    var hash: UInt32 = 0x811c9dc5
    for byte in data {
      hash ^= UInt32(byte)
      hash = hash &* 0x01000193
    }
    return hash
  }

  private static func validRelease(_ value: String?) -> String? {
    guard let v = value, v.range(of: "^[A-Za-z0-9_.@+-]{1,64}$", options: .regularExpression) != nil
    else { return nil }
    return v
  }

  static func appleModelName(_ identifier: String) -> String {
    let map: [String: String] = [
      "iPhone14,2": "iPhone 13 Pro", "iPhone14,3": "iPhone 13 Pro Max",
      "iPhone14,4": "iPhone 13 mini", "iPhone14,5": "iPhone 13", "iPhone14,6": "iPhone SE (3rd gen)",
      "iPhone14,7": "iPhone 14", "iPhone14,8": "iPhone 14 Plus",
      "iPhone15,2": "iPhone 14 Pro", "iPhone15,3": "iPhone 14 Pro Max",
      "iPhone15,4": "iPhone 15", "iPhone15,5": "iPhone 15 Plus",
      "iPhone16,1": "iPhone 15 Pro", "iPhone16,2": "iPhone 15 Pro Max",
      "iPhone17,1": "iPhone 16 Pro", "iPhone17,2": "iPhone 16 Pro Max",
      "iPhone17,3": "iPhone 16", "iPhone17,4": "iPhone 16 Plus", "iPhone17,5": "iPhone 16e",
      "iPhone18,1": "iPhone 17 Pro", "iPhone18,2": "iPhone 17 Pro Max",
      "iPhone18,3": "iPhone 17", "iPhone18,4": "iPhone Air",
    ]
    if let known = map[identifier] { return known }
    if identifier.hasPrefix("iPad") { return "iPad (\(identifier))" }
    return identifier
  }

  static func userAgent(isPad: Bool, model: String?, osVersion: String?) -> String {
    let base = isPad ? "SessionReplay-iPad/\(sdkVersion)" : "SessionReplay-iPhone/\(sdkVersion)"
    let clean: (String) -> String = {
      $0.replacingOccurrences(of: "[();\\r\\n]+", with: " ", options: .regularExpression)
        .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    var parts: [String] = ["Apple"]
    if let model, !model.isEmpty { parts.append(clean(model)) }
    if let osVersion, !osVersion.isEmpty { parts.append("iOS " + clean(osVersion)) }
    return parts.count > 1 ? "\(base) (\(parts.joined(separator: "; ")))" : base
  }

  mutating func append(_ row: Object) {
    records.append(row)
    estimatedBytes += 512
  }

  mutating func replay(_ type: Int, _ time: Int64, _ data: Object) {
    append([
      "type": "replay", "ts": time,
      "data": ["type": type, "timestamp": time, "data": data] as Object,
    ])
  }

  private mutating func emitPageview(at time: Int64) {
    pageviews += 1
    append([
      "type": "event", "name": "$pageview", "ts": time,
      "props": ["path": currentPath, "url": currentUrl, "pv": pageviews] as Object,
    ])
  }

  mutating func screen(_ raw: String, at time: Int64) {
    let path = Self.normalizePath(raw)
    if path == currentPath && pageviews > 0 { return }
    currentPath = path
    if viewportWidth > 0 && viewportHeight > 0 {
      replay(4, time, ["href": currentUrl, "width": viewportWidth, "height": viewportHeight])
    }
    emitPageview(at: time)
  }

  mutating func screenFrame(
    width: Int, height: Int, imageData: Data, mimeType: String, at time: Int64
  ) {
    guard width > 0, height > 0, !imageData.isEmpty else { return }
    let hash = Self.fnv1a(imageData)
    if width == lastScreenW && height == lastScreenH && imageData.count == lastScreenLen
      && hash == lastScreenHash
    {
      return
    }
    viewportWidth = width
    viewportHeight = height
    if width != lastScreenW || height != lastScreenH {
      replay(4, time, ["href": currentUrl, "width": width, "height": height])
      let canvas: Object = [
        "type": 2, "id": Self.screenNodeId, "tagName": "canvas",
        "attributes": [
          "style": "display:block;width:\(width)px;height:\(height)px",
          "width": "\(width)", "height": "\(height)", "data-sr-screen": "true",
        ],
        "childNodes": [Object](),
      ]
      let body: Object = [
        "type": 2, "id": 5, "tagName": "body",
        "attributes": ["style": "margin:0;overflow:hidden;background:#0c0d10"],
        "childNodes": [canvas],
      ]
      let head: Object = [
        "type": 2, "id": 4, "tagName": "head", "attributes": ["style": ""], "childNodes": [Object](),
      ]
      let html: Object = [
        "type": 2, "id": 3, "tagName": "html", "attributes": ["style": ""],
        "childNodes": [head, body],
      ]
      let doc: Object = [
        "type": 0, "id": 1,
        "childNodes": [
          ["type": 1, "id": 2, "name": "html", "publicId": "", "systemId": ""] as Object, html,
        ],
      ]
      replay(2, time, ["node": doc, "initialOffset": ["left": 0, "top": 0]])
      if pageviews == 0 { emitPageview(at: time) }
      lastScreenW = width
      lastScreenH = height
      estimatedBytes += 1200
    }
    let dataUri = "data:\(mimeType);base64,\(imageData.base64EncodedString())"
    replay(
      6, time,
      ["plugin": "sr/screen@1", "payload": ["id": Self.screenNodeId, "image": dataUri] as Object])
    lastScreenLen = imageData.count
    lastScreenHash = hash
    estimatedBytes += dataUri.count + 128
  }

  /// Legacy anonymous wireframe frame (used when `wireframeOnly: true`).
  mutating func frame(_ layout: Layout, at time: Int64) {
    guard previous != layout else { return }
    previous = layout
    viewportWidth = layout.width
    viewportHeight = layout.height
    replay(4, time, ["href": currentUrl, "width": layout.width, "height": layout.height])
    func element(_ id: Int, _ tag: String, _ style: String, _ children: [Object] = []) -> Object {
      ["type": 2, "id": id, "tagName": tag, "attributes": ["style": style], "childNodes": children]
    }
    let shapes = layout.boxes.enumerated().map { index, box in
      element(
        index + 6, "div",
        "position:absolute;left:\(box.x)px;top:\(box.y)px;width:\(box.w)px;height:\(box.h)px;background:#\(box.kind.rawValue);border-radius:5px"
      )
    }
    let body = element(5, "body", "margin:0;background:white;overflow:hidden", shapes)
    let html = element(3, "html", "", [element(4, "head", ""), body])
    let doc: Object = [
      "type": 0, "id": 1,
      "childNodes": [
        ["type": 1, "id": 2, "name": "html", "publicId": "", "systemId": ""] as Object, html,
      ],
    ]
    replay(2, time, ["node": doc, "initialOffset": ["left": 0, "top": 0]])
    estimatedBytes += shapes.count * 256
    if pageviews == 0 { emitPageview(at: time) }
  }

  mutating func tap(x: Int, y: Int, target: TapTarget? = nil, at time: Int64) {
    guard viewportWidth > 0, viewportHeight > 0, x >= 0, y >= 0, x < viewportWidth,
      y < viewportHeight
    else { return }
    let pv = max(1, pageviews)
    replay(3, time, ["source": 2, "type": 2, "id": 5, "x": x, "y": y])
    var props: Object = [
      "pv": pv, "path": currentPath, "x": Double(x) / Double(viewportWidth),
      "y": Double(y) / Double(viewportHeight), "vw": viewportWidth, "vh": viewportHeight,
    ]
    if let target {
      props["selector"] = target.selector
      if let label = target.label { props["label"] = label }
    }
    append(["type": "event", "ts": time, "name": "$click", "props": props])

    // Rage-click detection: 3+ taps within 1000ms inside a 32pt radius.
    recentTaps.removeAll { time - $0.ts > 1000 }
    recentTaps.append((time, x, y))
    let cluster = recentTaps.filter {
      let dx = $0.x - x
      let dy = $0.y - y
      return dx * dx + dy * dy <= 32 * 32
    }.count
    if cluster >= 3 && time - lastRageAt >= 1000 {
      lastRageAt = time
      rages += 1
      var rageProps = props
      rageProps["count"] = cluster
      append(["type": "event", "ts": time, "name": "$rage_click", "props": rageProps])
    }
  }

  mutating func customEvent(_ name: String, properties: [String: Any]?, at time: Int64) {
    guard
      name.range(of: "^\\$?[A-Za-z0-9_.:-]{1,128}$", options: .regularExpression) != nil
    else { return }
    var props: Object = ["path": currentPath, "pv": max(1, pageviews)]
    if let properties {
      for (k, v) in properties {
        if props.count >= 48 { break }
        if v is String || v is Int || v is Double || v is Bool {
          props[k] = v
        }
      }
    }
    append(["type": "event", "ts": time, "name": name, "props": props])
  }

  /// The SDK's own event, which may carry lists; `properties` win over the open screen.
  mutating func event(_ name: String, _ properties: Object, at time: Int64) {
    let props: Object = ["path": currentPath, "pv": max(1, pageviews)]
    append([
      "type": "event", "ts": time, "name": name,
      "props": props.merging(properties) { $1 },
    ])
  }

  mutating func error(message: String, stack: String?, source: String, at time: Int64) {
    let msg = String(message.prefix(1000))
    var props: Object = [
      "message": msg, "source": source, "path": currentPath, "pv": max(1, pageviews),
    ]
    if let stack, !stack.isEmpty { props["stack"] = String(stack.prefix(8000)) }
    if let rel = Self.validRelease(release) { props["release"] = rel }
    append(["type": "event", "ts": time, "name": "$error", "props": props])
    var consolePayload: Object = ["level": "error", "message": msg]
    if let stack, !stack.isEmpty { consolePayload["stack"] = String(stack.prefix(8000)) }
    replay(6, time, ["plugin": "rrweb/console@1", "payload": consolePayload])
  }

  mutating func console(level: String, message: String, at time: Int64) {
    guard !message.isEmpty else { return }
    let allowed: Set<String> = ["error", "warn", "info", "log", "debug"]
    let lvl = allowed.contains(level) ? level : "log"
    replay(
      6, time,
      ["plugin": "rrweb/console@1", "payload": ["level": lvl, "message": String(message.prefix(2000))] as Object]
    )
  }

  mutating func network(
    method: String, url: String, status: Int?, durationMs: Int?, error: String?, size: Int?,
    content: NetworkExchange? = nil, at time: Int64
  ) {
    let cleanUrl = content?.url ?? Self.scrubUrl(url)
    let upper = method.uppercased()
    let failed = error != nil || (status != nil && status! >= 400) || status == 0
    let startTs = (durationMs ?? 0) > 0 ? time - Int64(durationMs!) : time
    netId += 1
    var payload: Object = [
      "id": netId, "kind": "fetch", "method": upper, "url": cleanUrl,
      "ok": !failed, "start": startTs, "initiator": "ios",
    ]
    if let status { payload["status"] = status }
    if let durationMs { payload["duration"] = durationMs }
    if let error { payload["error"] = error }
    if let size { payload["size"] = size }
    if let headers = content?.reqHeaders { payload["reqHeaders"] = headers }
    if let headers = content?.resHeaders { payload["resHeaders"] = headers }
    if let body = content?.reqBody { payload["reqBody"] = body }
    if let body = content?.resBody { payload["resBody"] = body }
    estimatedBytes += (content?.reqBody?.utf8.count ?? 0) + (content?.resBody?.utf8.count ?? 0)
    replay(6, time, ["plugin": "sr/network@1", "payload": payload])
    if failed {
      var errProps: Object = [
        "method": upper, "url": cleanUrl, "path": currentPath, "pv": max(1, pageviews),
      ]
      if let status { errProps["status"] = status }
      if let error { errProps["error"] = error }
      append(["type": "event", "ts": time, "name": "$request_failed", "props": errProps])
    }
  }

  mutating func lifecycle(_ state: String, at time: Int64) {
    append([
      "type": "event", "ts": time, "name": "$app_\(state)",
      "props": ["path": currentPath, "pv": max(1, pageviews)] as Object,
    ])
  }

  mutating func batch(at time: Int64) -> Data? {
    guard viewportWidth > 0, viewportHeight > 0, !records.isEmpty else { return nil }
    var sdk: Object = ["name": "sr-ios", "version": Self.sdkVersion]
    if let rel = Self.validRelease(release) { sdk["release"] = rel }
    if let number = Self.validRelease(build) { sdk["build"] = number }
    var device: Object = ["viewportWidth": viewportWidth, "viewportHeight": viewportHeight]
    if screenWidth > 0 && screenHeight > 0 {
      device["screenWidth"] = screenWidth
      device["screenHeight"] = screenHeight
    }
    if let language, !language.isEmpty { device["language"] = String(language.prefix(35)) }
    if let timezone, !timezone.isEmpty { device["timezone"] = String(timezone.prefix(64)) }
    if let deviceModel, !deviceModel.isEmpty { device["model"] = String(deviceModel.prefix(128)) }
    if let manufacturer, !manufacturer.isEmpty {
      device["manufacturer"] = String(manufacturer.prefix(64))
    }
    if let osVersion, !osVersion.isEmpty { device["osVersion"] = String(osVersion.prefix(64)) }

    var obj: Object = [
      "v": 1, "seq": seq, "sessionId": id, "sentAt": time,
      "sdk": sdk, "page": ["url": currentUrl], "device": device,
      "replayFormat": "rrweb@2", "records": records,
    ]
    if let userId, !userId.isEmpty {
      var user: Object = ["id": userId]
      if let userTraits, !userTraits.isEmpty { user["traits"] = userTraits }
      obj["user"] = user
    }
    guard let data = try? JSONSerialization.data(withJSONObject: obj, options: [.withoutEscapingSlashes])
    else { return nil }
    seq += 1
    records = []
    estimatedBytes = 0
    return data
  }
}

struct FrameStats {
  var started: Double?
  var count = 0, slow = 0, frozen = 0, worst = 0

  mutating func tick(_ stamp: Double, interval: Double) -> Wire.Object? {
    guard interval > 0, interval.isFinite else { return nil }
    if started == nil { started = stamp }
    count += 1
    if interval > 0.032 { slow += 1 }
    if interval >= 0.7 { frozen += 1 }
    worst = max(worst, Int(ceil(min(60, interval) * 1000)))
    let elapsed = stamp - (started ?? stamp)
    guard elapsed >= 5 else { return nil }
    defer { self = FrameStats() }
    return ["frames": count, "slow": slow, "frozen": frozen, "maxMs": worst,
            "windowMs": Int(elapsed * 1000)]
  }
}
