import Foundation

// The parts that make a tile alive (big, ring, chart, faces, steps), those that make a page (head, section, table), and their reader. Lengths are counted so that they fit in the
// smallest shape, in Thai, too. What moves when they change is found by whoever draws them: a plugin has no word for it.

extension Parts {
  /// one number in large letters. change: "+3.1 on yesterday"; a + or − at its start is drawn as an arrow, and good says whether that is good
  public struct Big: Equatable, Sendable { public var value: Value, unit: String?, about: String?, change: String?, good: Bool?, ink: Ink? }
  /// show: the words inside it, else its percent. short: one word under them; about, sub: what it means, where there is room beside it
  public struct Ring: Equatable, Sendable {
    public enum Fill: Equatable, Sendable { case part(Double, of: Double), time(from: Int, until: Int) }
    public var fill: Fill, show: String?, short: String?, about: String?, sub: String?, ink: Ink?
    /// 0 to 1. One that counts a time is full at its start and empty at its end
    public func share(_ now: Date) -> Double {
      switch fill { case .part(let v, let of): min(1, max(0, v / of)); case .time(let a, let b): min(1, max(0, (Double(b) - now.timeIntervalSince1970) / Double(b - a))) }
    }
  }
  /// now: which of them is the last that was measured; those after it are expected, and pale. line: one that must not be crossed
  public struct Chart: Equatable, Sendable {
    public enum Look: String, CaseIterable, Sendable { case bars, line, squares }
    /// value nil: nobody measured it
    public struct Point: Equatable, Sendable { public var value: Double?, about: String? }
    public struct Limit: Equatable, Sendable { public var value: Double, ink: Ink? }
    public var look: Look, ink: Ink?, low: Double, top: Double, now: Int?, line: Limit?, all: [Point]
    /// how high it stands between low and top, 0 to 1
    public func height(_ v: Double) -> Double { min(1, max(0, (v - low) / (top - low))) }
  }
  public struct Worn: Equatable, Sendable { public var agent: String, ink: Ink?, sub: String? }
  public struct Steps: Equatable, Sendable {
    public enum State: String, CaseIterable, Sendable { case done, now, no, next }
    public struct Step: Equatable, Sendable { public var title: String, state: State }
    public var title: String?, sub: String?, all: [Step]
    init(title: String?, sub: String?, all: [Step]) { (self.title, self.sub, self.all) = (title, sub, all) }
    /// where it is: the one that runs or failed, else the last that is done, else the first
    public var at: Step { all.first { $0.state == .now || $0.state == .no } ?? all.last { $0.state == .done } ?? all[0] }
  }
  /// begins a box; what follows lies in it until the next one. half: beside its neighbour that is half, too, from 600 points on
  public struct Section: Equatable, Sendable { public var title: String, count: Int?, note: String?, isHalf: Bool }
  public struct Table: Equatable, Sendable {
    public struct Cell: Equatable, Sendable {
      public enum What: Equatable, Sendable { case words(String), number(Double), time(Value) }
      public var what: What, ink: Ink?
    }
    /// cells: as many as there are columns; the first is its name
    public struct Line: Equatable, Sendable {
      public var icon: String?, ink: Ink?, cells: [Cell], button: Button?
      init(icon: String?, ink: Ink?, cells: [Cell], button: Button?) { (self.icon, self.ink, self.cells, self.button) = (icon, ink, cells, button) }
    }
    public var columns: [String], sort: Int?, all: [Line]
    /// stands at the right: every cell in it that says something is a number
    public func isNumbers(_ column: Int) -> Bool { let c = all.map { $0.cells[column].what }.filter { $0 != .words("") }; return !c.isEmpty && c.allSatisfy { if case .number = $0 { true } else { false } } }
    /// The lines in the order of a column, without asking the plugin. Times stand by the time itself; what is empty stands last, whichever way
    public func sorted(by column: Int, down: Bool) -> [Line] {
      func key(_ l: Line) -> (Int, Double, String) {
        switch l.cells[column].what { case .number(let n): (0, n, ""); case .time(.since(let t)), .time(.until(let t)): (0, Double(t), ""); case .words(""), .time(.words): (2, 0, ""); case .words(let w): (1, 0, w) }
      }
      return all.enumerated().sorted { a, b in
        let (x, y) = (key(a.element), key(b.element))
        if x.0 != y.0 { return x.0 < y.0 }
        if x.1 != y.1 { return down ? x.1 > y.1 : x.1 < y.1 }
        let o = x.2.localizedStandardCompare(y.2)
        return o == .orderedSame ? a.offset < b.offset : (o == .orderedAscending) != down
      }.map(\.element)
    }
  }
  /// what stands where the page has "38 sessions". ink colours sub
  public struct Head: Equatable, Sendable { public var value: Value, unit: String?, about: String?, sub: String?, ink: Ink? }

