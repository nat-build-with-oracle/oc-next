import Foundation

// One call of a plugin: what goes in, and what may come out. The three calls are `tool`, `view` and `press`

/// an oracle as a plugin sees it. Its id is made for this plugin alone; since: when this state began, nil when the app does not know it
public struct PluginAgent: Equatable, Sendable {
  public enum State: String, CaseIterable, Sendable { case waiting, working, finished, free }
  public var id: String, name: String, state: State, computer: String, since: Int?
  public init(id: String, name: String, state: State, computer: String, since: Int? = nil) { (self.id, self.name, self.state, self.computer, self.since) = (id, name, state, computer, since) }
  public var json: JSON { .object(["id": .string(id), "name": .string(name), "state": .string(state.rawValue), "computer": .string(computer)].merging(since.map { ["since": .number(Double($0))] } ?? [:]) { a, _ in a }) }
}
/// an open note, in the person's own words
public struct PluginTask: Equatable, Sendable {
  public var id: String, text: String, state: String
  public init(id: String, text: String, state: String) { (self.id, self.text, self.state) = (id, text, state) }
  public var json: JSON { .object(["id": .string(id), "text": .string(text), "state": .string(state)]) }
}
/// the one whose menu is open, as a plugin sees it, and only while that is open. about: what it works on, a few words. made: this plugin came from it, or it brought the last thing to it
public struct PluginOracle: Equatable, Sendable {
  public var agent: PluginAgent, team: String, about: String?, made: Bool
  public init(_ agent: PluginAgent, team: String, about: String? = nil, made: Bool = false) { (self.agent, self.team, self.about, self.made) = (agent, team, about, made) }
  public var json: JSON { guard case .object(let o) = agent.json else { return .null }; return .object(o.merging(["team": .string(team), "made": .bool(made)].merging(about.map { ["about": .string($0)] } ?? [:]) { a, _ in a }) { a, _ in a }) }
}
/// The person wants to be reminded of one: at a time, or when it has finished. isDue: it has come, and they have not looked yet
public struct PluginRemind: Codable, Equatable, Sendable {
  /// seconds since 1970; nil: when it has finished
  public var at: Int?, isDue = false
  public init(at: Int?, isDue: Bool = false) { (self.at, self.isDue) = (at, isDue) }
  public var json: JSON { .object((at.map { ["at": .number(Double($0))] } ?? ["when": .string("finished")]).merging(isDue ? ["due": .bool(true)] : [:]) { a, _ in a }) }
  public static let least = 60, most = 7 * 86400
}
/// everything a plugin could be told at this moment. It gets of it what it was granted
public struct PluginWorld: Sendable {
  public var now: Date, zone: TimeZone, lang: String, agents: [PluginAgent], tasks: [PluginTask]
  /// whose menu is open, and what the person asked to be reminded of there. Only in the place `oracle`
  public var oracle: PluginOracle?, remind: PluginRemind?
  public init(now: Date = .now, zone: TimeZone = .current, lang: String, agents: [PluginAgent] = [], tasks: [PluginTask] = []) { (self.now, self.zone, self.lang, self.agents, self.tasks) = (now, zone, lang, agents, tasks) }
  /// the fields that every call has
  public func fields(_ wants: Set<Want>, _ granted: Set<Want>, _ store: JSON?) -> [String: JSON] {
    let f = DateFormatter()
    (f.calendar, f.locale, f.timeZone) = (Calendar(identifier: .gregorian), Locale(identifier: "en_US_POSIX"), zone)
    func said(_ s: String) -> JSON { f.dateFormat = s; return .string(f.string(from: now)) }
    var o: [String: JSON] = ["api": .number(1), "now": .number(now.timeIntervalSince1970.rounded(.down)), "day": said("yyyy-MM-dd"), "clock": said("HH:mm"), "zone": .number(Double(zone.secondsFromGMT(for: now) / 60)), "lang": .string(lang)]
    if let store { o["store"] = store }
    if granted.contains(.agents) { o["agents"] = .array(agents.map(\.json)) }
    if granted.contains(.tasks) { o["tasks"] = .array(tasks.map(\.json)) }
    if granted.contains(.oracle), let oracle { o["oracle"] = oracle.json }
    if granted.contains(.remind), oracle != nil { o["remind"] = remind?.json ?? .null }
    let without = wants.subtracting(granted).sorted()
    if !without.isEmpty { o["without"] = .array(without.map { .string($0.rawValue) }) }
    return o
  }
}

