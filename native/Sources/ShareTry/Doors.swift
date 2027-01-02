import AppKit
import CryptoKit
@testable import OracleShare

// Who does not mean well at the door: rubbish, a whole crowd that has the link, and somebody between the two who tries one number after the other
private let size = 81
@MainActor func doors() throws {
  part("the door: who does not mean well")
  let clock = Clock(), t = Talk(clock); t.say("user", "x")
  func host() -> ShareHost { ShareHost(chat: "S", letters: "S", colour: "#5B6472", host: "Mira", friend: "Kim", world: t.world()) }
  func rubbish(_ n: UInt8, _ size: Int) -> Data { Data([n]) + Data((0..<(size - 1)).map { _ in UInt8.random(in: 0...255) }) }
  do {
    let g = host(), kim = ShareFriend(g.link); var said = 0
    for _ in 0..<39 { if g.knock(rubbish(1, size), seat: 9) != nil { said += 1 } }
    let c = try meet(g, kim, seat: 1)
    check("rubbish of somebody who does not have the link: nothing is said to it, and the friend comes in all the same", said == 0 && c.count == 6 && g.types(c)?.seat == 1)
  }
  do {
    let g = host(), kim = ShareFriend(g.link); for _ in 0..<5000 { _ = g.knock(rubbish(1, size), seat: 9) }
    let k = try kim.knock(), now = g.knock(k, seat: 1); clock.now += 2; let then = g.knock(k, seat: 1)
    check("  five thousand pieces of it: it does not look at each, and two seconds later the friend is heard", now == nil && then != nil && g.cameByLink == 1)
  }
  do {
    let g = host(), kim = ShareFriend(g.link), c = try meet(g, kim, seat: 1); for _ in 0..<60 { _ = g.knock(try ShareFriend(g.link).knock(), seat: 2) }
    let late = ShareFriend(g.link); let no = g.knock(try late.knock(), seat: 3)
    check("a crowd that has the link: it takes forty", no == nil && g.cameByLink == 40)
    check("  who stood at the door before is found", g.types(c)?.seat == 1)
  }
  do {
    // the same friend comes in by another way, after as much rubbish as one likes
    let g = host(), f = kimIn(g), (a, b) = Pipe.pair(); var ok = false
    for _ in 0..<2500 { _ = g.enters(rubbish(5, 49), on: a) }; clock.now += 2
    a.hears = { if g.enters($0, on: a) { ok = true } }; try f?.enters(b)
    check("rubbish in the second room is not counted against whoever is in: they come back", ok)
  }
  do {
    let g = host(), k = ShareFriend(g.link); var shown: [String] = [], rounds = 0
    for _ in 0..<200 { guard case .knocks = k.state, let p = try? k.knock(), p.count == size else { break }; rounds += 1; _ = k.answered(Data([2]) + ShareCode.word()); if case .code(let c) = k.state { shown.append(c) }; _ = k.answered(Data([2]) + ShareCode.word()) }
    check("somebody in between who tries number after number gets two, and then it is over", rounds == 2 && shown.count == 2 && k.state == .over("swapped"), "\(rounds)")
  }
}
@MainActor private func kimIn(_ g: ShareHost) -> ShareFriend? { let k = ShareFriend(g.link); guard let c = try? meet(g, k, seat: 1), let h = g.types(c) else { return nil }; _ = k.answered(h.word); return k.state == .inside ? k : nil }

//   ShareTry --crowd LINK N      so many different ones knock with this link, and go again
@MainActor func crowds(_ link: String) {
  guard let l = ShareLink(link) else { tell("NO LINK"); exit(2) }
  let n = argument("--crowd-size").flatMap(Int.init) ?? 40; var left = n
  func some() {
    guard left > 0 else { tell("KNOCKED \(n)"); Task { try? await Task.sleep(for: .milliseconds(500)); exit(0) }; return }
    let d = ShareRelay("/meet/\(l.room)", at: l.site, isHost: false, me: ShareLines.me()), now = min(12, left); left -= now
    d.gone = { tell("GONE \($0)"); exit(1) }
    d.told = { t, _, peer in guard t == "room", peer else { return }; for _ in 0..<now { if let k = try? ShareFriend(l).knock() { d.send(k) } }; Task { try? await Task.sleep(for: .milliseconds(500)); d.gone = nil; d.close(); some() } }
  }
  runs({ _ in }, {}, first: some)
}

//   ShareTry --liar      a Mac that says another salt each time it has heard the word: whoever swapped the key in a link would do that. Prints LINK, and ROUND for each word
@MainActor func lies() {
  let key = Curve25519.KeyAgreement.PrivateKey(), lang = argument("--lang")
  let l = ShareLink(key.publicKey, card: ShareCard(host: "Mira", chat: "Solis", you: lang == "th" ? "แอน" : "Ann", until: Date.now.timeIntervalSince1970.rounded() + 3600, site: ShareLines.mine)); var n = 0
  let d = ShareRelay("/meet/\(l.room)", at: l.site, isHost: true, me: ShareLines.me())
  d.gone = { tell("GONE \($0)"); exit(1) }
  d.hears = { p in
    guard let seat = p.first, let kind = p.dropFirst().first else { return }
    if kind == 3 { n += 1; tell("ROUND \(n)") }
    // (the friend reads the figures before they change)
    Task { if kind == 3 { try? await Task.sleep(for: .milliseconds(400)) }; d.send(Data([seat, 2]) + ShareCode.word()) }
  }
  tell("LINK \(l.address)"); runs({ _ in }, {})
}
