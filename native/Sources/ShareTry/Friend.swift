import Foundation
import OracleShare

/// `ShareTry --friend LINK`: the friend's side by itself, for a check from outside. It asks to come in, and says what stands there, a line each: `CODE 123456`, `ROW by: words` for every message
/// (again when it has changed), `OVER why`. A line on its standard input is something they would like to say. It ends when the visit does
@MainActor enum Friend {
  static func comes(_ said: String) async -> Never {
    guard let l = ShareLink(said) else { print("NO LINK"); exit(2) }
    let v = ShareVisit(l)
    Thread.detachNewThread { while let words = readLine() { if !words.isEmpty { Task { @MainActor in _ = v.suggests(words) } } } }
    v.asks()
    var code: String?, rows: [Int: ShareRow] = [:]
    while true {
      if case .door(let c?) = v.stand, c != code { code = c; print("CODE \(c)") }
      for r in v.friend.rows where rows[r.n] != r { rows[r.n] = r; print("ROW \(r.by): \(r.text.replacing("\n", with: " "))") }
      if case .over(let why) = v.stand { print("OVER \(why)"); exit(0) }
      try? await Task.sleep(for: .milliseconds(50))
    }
  }
}