/// What a plugin keeps, and what it was allowed to see when it wrote that. When one of these is taken back, the store goes with it: it may hold what was read then. (`note` and `remind` show it nothing)
/// own: beside that what it keeps for each oracle alone, by the id it knows it by
public struct PluginStore: Equatable, Sendable, Codable {
  public var store: JSON?, under: [Want], own: [String: JSON]?
  public init(_ store: JSON? = nil, under: Set<Want> = [], own: [String: JSON]? = nil) { (self.store, self.under, self.own) = (store, under.filter(\.shows).sorted(), own?.isEmpty == true ? nil : own) }
  public static let most = 256 << 10, mostOwn = 8 << 10
  /// as it lies in a file: the same store is the same bytes
  public var data: Data { let e = JSONEncoder(); e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]; return (try? e.encode(self)) ?? Data() }
  public func allowed(_ granted: Set<Want>) -> PluginStore { Set(under).filter(\.shows).isSubset(of: granted) ? self : PluginStore() }
}

public struct PluginLimits: Codable, Sendable {
  /// steps of the program; milliseconds of a processor's time, and on the clock; bytes of memory, and of the answer
  public var steps: UInt64, time: Int, clock: Int, memory: Int, answer: Int
  public init(steps: UInt64, time: Int, clock: Int, memory: Int = 64 << 20, answer: Int) { (self.steps, self.time, self.clock, self.memory, self.answer) = (steps, time, clock, memory, answer) }
  public static let look = PluginLimits(steps: 50_000_000, time: 2000, clock: 4000, answer: 64 << 10), tool = PluginLimits(steps: 500_000_000, time: 5000, clock: 10_000, answer: 256 << 10)
}
/// what a call took
public struct PluginCost: Codable, Sendable, Equatable { public var steps: UInt64 = 0, ms: Double = 0, memory = 0; public init() {} }

/// a call that ended with nothing
public struct PluginStop: Error, CustomStringConvertible, Sendable, Equatable {
  /// busy: the Mac had no time for it. runner: the process around it has ended by itself
  public enum Kind: String, Codable, Sendable { case imports, exports, steps, time, busy, memory, trap, answer, runner }
  public var kind: Kind
  public var why: String
  /// where in the program it was, for the one who writes it
  public var trace: [String] = []
  public init(_ kind: Kind, _ why: String, _ trace: [String] = []) { (self.kind, self.why, self.trace) = (kind, why, trace) }
  /// a mistake of the plugin. Three in a row, and it is switched off
  public var counts: Bool { kind != .busy }
  /// it broke more than itself: switched off at once
  public var isGrave: Bool { kind == .runner }
  public var description: String { "stopped (\(kind.rawValue)): " + ([why] + trace).joined(separator: "\n  ") }
}

/// What came out of a call, looked at. left: what was in it and has no place there
public struct PluginAnswer: Sendable {
  public private(set) var out: JSON?, no: String?, view: Parts?
  /// for a guest: the one value it is handed, and the presses it may say with a value of its own
  public private(set) var guest: JSON?, presses: Set<String> = []
  /// nil: nothing said about it; .some(nil): empty it
  public private(set) var store: JSON??
  /// the same of what it keeps for the one whose menu is open; and when the person wants to be reminded of that one. .some(nil): not any more
  public private(set) var own: JSON??, remind: PluginRemind??
  /// what it wants written down, and what does not come true of its wishes
  public private(set) var notes: [String] = [], notDone: [JSON] = [], left: [String] = []
  /// One line that stands beside the face of whoever called the tool, for four seconds. It is kept nowhere
  public private(set) var say: String?
  /// the number on its icon, 0 to 99; 0 takes it away. nil: nothing said about it
  public private(set) var badge: Int?
  public static let mostSay = 48

