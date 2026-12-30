import Foundation

/// What an oracle is after, and how far it is: a mission, its milestones, and the steps of each. It writes that down itself, in one file in its own account:
/// ~/.config/oc-next/missions/solis-oracle.json, called like its repository. The apps read it with every look, as they do its picture, and it goes on to a device. Nothing in it is ever
/// carried out: it is words, and what the person presses goes into its chat as words.
public struct Mission: Codable, Equatable, Sendable {
  public enum State: String, Codable, Sendable { case done, now, next, blocked }
  public struct Item: Codable, Equatable, Sendable { public var title: String, state: State, say: String? }
  public struct Milestone: Codable, Equatable, Sendable { public var title: String, state: State, say: String?, flow: [Item], steps: [Item] }
  public struct Ask: Codable, Equatable, Sendable { public var words: String, choices: [String] }
  public var title: String, say: String?, milestones: [Milestone], ask: Ask?
  /// when it was written, ms
  public var at: Double
  public var done: Int { milestones.count { $0.state == .done } }

  static let largest = 16_000
  /// It may be written by hand, and a little differently each time: what can be understood is taken, what is too long is cut, and what is none is left out. nil: there is nothing to show
  public static func read(_ d: Data, at: Double) -> Mission? {
    guard d.count <= largest, let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return nil }
    func words(_ v: Any?, _ most: Int) -> String? {
      guard let s = v as? String else { return nil }
      let plain = String(String.UnicodeScalarView(s.unicodeScalars.map { [.control, .format, .privateUse, .surrogate, .lineSeparator, .paragraphSeparator].contains($0.properties.generalCategory) ? " " : $0 })).split(separator: " ").joined(separator: " ")
      return plain.isEmpty ? nil : plain.count > most ? String(plain.prefix(most - 1)) + "…" : plain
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
    func items(_ v: Any?, _ most: Int, _ long: Int) -> [Item] {
      (v as? [Any] ?? []).prefix(most).compactMap { x in
        if let t = words(x, long) { return Item(title: t, state: .next, say: nil) }
        guard let o = x as? [String: Any], let t = words(o["title"] ?? o["words"], long) else { return nil }
        return Item(title: t, state: state(o), say: words(o["say"], 140))
      }
    }
    let all = (j["milestones"] as? [Any] ?? []).prefix(20).compactMap { x -> Milestone? in
      if let t = words(x, 90) { return Milestone(title: t, state: .next, say: nil, flow: [], steps: []) }
      guard let o = x as? [String: Any], let t = words(o["title"], 90) else { return nil }
      return Milestone(title: t, state: state(o), say: words(o["say"], 200), flow: items(o["flow"], 8, 24), steps: items(o["steps"], 20, 120))
    }
    guard let title = words(j["title"] ?? j["mission"], 90), !all.isEmpty else { return nil }
    let ask = (j["ask"] as? [String: Any]).flatMap { a in words(a["words"], 200).map { Ask(words: $0, choices: (a["choices"] as? [Any] ?? []).prefix(4).compactMap { words($0, 40) }) } }
    return Mission(title: title, say: words(j["say"], 200), milestones: all, ask: ask, at: at)
  }
}
