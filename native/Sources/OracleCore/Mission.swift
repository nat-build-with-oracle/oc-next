import Foundation

/// What an oracle is after, and how far it is: a mission, its milestones, and the steps of each. It writes that down itself, in one file in its own account:
/// ~/.config/oc-next/missions/solis-oracle.json, called like its repository. The apps read it with every look, as they do its picture, and it goes on to a device. Nothing in it is ever
/// carried out: it is words, and what the person presses goes into its chat as words.
public struct Mission: Codable, Equatable, Sendable {
  public enum State: String, Codable, Sendable { case done, now, next, blocked }
  /// What one can hold a step against: a page to open (https alone), or some lines out of a program, a check or a log
  public struct Proof: Codable, Equatable, Sendable { public var title: String, link: String?, code: String?, at: Double? = nil }
  /// When it began and when it was through, ms. `told`: as its oracle wrote it down. `seen`: when the file said so for the first time, by the clock of the computer it lies on: nobody typed that
  public struct Stamps: Codable, Equatable, Sendable { public var began: Double?, ended: Double?, due: Double? = nil
    /// told: when the person asked for it. seen: when it stood in the file for the first time
    public var asked: Double? = nil, added: Double? = nil
    public init(began: Double? = nil, ended: Double? = nil, due: Double? = nil, asked: Double? = nil, added: Double? = nil) { (self.began, self.ended, self.due, self.asked, self.added) = (began, ended, due, asked, added) } }
  /// (whatever is optional here came later: a Mac's app from before does not send it.) afk: its oracle can do it while the person is away; false: it needs the person. steps: smaller ones in it
  public struct Item: Codable, Equatable, Sendable { public var title: String, state: State, say: String?, detail: String? = nil, proof: [Proof]? = nil, afk: Bool? = nil, steps: [Item]? = nil, told: Stamps? = nil, seen: Stamps? = nil }
  public struct Milestone: Codable, Equatable, Sendable { public var title: String, state: State, say: String?, flow: [Item], steps: [Item], detail: String? = nil, proof: [Proof]? = nil, afk: Bool? = nil, told: Stamps? = nil, seen: Stamps? = nil }
  public struct Ask: Codable, Equatable, Sendable { public var words: String, choices: [String] }
  public var title: String, say: String?, milestones: [Milestone], ask: Ask?
  /// when it was written, ms
  public var at: Double
  public var done: Int { milestones.count { $0.state == .done } }