  public init(tool d: Data) throws {
    let o = try Self.object(d, ["out", "no", "store", "do", "say", "badge"], &left)
    if let n = o["no"], !n.isNull { no = PluginText.clean(n.string.map(JSON.string) ?? .string(n.text)).string }
    if no == nil { out = PluginText.clean(o["out"] ?? .null) }
    if no == nil, o["out"] == nil { left.append("no \"out\" and no \"no\": the agent gets null") }
    if o["do"] != nil { left.append("do: only a press can wish for something"); notDone = [Self.undone("do", "only a press can wish for something")] }
    if let v = o["say"], !v.isNull {
      let c = PluginText.clean(v.string ?? "", most: Self.mostSay)
      if v.string == nil { left.append("say: \(v.kind) where words are wanted") } else if c.cut { left.append("say: up to \(Self.mostSay) characters, the rest is cut") }
      say = c.text.trimmingCharacters(in: .whitespaces).isEmpty ? nil : c.text
    }
    badge = Self.badge(o, &left)
    store = try Self.store(o)
  }
  private static func badge(_ o: [String: JSON], _ left: inout [String]) -> Int? {
    guard let v = o["badge"], !v.isNull else { return nil }
    guard let n = v.number, n == n.rounded(), n >= 0 else { left.append("badge: \(v.kind) where a whole number from 0 to 99 is wanted"); return nil }
    return Int(min(99, n))
  }
  public init(view d: Data, now: Date, agents: Set<String>?, place: PluginPlace = .tile, isRow: Bool = false, hasIcon: @escaping (String) -> Bool) throws {
    let o = try Self.object(d, ["view", "guest", "presses"], &left, ["store": "looking at something changes nothing. Only tool and press give back a store", "do": "looking at something changes nothing. Only a press can wish for something", "badge": "only tool and press set the number on its icon"])
    let right = isRow ? PluginStop(.answer, "a line of the menu answers {\"view\": {\"value\": \"2 h 10\"}} or {\"view\": null}") : PluginStop(.answer, "a view answers {\"view\": {\"parts\": […]}} or {\"view\": null}")
    guard let v = o["view"] else { throw right }
    if let g = o["guest"], !g.isNull { guest = PluginText.clean(g) }
    if let p = o["presses"], !p.isNull {
      presses = Set((p.array ?? []).prefix(Self.mostPresses).compactMap(\.string).filter { !$0.isEmpty && $0.count <= Self.longestPress })
      if presses.count != p.array?.count { left.append("presses: up to \(Self.mostPresses) names of \(Self.longestPress) letters, those a guest may say with a value of its own") }
    }
    if v.isNull { return }
    var r = PartsReader(now: now.timeIntervalSince1970, agents: agents, place: place, hasIcon: hasIcon)
    if isRow { view = r.line(v); left += r.left; return }
    guard let p = r.read(v) else { throw right }
    left += r.left
    // (a frame with nothing in it says nothing)
    view = p.parts.isEmpty && p.head == nil ? nil : p
  }
  /// oracle: it was pressed in the menu of one, so there is somebody to keep something for, and to be reminded of. now: seconds since 1970
  public init(press d: Data, granted: Set<Want>, oracle: Bool = false, now: Double = 0) throws {
    let o = try Self.object(d, ["store", "do", "badge"] + (oracle ? ["own"] : []), &left, ["own": "there is no menu of an oracle here"])
    store = try Self.store(o)
    if granted.contains(.oracle) { own = try Self.store(o, "own") } else if o["own"] != nil, oracle { left.append("own: it needs the permission \"oracle\"") }
    badge = Self.badge(o, &left)
    guard let w = o["do"], !w.isNull else { return }
    guard let all = w.array else { left.append("do: a list of wishes: [{ \"note\": \"words\" }]"); return }
    if all.count > 5 { left.append("do: \(all.count) wishes, only the first 5 are looked at") }
    for x in all.prefix(5) {
      if case .object(let one) = x, one.count == 1, let r = one["remind"] {
        guard oracle else { notDone.append(Self.undone("remind", "there is no menu of an oracle here")); continue }
        guard granted.contains(.remind) else { notDone.append(Self.undone("remind", "not granted")); continue }
        if r == .null { remind = .some(nil) } else if r["when"] == .string("finished") { remind = .some(PluginRemind(at: nil)) }
        else if let n = r["in"]?.number, n == n.rounded(), n >= Double(PluginRemind.least), n <= Double(PluginRemind.most) { remind = .some(PluginRemind(at: Int(now + n))) }
        else { notDone.append(Self.undone("remind", "{ \"in\": 600 } (\(PluginRemind.least) to \(PluginRemind.most) seconds), { \"when\": \"finished\" } or null")) }
        continue
      }
      guard case .object(let one) = x, one.count == 1, let words = one["note"]?.string else { notDone.append(Self.undone(x["note"] == nil ? PluginText.short(x.text) : "note", "not known; there is { \"note\": \"words\" }" + (oracle ? " and { \"remind\": { \"in\": 600 } }" : ""))); continue }
      guard granted.contains(.note) else { notDone.append(Self.undone("note", "not granted")); continue }
      let c = PluginText.clean(words, most: 2000, lines: 20).text.trimmingCharacters(in: .whitespacesAndNewlines)
      if c.isEmpty { notDone.append(Self.undone("note", "it has no words")) } else { notes.append(c) }
    }
  }
  private static func undone(_ wish: String, _ why: String) -> JSON { .object(["wish": .string(wish), "why": .string(why)]) }
  private static func object(_ d: Data, _ known: [String], _ left: inout [String], _ besides: [String: String] = [:]) throws -> [String: JSON] {
    let j: JSON
    do { j = try JSON.read(d) } catch { throw PluginStop(.answer, "its answer is no JSON: \(error)") }
    guard case .object(let o) = j else { throw PluginStop(.answer, "its answer is \(j.kind), not an object") }
    for k in o.keys.sorted() where !known.contains(k) { left.append(besides[k].map { "\(k): \($0)" } ?? "nothing is called \"\(PluginText.short(k))\"; an answer here has \(known.joined(separator: ", "))") }
    return o
  }
  private static func store(_ o: [String: JSON], _ name: String = "store") throws -> JSON?? {
    guard let s = o[name] else { return nil }
    guard s.data.count <= (name == "own" ? PluginStore.mostOwn : PluginStore.most) else { throw PluginStop(.answer, name == "own" ? "what it keeps for one oracle is larger than 8 KB" : "its store is larger than 256 KB") }
    return .some(s.isNull ? nil : s)
  }
}

/// What an agent gets back is always in this envelope, so that no plugin can speak as the host. The first word tells: error, from
public enum PluginEnvelope {
  public static func said(_ id: String, _ a: PluginAnswer) -> JSON {
    var o: [String: JSON] = ["from": .string("plugin \(id)")]
    if let n = a.no { o["no"] = .string(n) } else { o["out"] = a.out ?? .null }
    if !a.notDone.isEmpty { o["not_done"] = .array(a.notDone) }
    return .object(o)
  }
  public static func pressed(_ id: String, _ a: PluginAnswer) -> JSON {
    var o: [String: JSON] = ["from": .string("plugin \(id)"), "ok": .bool(true)]
    if !a.notes.isEmpty { o["written"] = .array(a.notes.map(JSON.string)) }
    if !a.notDone.isEmpty { o["not_done"] = .array(a.notDone) }
    return .object(o)
  }
  public static func error(_ e: Error) -> JSON { .object(["error": .string(String(describing: e))]) }
}
