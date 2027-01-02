import Foundation

// What a plugin wants to show: parts from a closed list, one under the other. They are read once, on the Mac, into the types below; what does not fit is left out and named, so
// that the one who wrote it can mend it. An iPad reads the same words with the same reader. Nothing that is drawn comes from anywhere else.

public struct Parts: Equatable, Sendable, Codable {
  public enum Ink: String, CaseIterable, Sendable { case text, second, needs, works, done, free, danger, accent }
  public enum Look: String, CaseIterable, Sendable { case title, body, small, mono }
  /// a figure or the end of a row: words, or a time that the host counts from (since) or down to (until), in seconds since 1970
  public enum Value: Equatable, Sendable { case words(String), since(Int), until(Int) }
  public struct Button: Equatable, Sendable {
    public enum Deed: Equatable, Sendable {
      case press(String, value: String)
      /// the host asks for a time of the day, and that is the value then ("21:30"). start: what it begins with
      case time(String, start: String?)
      /// the host opens this oracle. The plugin does not learn of it
      case open(String)
      /// the host shows a field, and what was written there is the value then. In the menu of an oracle alone
      case words(String)
    }
    /// (without words the whole row is the button, and its title says what it does. In the menu of an oracle alone)
    public var words: String, deed: Deed, isPrimary = false
  }
  public struct Figure: Equatable, Sendable { public var value: Value, about: String?, ink: Ink? }
  public struct Tick: Equatable, Sendable { public var count: Int, ink: Ink? }
  public struct Row: Equatable, Sendable { public var title: String?, sub: String?, value: Value?, icon: String?, ink: Ink?, agent: String?, button: Button? }
  /// (those of the second line are in Marks.swift; the last two stand on a page alone)
  public enum Part: Equatable, Sendable {
    case text(String, Look, Ink?), numbers([Figure]), ticks([Tick]), rows([Row]), buttons([Button])
    case big(Big), ring([Ring]), chart(Chart), faces([Worn]), steps(Steps)
    case section(Section), table(Table)
    /// Words for the oracle whose menu is open. They stand there whole, and only our own button sends them: what one reads is what is sent
    case say([String])
    /// who stands on the screen of the Mac (place `screen`), and alone there
    case mascot(Mascot)
  }
  public static let mostSay = 12, longestSay = 500
  public var parts: [Part]
  /// the large number over a page
  public var head: Head?
  public init(_ parts: [Part] = [], head: Head? = nil) { (self.parts, self.head) = (parts, head) }

  /// every button that stands in it, those of rows, too
  public var buttons: [Button] { parts.flatMap { p -> [Button] in switch p { case .buttons(let b): b; case .rows(let r): r.compactMap(\.button); case .table(let t): t.all.compactMap(\.button); default: [] } } }
  /// whether the host has something to count
  public var hasClock: Bool {
    func ticks(_ v: Value?) -> Bool { v?.isWords == false }
    return ticks(head?.value) || parts.contains { p in
      switch p {
      case .numbers(let n): n.contains { ticks($0.value) }
      case .rows(let r): r.contains { ticks($0.value) }
      case .big(let b): ticks(b.value)
      case .ring(let r): r.contains { if case .time = $0.fill { true } else { false } }
      case .table(let t): t.all.contains { $0.cells.contains { if case .time = $0.what { true } else { false } } }
      default: false
      }
    }
  }
  /// Is that press one that stands here? The value that goes to the plugin, or nil
  public func takes(_ press: String, _ value: String) -> String? {
    for b in buttons {
      switch b.deed {
      case .press(press, value): return value
      case .time(press, _): if Self.isTime(value) { return value }
      case .words(press): if !value.isEmpty, PluginText.clean(value, most: Self.longestSay, lines: 12) == (value, false) { return value }
      default: continue
      }
    }
    return nil
  }
  /// "more 5, more 15, stop": for the one whose press was refused
  public var pressable: String {
    let all = buttons.compactMap { b in switch b.deed { case .press(let p, let v): v.isEmpty ? p : "\(p) \(v)"; case .time(let p, _): "\(p) with a time like 21:30"; case .words(let p): "\(p) with words"; case .open: nil } }
    return all.isEmpty ? "none" : all.joined(separator: ", ")
  }
  public static func isTime(_ s: String) -> Bool { s.wholeMatch(of: /([01][0-9]|2[0-3]):[0-5][0-9]/) != nil }