  static let largest = 32_000
  /// It may be written by hand, and a little differently each time: what can be understood is taken, what is too long is cut, and what is none is left out. nil: there is nothing to show
  public static func read(_ d: Data, at: Double) -> Mission? {
    guard d.count <= largest, let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return nil }
    func words(_ v: Any?, _ most: Int) -> String? {
      guard let s = v as? String else { return nil }
      let plain = String(String.UnicodeScalarView(s.unicodeScalars.map { [.control, .format, .privateUse, .surrogate, .lineSeparator, .paragraphSeparator].contains($0.properties.generalCategory) ? " " : $0 })).split(separator: " ").joined(separator: " ")
      return plain.isEmpty ? nil : plain.count > most ? String(plain.prefix(most - 1)) + "…" : plain
    }
    /// "2026-12-30T22:41:00+07:00". Without its zone it says nothing, and a time after the file was written is none
    func time(_ v: Any?) -> Double? {
      guard let s = v as? String, let d = (try? Date(s, strategy: .iso8601)) ?? (try? Date(s, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true))) else { return nil }
      let ms = d.timeIntervalSince1970 * 1000
      return ms > 1_500_000_000_000 && ms < at + 60_000 ? ms : nil
    }
    func stamps(_ o: [String: Any]) -> Stamps? {
      let b = time(o["began"]), e = time(o["ended"]).flatMap { e in b.map { e >= $0 } ?? true ? e : nil }
      // (when it shall be through may lie ahead, a year at most)
      let due = (o["due"] as? String).flatMap { s in (try? Date(s, strategy: .iso8601)).map { $0.timeIntervalSince1970 * 1000 } }.flatMap { $0 > 1_500_000_000_000 && $0 < at + 366 * 86_400_000 ? $0 : nil }
      let asked = time(o["asked"])
      return b == nil && e == nil && due == nil && asked == nil ? nil : Stamps(began: b, ended: e, due: due, asked: asked)
    }
    /// several lines stay several lines
    func lines(_ v: Any?, _ most: Int) -> String? {
      guard let s = v as? String else { return nil }
      let all = s.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\t", with: "  ").split(separator: "\n", omittingEmptySubsequences: false).map { l in
        String(String.UnicodeScalarView(l.unicodeScalars.filter { ![.control, .format, .privateUse, .surrogate, .lineSeparator, .paragraphSeparator].contains($0.properties.generalCategory) }))
      }.joined(separator: "\n").trimmingCharacters(in: .newlines)
      return all.allSatisfy(\.isWhitespace) ? nil : all.count > most ? String(all.prefix(most - 1)) + "…" : all
    }
    func proofs(_ v: Any?) -> [Proof]? {
      let all = (v as? [Any] ?? []).prefix(6).compactMap { x -> Proof? in
        if let t = words(x, 160) { return Proof(title: t, link: nil, code: nil) }
        guard let o = x as? [String: Any] else { return nil }
        let link = words(o["link"] ?? o["url"], 400).flatMap { l in URL(string: l).flatMap { $0.scheme == "https" && $0.host()?.isEmpty == false && $0.user() == nil ? l : nil } }, code = lines(o["code"], 1200)
        guard let t = words(o["title"], 160) ?? link else { return nil }
        return Proof(title: t, link: link, code: code, at: time(o["at"]))
      }
      return all.isEmpty ? nil : all
    }
    func state(_ o: [String: Any]) -> State {
      if let b = o["done"] as? Bool { return b ? .done : .next }
      switch (o["state"] as? String ?? o["status"] as? String ?? "").lowercased() {
      case "done", "completed", "finished": return .done
      case "now", "doing", "working", "in_progress", "in progress": return .now
      case "blocked", "waiting", "stuck": return .blocked
      default: return .next
      }
    }
    func items(_ v: Any?, _ most: Int, _ long: Int, deep: Bool = false) -> [Item] {
      (v as? [Any] ?? []).prefix(most).compactMap { x in
        if let t = words(x, long) { return Item(title: t, state: .next, say: nil) }
        guard let o = x as? [String: Any], let t = words(o["title"] ?? o["words"], long) else { return nil }
        return Item(title: t, state: state(o), say: words(o["say"], 140), detail: lines(o["detail"], 900), proof: proofs(o["proof"]), afk: o["afk"] as? Bool, steps: deep ? { $0.isEmpty ? nil : $0 }(items(o["steps"], 12, 120)) : nil, told: stamps(o))
      }
    }
    let all = (j["milestones"] as? [Any] ?? []).prefix(20).compactMap { x -> Milestone? in
      if let t = words(x, 90) { return Milestone(title: t, state: .next, say: nil, flow: [], steps: []) }
      guard let o = x as? [String: Any], let t = words(o["title"], 90) else { return nil }
      return Milestone(title: t, state: state(o), say: words(o["say"], 200), flow: items(o["flow"], 8, 24), steps: items(o["steps"], 20, 120, deep: true), detail: lines(o["detail"], 900), proof: proofs(o["proof"]), afk: o["afk"] as? Bool, told: stamps(o))
    }
    guard let title = words(j["title"] ?? j["mission"], 90), !all.isEmpty else { return nil }
    let ask = (j["ask"] as? [String: Any]).flatMap { a in words(a["words"], 200).map { Ask(words: $0, choices: (a["choices"] as? [Any] ?? []).prefix(4).compactMap { words($0, 40) }) } }
    return Mission(title: title, say: words(j["say"], 200), milestones: all, ask: ask, at: at)
  }

  /// Missions one after the other. Whoever writes a new one into the same file loses nothing: the app keeps the one before it
  struct Pages: Codable, Equatable, Sendable {
    var now: Mission, old: [Mission] = []
    static let most = 12
    mutating func turn(to m: Mission) {
      // (another title alone is the same mission by a better name, as long as half of its milestones are still there)
      let had = Set(now.milestones.map(\.title)), same = m.milestones.count { had.contains($0.title) }
      if m.title != now.title, same * 2 <= min(had.count, m.milestones.count) { var x = now; x.ask = nil; old = Array((old + [x]).suffix(Self.most)) }
      now = m
    }
  }
  /// what was seen of one milestone or step: its state, and when the file came that said so first
  struct Mark: Codable, Equatable, Sendable { var state: State, began: Double? = nil, ended: Double? = nil, added: Double? = nil }
  /// With what this app saw itself. log: by the titles on the way to it. What was there when the app read this mission for the first time began and ended at a time that it does not know, and then
  /// it says none
  func seen(_ log: inout [String: Mark]) -> Mission {
    let isFirst = log.isEmpty
    var now: [String: Mark] = [:]
    func look(_ key: String, _ state: State) -> Stamps? {
      var m = log[key] ?? Mark(state: .next)
      if isFirst { m = Mark(state: state) }
      else if m.state != state || log[key] == nil {
        if state == .now, m.began == nil || m.state == .done { m.began = at }
        m.ended = state == .done && (log[key] != nil) ? at : nil
        m.state = state
      }
      if !isFirst, log[key] == nil { m.added = at }
      now[key] = m
      return m.began == nil && m.ended == nil && m.added == nil ? nil : Stamps(began: m.began, ended: m.ended, added: m.added)
    }
    func items(_ all: [Item], _ on: String) -> [Item] { all.map { x in var x = x; let k = on + "\n" + x.title; x.seen = look(k, x.state); x.steps = x.steps.map { items($0, k) }; return x } }
    var m = self
    m.milestones = milestones.map { x in var x = x; x.seen = look(x.title, x.state); x.steps = items(x.steps, x.title); return x }
    log = now
    return m
  }
}