  /// 2140 is "2,140", 0.25 is "0.25": how a number of a table is written
  public static func said(_ n: Double) -> String { n.formatted(.number.grouping(.automatic).precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US_POSIX"))) }
}

// ── the same words again, for the wire ──
private func object(_ pairs: [(String, JSON?)]) -> JSON { .object(Dictionary(uniqueKeysWithValues: pairs.compactMap { k, v in v.map { (k, $0) } })) }
private func words(_ s: String?) -> JSON? { s.map(JSON.string) }
extension Parts.Value {
  var field: (String, JSON?) { switch self { case .words(let w): ("value", .string(w)); case .since(let t): ("since", .number(Double(t))); case .until(let t): ("until", .number(Double(t))) } }
}
extension Parts.Value { public var word: (String, JSON) { (field.0, field.1 ?? .null) } }
extension Parts.Head { var json: JSON { object([value.field, ("unit", words(unit)), ("about", words(about)), ("sub", words(sub)), ("ink", words(ink?.rawValue))]) } }
extension Parts.Ring {
  var json: JSON {
    let f: [(String, JSON?)] = switch fill { case .part(let v, let of): [("value", .number(v)), ("of", .number(of))]; case .time(let a, let b): [("from", .number(Double(a))), ("until", .number(Double(b)))] }
    return object(f + [("show", words(show)), ("short", words(short)), ("about", words(about)), ("sub", words(sub)), ("ink", words(ink?.rawValue))])
  }
}
extension Parts.Chart {
  var json: JSON {
    object([("part", .string("chart")), ("look", .string(look.rawValue)), ("ink", words(ink?.rawValue)), ("low", .number(low)), ("top", .number(top)), ("now", now.map { .number(Double($0)) }),
      ("line", line.map { object([("value", .number($0.value)), ("ink", words($0.ink?.rawValue))]) }), ("all", .array(all.map { object([("value", $0.value.map(JSON.number)), ("about", words($0.about))]) }))])
  }
}
extension Parts.Table.Cell {
  var json: JSON {
    switch what {
    case .words(let w): ink == nil ? .string(w) : object([("value", .string(w)), ("ink", words(ink?.rawValue))])
    case .number(let n): ink == nil ? .number(n) : object([("value", .number(n)), ("ink", words(ink?.rawValue))])
    case .time(let t): object([t.field, ("ink", words(ink?.rawValue))])
    }
  }
}

extension Parts {
  /// A figure that stands on the screen. How it gets from one pose to the next is no matter of the plugin (MascotMind.swift)
  public struct Mascot: Equatable, Sendable {
    public enum Pose: String, CaseIterable, Sendable { case calls, works, sleeps, idle, cheers }
    /// say: what stands in its bubble; agent: whose chat a press opens
    public var pose: Pose, say: String?, agent: String?
    public init(_ pose: Pose, say: String? = nil, agent: String? = nil) { (self.pose, self.say, self.agent) = (pose, say, agent) }
  }
}

// ── the reader ──
extension PartsReader {
  mutating func mark(_ kind: String, _ o: [String: JSON], _ at: String) -> Parts.Part? {
    switch kind {
    case "big":
      fields(o, ["part", "value", "since", "until", "unit", "about", "change", "good", "ink"], at)
      guard let v = value(o, at, most: 9) else { no("\(at): a big needs \"value\", \"since\" or \"until\""); return nil }
      return .big(Parts.Big(value: v, unit: words(o, "unit", at, most: 6), about: words(o, "about", at, most: 28), change: words(o, "change", at, most: 28), good: yes(o, "good", at), ink: one(o, "ink", at)))
    case "ring":
      fields(o, ["part", "all"], at)
      let all = list(o, at, kind, 2).compactMap { ring($1, "\(at).all[\($0)]") }
      return all.isEmpty ? nil : .ring(all)
    case "chart": return chart(o, at)
    case "faces":
      fields(o, ["part", "all"], at)
      let all = list(o, at, kind, 8).compactMap { i, x -> Parts.Worn? in
        let at = "\(at).all[\(i)]"
        guard let o = object(x, at) else { return nil }
        fields(o, ["agent", "ink", "sub"], at)
        guard let a = agent(o, at) else { if o["agent"] == nil { no("\(at): a face needs \"agent\"") }; return nil }
        return Parts.Worn(agent: a, ink: one(o, "ink", at), sub: words(o, "sub", at, most: 28))
      }
      return all.isEmpty ? nil : .faces(all)
    case "steps":
      fields(o, ["part", "title", "sub", "all"], at)
      let all = list(o, at, kind, 6).compactMap { i, x -> Parts.Steps.Step? in
        let at = "\(at).all[\(i)]"
        guard let o = object(x, at) else { return nil }
        fields(o, ["title", "state"], at)
        guard let t = words(o, "title", at, most: 14), !t.isEmpty else { no("\(at): a step needs \"title\""); return nil }
        return Parts.Steps.Step(title: t, state: one(o, "state", at) ?? .next)
      }
      guard all.count > 1 else { no("\(at).all: a way has 2 to 6 steps"); return nil }
      return .steps(Parts.Steps(title: words(o, "title", at, most: 28), sub: words(o, "sub", at, most: 28), all: all))
    case "section":
      fields(o, ["part", "title", "count", "note", "half"], at)
      guard let t = words(o, "title", at, most: 40), !t.isEmpty else { no("\(at): a section needs \"title\""); return nil }
      let n = number(o, "count", at)
      if let n, n != n.rounded() || n < 0 || n > 1_000_000 { no("\(at).count: \(o["count"]!.kind) where a whole number is wanted") }
      return .section(Parts.Section(title: t, count: n.flatMap { $0 == $0.rounded() && $0 >= 0 && $0 <= 1_000_000 ? Int($0) : nil }, note: words(o, "note", at, most: 40), isHalf: yes(o, "half", at) ?? false))
    case "mascot":
      fields(o, ["part", "pose", "say", "agent"], at)
      let say = words(o, "say", at, most: PluginAnswer.mostSay)?.trimmingCharacters(in: .whitespaces)
      return .mascot(Parts.Mascot(one(o, "pose", at) ?? .idle, say: say?.isEmpty == false ? say : nil, agent: agent(o, at)))
    default: return table(o, at)
    }
  }
  mutating func head(_ j: JSON, _ at: String) -> Parts.Head? {
    guard let o = object(j, at) else { return nil }
    fields(o, ["value", "since", "until", "unit", "about", "sub", "ink"], at)
    guard let v = value(o, at, most: 9) else { no("\(at): it needs \"value\", \"since\" or \"until\""); return nil }
    return Parts.Head(value: v, unit: words(o, "unit", at, most: 6), about: words(o, "about", at, most: 28), sub: words(o, "sub", at, most: 28), ink: one(o, "ink", at))
  }
  private mutating func ring(_ j: JSON, _ at: String) -> Parts.Ring? {
    guard let o = object(j, at) else { return nil }
    fields(o, ["value", "of", "from", "until", "show", "short", "about", "sub", "ink"], at)
    let fill: Parts.Ring.Fill
    if o["from"] != nil || o["until"] != nil {
      for k in ["value", "of"] where o[k] != nil { no("\(at).\(k): a ring counts a time, or says how much of what; not both") }
      guard let a = time(o, "from", at), let b = time(o, "until", at), b > a else { no("\(at): a ring that counts a time needs \"from\" and a later \"until\""); return nil }
      fill = .time(from: a, until: b)
    } else {
      let of = number(o, "of", at) ?? 100
      guard let v = number(o, "value", at), of > 0 else { no("\(at): a ring needs \"value\", from 0 to \"of\" (100 when it is not said), or \"from\" and \"until\""); return nil }
      if v < 0 || v > of { no("\(at).value: \(o["value"]!.kind) is not between 0 and \(Parts.said(of)), and is drawn empty or full") }
      fill = .part(min(of, max(0, v)), of: of)
    }
    return Parts.Ring(fill: fill, show: words(o, "show", at, most: 6), short: words(o, "short", at, most: 10), about: words(o, "about", at, most: 28), sub: words(o, "sub", at, most: 28), ink: one(o, "ink", at))
  }
  private mutating func chart(_ o: [String: JSON], _ at: String) -> Parts.Part? {
    fields(o, ["part", "look", "ink", "low", "top", "now", "line", "all"], at)
    let all = list(o, at, "chart", 84).compactMap { i, x -> Parts.Chart.Point? in
      let at = "\(at).all[\(i)]"
      guard let o = object(x, at) else { return nil }
      fields(o, ["value", "about"], at)
      return Parts.Chart.Point(value: number(o, "value", at), about: words(o, "about", at, most: 8))
    }
    let known = all.compactMap(\.value)
    guard let least = known.min(), let most = known.max() else { no("\(at).all: a chart has 1 to 84 values, and one of them at least is a number"); return nil }
    // (nothing said: from nothing to the largest)
    let low = number(o, "low", at) ?? min(0, least)
    var top = number(o, "top", at) ?? most
    if top <= low { if o["top"] != nil { no("\(at).top: it has to be more than low, \(Parts.said(low))") }; top = max(most, low + 1) }
    var now = number(o, "now", at)
    if let n = now, n != n.rounded() || n < 0 || n >= Double(all.count) { no("\(at).now: \(o["now"]!.kind); it says which one is the last that was measured, 0 to \(all.count - 1)"); now = nil }
    var line: Parts.Chart.Limit?
    if let l = o["line"], !l.isNull, let x = object(l, "\(at).line") { fields(x, ["value", "ink"], "\(at).line"); line = number(x, "value", "\(at).line").map { Parts.Chart.Limit(value: $0, ink: one(x, "ink", "\(at).line")) } }
    return .chart(Parts.Chart(look: one(o, "look", at) ?? .bars, ink: one(o, "ink", at), low: low, top: top, now: now.map { Int($0) }, line: line, all: all))
  }
  private mutating func table(_ o: [String: JSON], _ at: String) -> Parts.Part? {
    fields(o, ["part", "columns", "sort", "all"], at)
    let columns = (o["columns"]?.array ?? []).prefix(6).enumerated().map { i, c in words(["c": c], "c", "\(at).columns[\(i)]", most: 20) ?? "" }, n = columns.count
    guard n > 1 else { no("\(at).columns: a table has 2 to 6, each with its name"); return nil }
    if o["columns"]!.array!.count > 6 { no("\(at).columns: \(o["columns"]!.array!.count), only the first 6 are kept") }
    var sort = number(o, "sort", at)
    if let s = sort, s != s.rounded() || s < 0 || s >= Double(n) { no("\(at).sort: \(o["sort"]!.kind); a column, 0 to \(n - 1)"); sort = nil }
    let all = list(o, at, "table", 200).compactMap { i, x -> Parts.Table.Line? in
      let at = "\(at).all[\(i)]"
      guard let o = object(x, at) else { return nil }
      fields(o, ["icon", "ink", "cells", "button"], at)
      guard let c = o["cells"]?.array, !c.isEmpty else { no("\(at): a line needs a list called \"cells\""); return nil }
      if c.count != n { no("\(at).cells: \(c.count) where there are \(n) columns") }
      // (one that is missing is empty)
      let cells = (0..<n).map { k in k < c.count ? cell(c[k], "\(at).cells[\(k)]") : Parts.Table.Cell(what: .words(""), ink: nil) }
      return Parts.Table.Line(icon: icon(o, at), ink: one(o, "ink", at), cells: cells, button: o["button"].flatMap { $0.isNull ? nil : button($0, "\(at).button", hasLook: false) })
    }
    return .table(Parts.Table(columns: columns, sort: sort.map { Int($0) }, all: all))
  }
  private mutating func cell(_ j: JSON, _ at: String) -> Parts.Table.Cell {
    func plain(_ v: JSON) -> Parts.Table.Cell.What? { if let n = v.number, n.isFinite { .number(n) } else { nil } }
    if case .object(let o) = j {
      fields(o, ["value", "since", "until", "ink"], at)
      let ink: Parts.Ink? = one(o, "ink", at)
      if let v = o["value"], let n = plain(v) { return Parts.Table.Cell(what: n, ink: ink) }
      switch value(o, at, most: 60) { case .words(let w)?: return Parts.Table.Cell(what: .words(w), ink: ink); case let t?: return Parts.Table.Cell(what: .time(t), ink: ink); case nil: return Parts.Table.Cell(what: .words(""), ink: ink) }
    }
    return Parts.Table.Cell(what: plain(j) ?? .words(words(["value": j], "value", at, most: 60) ?? ""), ink: nil)
  }
  // ── fields ──
  private mutating func list(_ o: [String: JSON], _ at: String, _ kind: String, _ most: Int) -> [(Int, JSON)] {
    guard let a = o["all"]?.array else { no("\(at).all: \(kind) needs a list called \"all\""); return [] }
    if a.count > most { no("\(at).all: \(a.count), only the first \(most) are kept") }
    return Array(a.prefix(most).enumerated()).map { ($0.offset, $0.element) }
  }
  private mutating func number(_ o: [String: JSON], _ k: String, _ at: String) -> Double? {
    guard let v = o[k], !v.isNull else { return nil }
    if let n = v.number, n.isFinite, abs(n) < 1e12 { return n }
    no("\(at).\(k): \(v.kind) where a number is wanted")
    return nil
  }
  private mutating func yes(_ o: [String: JSON], _ k: String, _ at: String) -> Bool? {
    guard let v = o[k], !v.isNull else { return nil }
    if case .bool(let b) = v { return b }
    no("\(at).\(k): \(v.kind) where true or false is wanted")
    return nil
  }
}
