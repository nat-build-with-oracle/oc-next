import Foundation

/// goes through what a view answered, keeps what is known and says where the rest stood
struct PartsReader {
  /// a time lies between 1970 and a year from now
  let now: Double
  /// the ids it was given; nil: the permission is missing
  let agents: Set<String>?
  /// on another device: the Mac has looked at them already
  var anyAgent = false
  /// is there such a symbol? Only a device with a screen knows
  var hasIcon: (String) -> Bool = { _ in true }
  /// a page has room for more, and for parts that no tile has
  var place = PluginPlace.tile
  private(set) var left: [String] = []
  init(now: Double, agents: Set<String>?, anyAgent: Bool = false, place: PluginPlace = .tile, hasIcon: @escaping (String) -> Bool = { _ in true }) { (self.now, self.agents, self.anyAgent, self.place, self.hasIcon) = (now, agents, anyAgent, place, hasIcon) }

  static let most = 12, mostOnPage = 40, mostOnScreen = 6, kinds = ["text", "numbers", "ticks", "rows", "buttons", "big", "ring", "chart", "faces", "steps"], onPage = ["section", "table"]
  /// the menu of an oracle has a word of its own: words for that one
  private var isMenu: Bool { place == .oracle || anyAgent }
  mutating func no(_ s: String) { if left.count < 40 { left.append(s) } else if left.count == 40 { left.append("and more") } }

