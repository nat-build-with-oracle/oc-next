import Foundation
import OracleShare

/// `ShareTry --friend LINK`: the friend's side by itself, for a check from outside. It asks to come in, and says what stands there, a line each: `CODE 123456`, `ROW by: words` for every message
/// (again when it has changed), `OVER why`. A line on its standard input is something they would like to say. It ends when the visit does.
/// Beside that it says `HEAD Solis of Nat, for Kim`, `NOW works, may suggest`, `QUIET away` when nobody answers, and `FATE sent: words` of what they have said; and it does what stands behind a colon:
/// `:types`, `:behind` (another app comes before this one), `:back`, `:older`, `:leave`
@MainActor enum Friend {
  static func comes(_ said: String) async -> Never {
    guard let l = ShareLink(said) else { print("NO LINK"); exit(2) }
    let v = ShareVisit(l), f = v.friend
    Thread.detachNewThread { while let words = readLine() { if !words.isEmpty { Task { @MainActor in does(words, v) } } } }
    // (one that was forgotten ends by itself)
    Task { try? await Task.sleep(for: .seconds(900)); print("LATE"); exit(3) }
    v.asks()
    var was = ["QUIET": "no"], rows: [Int: ShareRow] = [:]
    func says(_ what: String, _ words: String, as key: String? = nil) { if was[key ?? what] != words { was[key ?? what] = words; print("\(what) \(words)") } }
    while true {
      if case .door(let c?) = v.stand { says("CODE", c) }
      if v.stand == .inside, !f.host.isEmpty {
        says("HEAD", "\(f.chat) of \(f.host), for \(f.me)")
        says("NOW", ([f.mood.rawValue] + (f.rests ? ["rests"] : []) + [f.isFree ? "writes" : f.suggests ? "may suggest" : "looks on"] + (f.isDirect ? ["direct"] : [])).joined(separator: ", "))
      }
      says("QUIET", v.quiet.map { q in switch q { case .noNet: "noNet"; case .away: "away"; case .full: "full" } } ?? "no")
      for r in f.rows where rows[r.n] != r { rows[r.n] = r; print("ROW \(r.by): \(r.text.replacing("\n", with: " "))") }
      for m in f.mine { says("FATE", "\(m.fate): \(m.text.replacing("\n", with: " "))", as: m.id) }
      if case .over(let why) = v.stand { print("OVER \(why)"); exit(0) }
      try? await Task.sleep(for: .milliseconds(50))
    }
  }
  private static func does(_ words: String, _ v: ShareVisit) {
    switch words {
    case ":types": v.types()
    case ":behind": v.goesBehind()
    case ":back": v.comesBack()
    case ":older": v.friend.older()
    case ":leave": v.leaves()
    // (several lines go in one: a check writes them with a \n between)
    default: if !v.suggests(words.replacing("\\n", with: "\n")) { print("UNSAID \(words)") }
    }
  }
}
