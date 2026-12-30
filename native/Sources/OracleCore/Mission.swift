import Foundation

/// What an oracle is after, and how far it is: a mission, its milestones, and the steps of each. It writes that down itself, in one file in its own account:
/// ~/.config/oc-next/missions/solis-oracle.json, called like its repository. The apps read it with every look, as they do its picture, and it goes on to a device. Nothing in it is ever
/// carried out: it is words, and what the person presses goes into its chat as words.
public struct Mission: Codable, Equatable, Sendable {
  public enum State: String, Codable, Sendable { case done, now, next, blocked }
  /// What one can hold a step against: a page to open (https alone), or some lines out of a program, a check or a log
  public struct Proof: Codable, Equatable, Sendable { public var title: String, link: String?, code: String? }
  /// (whatever is optional here came later: a Mac's app from before does not send it.) afk: its oracle can do it while the person is away; false: it needs the person. steps: smaller ones in it
  public struct Item: Codable, Equatable, Sendable { public var title: String, state: State, say: String?, detail: String? = nil, proof: [Proof]? = nil, afk: Bool? = nil, steps: [Item]? = nil }
  public struct Milestone: Codable, Equatable, Sendable { public var title: String, state: State, say: String?, flow: [Item], steps: [Item], detail: String? = nil, proof: [Proof]? = nil, afk: Bool? = nil }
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
        return Proof(title: t, link: link, code: code)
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
        return Item(title: t, state: state(o), say: words(o["say"], 140), detail: lines(o["detail"], 900), proof: proofs(o["proof"]), afk: o["afk"] as? Bool, steps: deep ? { $0.isEmpty ? nil : $0 }(items(o["steps"], 12, 120)) : nil)
      }
    }
    let all = (j["milestones"] as? [Any] ?? []).prefix(20).compactMap { x -> Milestone? in
      if let t = words(x, 90) { return Milestone(title: t, state: .next, say: nil, flow: [], steps: []) }
      guard let o = x as? [String: Any], let t = words(o["title"], 90) else { return nil }
      return Milestone(title: t, state: state(o), say: words(o["say"], 200), flow: items(o["flow"], 8, 24), steps: items(o["steps"], 20, 120, deep: true), detail: lines(o["detail"], 900), proof: proofs(o["proof"]), afk: o["afk"] as? Bool)
    }
    guard let title = words(j["title"] ?? j["mission"], 90), !all.isEmpty else { return nil }
    let ask = (j["ask"] as? [String: Any]).flatMap { a in words(a["words"], 200).map { Ask(words: $0, choices: (a["choices"] as? [Any] ?? []).prefix(4).compactMap { words($0, 40) }) } }
    return Mission(title: title, say: words(j["say"], 200), milestones: all, ask: ask, at: at)
  }
}
