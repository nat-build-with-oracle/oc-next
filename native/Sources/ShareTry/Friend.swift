import AppKit
@testable import OracleShare

//   ShareTry --friend LINK [--pace 0.02]      it goes where the link says, whatever OC_NEXT_SHARE is here
// prints  CODE 123456 · HEAD Solis of Nat · HERE direct|server · AWAY · ROW by: words · FATE words: waits|sent|no · QUIET net|away|full|- · RESTS · FREE · COUNT n first..last · OVER why
// takes   a suggestion a line · /behind · /back · /types · /older · /count · /leave · /vanish. One that was forgotten ends after a quarter of an hour
@MainActor func visits(_ link: String) {
  guard let l = ShareLink(link) else { tell("NO LINK"); exit(2) }
  let v = ShareVisit(l), f = v.friend, last = Last(); v.asks()
  var rows: [Int: String] = [:]; let since = Date.now
  runs({ l in
    switch l {
    case "/behind": v.goesBehind()
    case "/back": v.comesBack()
    case "/types": v.types()
    case "/older": f.older()
    case "/count": tell("COUNT \(f.rows.count) \(f.rows.first?.n ?? 0)..\(f.rows.last?.n ?? 0) \(f.rows.map(\.text.utf8.count).reduce(0, +)) bytes")
    case "/leave": v.leaves()
    case "/vanish": _exit(9)
    default: if !v.suggests(l.replacing("\\n", with: "\n")) { tell("NOT HEARD \(l)") }
    }
  }, {
    if case .door(let c?) = v.stand { last.tells("code", c, { "CODE \($0)" }) }
    if since.timeIntervalSinceNow < -900 { tell("LATE"); exit(3) }
    if v.stand == .inside, !f.host.isEmpty { last.tells("head", "\(f.chat) of \(f.host)", { "HEAD \($0)" }) }
    last.tells("here", f.isAway ? "" : f.isDirect ? "direct" : "server", { $0.isEmpty ? "AWAY" : "HERE \($0)" })
    for r in f.rows { let s = "\(r.by.rawValue): \(r.text.oneLine.prefix(900))"; if rows[r.n] != s { rows[r.n] = s; tell("ROW \(s)") } }
    // (one that stands in the chat now is not waiting any more)
    for m in f.mine where m.fate != "going" { last.tells(m.id, m.fate, { "FATE \(m.text.oneLine): \($0)" }) }
    for r in f.rows { if let s = r.s { last.tells(s, "sent", { "FATE \(r.text.oneLine): \($0)" }) } }
    let quiet = switch v.quiet { case .noNet: "net"; case .away: "away"; case .full: "full"; case nil: "" }
    last.tells("quiet", quiet, { "QUIET \($0.isEmpty ? "-" : $0)" })
    last.tells("rests", f.rests ? "1" : "", { $0.isEmpty ? "GOES ON" : "RESTS" }); last.tells("free", f.isFree ? "1" : "", { $0.isEmpty ? "NOT FREE" : "FREE" })
    if case .over(let why) = v.stand { tell("OVER \(why)\(v.lost == nil ? "" : " lost")"); try? await Task.sleep(for: .milliseconds(800)); exit(0) }
  })
}