  mutating func read(_ j: JSON) -> Parts? {
    guard case .object(let o) = j, let all = o["parts"]?.array else { return nil }
    let isPage = place == .page, most = isPage ? Self.mostOnPage : place == .screen ? Self.mostOnScreen : Self.most
    fields(o, isPage ? ["parts", "head"] : ["parts"], "view", besides: isPage ? [:] : ["head": "a head is for a page alone"])
    if all.count > most { no("parts: \(all.count), only the first \(most) are kept") }
    var sections = 0
    let parts = all.prefix(most).enumerated().compactMap { i, x -> Parts.Part? in
      let p = part(x, "parts[\(i)]")
      if case .section? = p { sections += 1; if sections > 12 { no("parts[\(i)]: a page has up to 12 sections"); return nil } }
      return p
    }
    return Parts(parts, head: isPage ? o["head"].flatMap { $0.isNull ? nil : head($0, "head") } : nil)
  }
  private mutating func part(_ j: JSON, _ at: String) -> Parts.Part? {
    guard case .object(let o) = j else { no("\(at): \(j.kind) is no part"); return nil }
    let kinds = place == .screen ? ["mascot"] : Self.kinds + (place == .page ? Self.onPage : []) + (isMenu ? ["say"] : []) + (anyAgent ? ["mascot"] : [])
    guard let kind = o["part"]?.string, kinds.contains(kind) else {
      if o["part"] == .string("say") { no("\(at): a say is for the menu of an oracle alone (place \"oracle\")"); return nil }
      if o["part"] == .string("mascot") { no("\(at): a mascot stands on the screen alone (place \"screen\")"); return nil }
      if let k = o["part"]?.string, Self.onPage.contains(k), place != .screen { no("\(at): a \(k) is for a page alone"); return nil }
      no(o["part"] == nil ? "\(at): it does not say which \"part\" it is: \(kinds.joined(separator: ", "))" : "\(at): no part is called \(o["part"]!.kind); there is \(kinds.joined(separator: ", "))")
      return nil
    }
    if kind == "say" { return say(o, at) }
    if !["text", "numbers", "ticks", "rows", "buttons"].contains(kind) { return mark(kind, o, at) }
    if kind == "text" {
      fields(o, ["part", "text", "look", "ink"], at)
      guard let t = words(o, "text", at, most: 2000, lines: 20), !t.isEmpty else { no("\(at): a text without \"text\""); return nil }
      return .text(t, one(o, "look", at) ?? .body, one(o, "ink", at))
    }
    fields(o, ["part", "all"], at)
    guard let a = o["all"]?.array else { no("\(at).all: \(kind) needs a list called \"all\""); return nil }
    let most = ["numbers": 4, "ticks": 6, "rows": 40, "buttons": 4][kind]!
    if a.count > most { no("\(at).all: \(a.count), only the first \(most) are kept") }
    let all = Array(a.prefix(most).enumerated())
    switch kind {
    case "numbers": return .numbers(all.compactMap { figure($1, "\(at).all[\($0)]") })
    case "ticks": return .ticks(all.compactMap { tick($1, "\(at).all[\($0)]") })
    case "rows": return .rows(all.compactMap { row($1, "\(at).all[\($0)]") })
    default: return .buttons(all.compactMap { button($1, "\(at).all[\($0)]", hasLook: true) })
    }
  }
  /// A text that would have to be cut is left out: nobody sends what they have not read. Nor is one taken that Claude Code would run as a command of the computer
  private mutating func say(_ o: [String: JSON], _ at: String) -> Parts.Part? {
    fields(o, ["part", "all"], at)
    guard let a = o["all"]?.array else { no("\(at).all: say needs a list of texts called \"all\""); return nil }
    if a.count > Parts.mostSay { no("\(at).all: \(a.count), only the first \(Parts.mostSay) are kept") }
    let all = a.prefix(Parts.mostSay).enumerated().compactMap { i, x -> String? in
      guard let s = x.string else { no("\(at).all[\(i)]: \(x.kind) where a text is wanted"); return nil }
      let t = s.trimmingCharacters(in: .whitespacesAndNewlines), c = PluginText.clean(t, most: Parts.longestSay, lines: 12)
      guard !t.isEmpty else { no("\(at).all[\(i)]: a text without words"); return nil }
      guard !c.cut else { no("\(at).all[\(i)]: \(t.unicodeScalars.count) characters. A text here has up to \(Parts.longestSay), and 12 lines, and is never cut: this one is left out"); return nil }
      guard !t.hasPrefix("!") else { no("\(at).all[\(i)]: it begins with \"!\", and that runs a command on the computer of the oracle"); return nil }
      return c.text
    }
    return all.isEmpty ? nil : .say(all)
  }
  /// what a line of the menu shows at its right: { "value" | "since" | "until", "ink" }, nothing else and short
  mutating func line(_ j: JSON) -> Parts? {
    guard let o = object(j, "view") else { return nil }
    fields(o, ["value", "since", "until", "ink"], "view")
    guard let v = value(o, "view", most: 12) else { return nil }
    return Parts([], head: Parts.Head(value: v, unit: nil, about: nil, sub: nil, ink: one(o, "ink", "view")))
  }
  mutating func object(_ j: JSON, _ at: String) -> [String: JSON]? { if case .object(let o) = j { return o }; no("\(at): \(j.kind) where an object { … } is wanted"); return nil }
  private mutating func figure(_ j: JSON, _ at: String) -> Parts.Figure? {
    guard let o = object(j, at) else { return nil }
    fields(o, ["value", "since", "until", "about", "ink"], at)
    guard let v = value(o, at) else { no("\(at): a number needs \"value\", \"since\" or \"until\""); return nil }
    return Parts.Figure(value: v, about: words(o, "about", at), ink: one(o, "ink", at))
  }
  private mutating func tick(_ j: JSON, _ at: String) -> Parts.Tick? {
    guard let o = object(j, at) else { return nil }
    fields(o, ["count", "ink"], at)
    guard let n = o["count"]?.number, n == n.rounded(), n >= 0 else { no("\(at).count: \(o["count"]?.kind ?? "nothing") where a whole number from 0 to 60 is wanted"); return nil }
    if n > 60 { no("\(at).count: \(o["count"]!.kind), 60 are drawn") }
    return Parts.Tick(count: Int(min(60, n)), ink: one(o, "ink", at))
  }
  mutating func row(_ j: JSON, _ at: String) -> Parts.Row? {
    guard let o = object(j, at) else { return nil }
    fields(o, ["title", "sub", "value", "since", "until", "icon", "ink", "agent", "button"], at)
    let r = Parts.Row(title: words(o, "title", at), sub: words(o, "sub", at), value: value(o, at), icon: icon(o, at), ink: one(o, "ink", at), agent: agent(o, at), button: o["button"].flatMap { $0.isNull ? nil : button($0, "\(at).button", hasLook: false, isRow: isMenu && o["title"] != nil) })
    guard r.title != nil || r.agent != nil || r.sub != nil else { no("\(at): a row needs \"title\" or \"agent\""); return nil }
    return r
  }
  mutating func button(_ j: JSON, _ at: String, hasLook: Bool, isRow: Bool = false) -> Parts.Button? {
    guard let o = object(j, at) else { return nil }
    fields(o, ["words", "press", "value", "ask", "agent"] + (hasLook ? ["look"] : []), at)
    let w = words(o, "words", at) ?? ""
    guard !w.isEmpty || isRow else { no("\(at): a button needs \"words\""); return nil }
    enum Look: String, CaseIterable { case primary, quiet }
    let look: Look? = hasLook ? one(o, "look", at) : nil
    let deed: Parts.Button.Deed
    if let a = agent(o, at) { deed = .open(a); for k in ["press", "value", "ask"] where o[k] != nil { no("\(at).\(k): a button with \"agent\" opens that oracle and nothing else") } }
    else if let p = words(o, "press", at), !p.isEmpty {
      let v = words(o, "value", at) ?? ""
      if let a = o["ask"], !a.isNull {
        if a == .string("words"), isMenu { return Parts.Button(words: w, deed: .words(p), isPrimary: look == .primary) }
        guard a == .string("time") else { no(a == .string("words") ? "\(at).ask: words can be written in the menu of an oracle alone (place \"oracle\")" : "\(at).ask: \(a.kind); there is only \"time\"" + (isMenu ? " and \"words\"" : "")); return nil }
        if !v.isEmpty, !Parts.isTime(v) { no("\(at).value: \"\(v)\" where a time like 21:30 is wanted") }
        deed = .time(p, start: Parts.isTime(v) ? v : nil)
      } else { deed = .press(p, value: v) }
    } else { no("\(at): a button needs \"press\", or \"agent\" to open an oracle"); return nil }
    return Parts.Button(words: w, deed: deed, isPrimary: look == .primary)
  }
  // ── fields ──
  mutating func fields(_ o: [String: JSON], _ known: [String], _ at: String, besides: [String: String] = [:]) {
    for k in o.keys.sorted() where !known.contains(k) { no(besides[k].map { "\(at).\(k): \($0)" } ?? "\(at): nothing is called \"\(PluginText.short(k))\"; it has \(known.filter { $0 != "part" }.joined(separator: ", "))") }
  }
  /// a number is good for words, too: 2 becomes "2"
  mutating func words(_ o: [String: JSON], _ k: String, _ at: String, most: Int = 200, lines: Int = 1) -> String? {
    guard let v = o[k], !v.isNull else { return nil }
    let s: String
    switch v { case .string(let x): s = x; case .number: s = v.line; default: no("\(at).\(k): \(v.kind) where words are wanted"); return nil }
    let c = PluginText.clean(s, most: most, lines: lines)
    if c.cut { no("\(at).\(k): up to \(most) characters\(lines > 1 ? ", \(lines) lines" : "") and 3 marks over a letter, the rest is cut") }
    return c.text
  }
  mutating func one<E: RawRepresentable & CaseIterable>(_ o: [String: JSON], _ k: String, _ at: String) -> E? where E.RawValue == String {
    guard let v = o[k], !v.isNull else { return nil }
    if let s = v.string, let e = E(rawValue: s) { return e }
    no("\(at).\(k): no \(k) is called \(v.kind); there is \(E.allCases.map(\.rawValue).joined(separator: ", "))")
    return nil
  }
  mutating func value(_ o: [String: JSON], _ at: String, most: Int = 200) -> Parts.Value? {
    let given = ["value", "until", "since"].filter { o[$0].map { !$0.isNull } ?? false }
    for k in given.dropFirst() { no("\(at).\(k): only one of value, since and until; \(given[0]) stands there already") }
    guard let k = given.first else { return nil }
    if k == "value" { return words(o, k, at, most: most).map(Parts.Value.words) }
    guard let t = time(o, k, at) else { return nil }
    return k == "since" ? .since(t) : .until(t)
  }
  mutating func time(_ o: [String: JSON], _ k: String, _ at: String) -> Int? {
    guard let v = o[k], !v.isNull else { return nil }
    guard let t = v.number, t >= 0, t <= now + 366 * 86400 else { no("\(at).\(k): \(v.kind) where a time is wanted, in seconds since 1970 and at most a year from now"); return nil }
    return Int(t)
  }
  mutating func icon(_ o: [String: JSON], _ at: String) -> String? {
    guard let s = words(o, "icon", at, most: 60) else { return nil }
    if s.wholeMatch(of: /[a-z0-9.]+/) != nil, hasIcon(s) { return s }
    no("\(at).icon: no SF Symbol is called \"\(s)\", it gets a puzzle piece")
    return "puzzlepiece"
  }
  mutating func agent(_ o: [String: JSON], _ at: String) -> String? {
    guard let s = words(o, "agent", at, most: 60) else { return nil }
    if anyAgent { return s }
    guard let agents else { no("\(at).agent: it needs the permission \"agents\""); return nil }
    if agents.contains(s) { return s }
    no("\(at).agent: no oracle has the id \"\(s)\"")
    return nil
  }
}