  // ── over the wire: the words of the contract, read by the same reader ──
  public init(from d: Decoder) throws { var r = PartsReader(now: Date.now.timeIntervalSince1970, agents: nil, anyAgent: true, place: .page); self = r.read(try JSON(from: d)) ?? Parts() }
  public func encode(to e: Encoder) throws { try json.encode(to: e) }
  public var json: JSON {
    func o(_ pairs: [(String, JSON?)]) -> JSON { .object(Dictionary(uniqueKeysWithValues: pairs.compactMap { k, v in v.map { (k, $0) } })) }
    func s(_ x: String?) -> JSON? { x.map(JSON.string) }
    func time(_ v: Value?) -> [(String, JSON?)] { switch v { case .words(let w)?: [("value", .string(w))]; case .since(let t)?: [("since", .number(Double(t)))]; case .until(let t)?: [("until", .number(Double(t)))]; case nil: [] } }
    func button(_ b: Button) -> JSON {
      let deed: [(String, JSON?)] = switch b.deed { case .press(let p, let v): [("press", .string(p)), ("value", v.isEmpty ? nil : .string(v))]; case .time(let p, let v): [("press", .string(p)), ("ask", .string("time")), ("value", s(v))]; case .open(let a): [("agent", .string(a))]; case .words(let p): [("press", .string(p)), ("ask", .string("words"))] }
      return o([("words", b.words.isEmpty ? nil : .string(b.words)), ("look", b.isPrimary ? .string("primary") : nil)] + deed)
    }
    return o([("head", head?.json), ("parts", .array(parts.map { p in
      switch p {
      case .text(let t, let look, let ink): o([("part", .string("text")), ("text", .string(t)), ("look", look == .body ? nil : .string(look.rawValue)), ("ink", s(ink?.rawValue))])
      case .numbers(let all): o([("part", .string("numbers")), ("all", .array(all.map { o(time($0.value) + [("about", s($0.about)), ("ink", s($0.ink?.rawValue))]) }))])
      case .ticks(let all): o([("part", .string("ticks")), ("all", .array(all.map { o([("count", .number(Double($0.count))), ("ink", s($0.ink?.rawValue))]) }))])
      case .rows(let all): o([("part", .string("rows")), ("all", .array(all.map { r in o(time(r.value) + [("title", s(r.title)), ("sub", s(r.sub)), ("icon", s(r.icon)), ("ink", s(r.ink?.rawValue)), ("agent", s(r.agent)), ("button", r.button.map(button))]) }))])
      case .buttons(let all): o([("part", .string("buttons")), ("all", .array(all.map(button)))])
      case .big(let b): o([("part", .string("big")), ("unit", s(b.unit)), ("about", s(b.about)), ("change", s(b.change)), ("good", b.good.map(JSON.bool)), ("ink", s(b.ink?.rawValue))] + time(b.value))
      case .ring(let all): o([("part", .string("ring")), ("all", .array(all.map(\.json)))])
      case .chart(let c): c.json
      case .faces(let all): o([("part", .string("faces")), ("all", .array(all.map { o([("agent", .string($0.agent)), ("ink", s($0.ink?.rawValue)), ("sub", s($0.sub))]) }))])
      case .mascot(let m): o([("part", .string("mascot")), ("pose", .string(m.pose.rawValue)), ("say", s(m.say)), ("agent", s(m.agent))])
      case .say(let all): o([("part", .string("say")), ("all", .array(all.map(JSON.string)))])
      case .steps(let x): o([("part", .string("steps")), ("title", s(x.title)), ("sub", s(x.sub)), ("all", .array(x.all.map { o([("title", .string($0.title)), ("state", .string($0.state.rawValue))]) }))])
      case .section(let x): o([("part", .string("section")), ("title", .string(x.title)), ("count", x.count.map { .number(Double($0)) }), ("note", s(x.note)), ("half", x.isHalf ? .bool(true) : nil)])
      case .table(let t): o([("part", .string("table")), ("columns", .array(t.columns.map(JSON.string))), ("sort", t.sort.map { .number(Double($0)) }), ("all", .array(t.all.map { l in
        o([("icon", s(l.icon)), ("ink", s(l.ink?.rawValue)), ("cells", .array(l.cells.map(\.json))), ("button", l.button.map(button))]) }))])
      }
    }))])
  }
}
extension Parts.Value { var isWords: Bool { if case .words = self { true } else { false } } }
