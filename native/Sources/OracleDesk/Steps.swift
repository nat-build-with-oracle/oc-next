import CoreGraphics
import Foundation
import OracleCore
import OracleKit

/// what a check or a picture asks for with `--do`, the same on the Mac and on an iPad:
///   pin=ORACLE  unpin=ORACLE  spots=ORACLE (prints where it is)  watch=ORACLE[/N]  stand=open|small|away  side=left|right  faces (prints those at the sides)  pins=aside|bar  reply=WORDS  screen[=off]  rested (prints who rests)  settled (waits for every computer)  pick=N (an answer to its question)  call=COMPUTER[/TEAM]|work:OWNER|oracle:NAME (the megaphone)  shout=WORDS (through it)  slash=/WO (prints the skills)  hush=COMPUTER (a made-up one falls silent)  hold=ORACLE  over=N (the Nth moon)  take  talk (prints the card)  level=computers|teams|sessions|works|tasks  every (all places of whoever is looked at)  unfold=NAME (a computer, or COMPUTER/TEAM)  new[=COMPUTER[/TEAM]]  computer=NAME  crew=NAME  oracle=NAME  first=WORDS  go
///   tasks (prints what there is to do)  jot=WORDS (writes a note; `note` only prints)  turn (the next level, as the button for the left thumb)  idea=on|off|WORDS (the small field over a page, and words in it)  sorts=on|off (does an AI read it)  reader=ORACLE|  answer=WORDS (to the first question)  approve  keep  (the first proposal)  finish=WORDS, undone=WORDS, unmake=WORDS, visit=WORDS (the line or note with these words)
///   filter=all|tasks|issues  shows=WORDS (its own words)  give=WORDS/ORACLE (waits until it has it, or something asks)  trusts=yes|no  stuck=WORDS/trust|asks|half (a made-up terminal that asks: no made-up computer does)  doubt=WORDS (GitHub is silent)  work=on|off (the line of those at work)
///   board=on|off  whose=ORACLE|  card=WORDS| (its details)  drop=WORDS/ORACLE (a card let go over an oracle)  share[=off]  privates=on|off  still=PATH (the page as a file)  cards (prints the board)
///   yes, no (to the question about the folder)  leave  desk (prints what there is)
extension Desk {
  func step(_ name: String, _ v: String) async -> Bool {
    let p = v.split(separator: "/").map(String.init), m = machines.first { $0.id == p.first }, c = p.count > 1 ? m?.crews.first { $0.session == p[1] } : nil
    switch name {
    case "pin", "unpin": if let s = machines.flatMap(\.sessions).first(where: { names[$0.id]?.lowercased() == v.lowercased() }) { pin(s, name == "pin") } else { print("STAGE nobody called \(v)") }
    case "spots": if let s = machines.flatMap(\.sessions).first(where: { names[$0.id]?.lowercased() == v.lowercased() }) { print("SPOTS " + spots(of: s).map { "\($0.words) (\($0.about))" }.joined(separator: " | ")) } else { print("STAGE nobody called \(v)") }
    case "watch":
      let who = p.first ?? "", n = p.count > 1 ? Int(p[1]) ?? 1 : 1
      if let s = machines.flatMap(\.sessions).first(where: { names[$0.id]?.lowercased() == who.lowercased() }) { let all = spots(of: s); read(p.count > 1 && all.indices.contains(n - 1) ? all[n - 1].session : s) } else { print("STAGE nobody called \(who)") }
      for _ in 0..<80 where !corner.isRead { try? await Task.sleep(for: .milliseconds(100)) }
    case "reply": corner.draft = v; corner.send(reach)
    // its terminal in the place of the messages, and back: screen, screen=off
    case "screen": corner.isScreen = v != "off"
    // the ones that rest, in the order in which they stand behind those at work
    // until every computer has answered, or has not: what stands on the page moves until then, and on a busy Mac that takes longer
    case "settled": for _ in 0..<150 where reach.board.accounts.isEmpty || reach.board.accounts.contains(where: { $0.answer == .asking }) { try? await Task.sleep(for: .milliseconds(100)) }; try? await Task.sleep(for: .milliseconds(500))
    case "rested": print("RESTED " + recent(besides: busy).map { names[$0.first.id] ?? "?" }.joined(separator: ", "))
    // a picture or a file into the field of whoever is looked at: bag=PATH
    case "bag": corner.attach([URL(fileURLWithPath: v)], reach)
    case "pick": if let n = Int(v) { corner.answer(n, nil, reach) }
    case "side": if let w = Watch.Side(rawValue: v) { corner.side = w; side = w } else { print("STAGE no side \(v)") }
    case "stand": if let w = Watch.Stand(rawValue: v) { corner.stand = w } else { print("STAGE no stand \(v)") }
    // every face at a side: whose, where, and whether it is there on account of a pin. pins=aside|bar
    case "faces": print("FACES " + faces.map { w in "\(w.session.flatMap { names[$0.id] } ?? "?") \(w.side) \(w.stand) \(String(format: "%.2f", w.high))\(w.isPin ? " pin" : "")" }.sorted().joined(separator: " | ") + (corner.isBeside ? " OPEN \(corner.session.flatMap { names[$0.id] } ?? "?")" : ""))
    case "pins": pinsAside = v == "aside"
    case "hold": if let s = machines.flatMap(\.sessions).first(where: { names[$0.id]?.lowercased() == v.lowercased() }) { hold(s, at: CGPoint(x: 380, y: 400)); lift() } else { print("STAGE nobody called \(v)") }
    case "over": if let h = held { let all = spots(of: h.session), n = Int(v) ?? 1; if all.indices.contains(n - 1) { hover("spot:" + all[n - 1].id) } }
    case "take": if let h = held, let id = h.over, let p = spots(of: h.session).first(where: { "spot:" + $0.id == id }) { letGo(); read(p.session) }
    case "call": if v.hasPrefix("oracle:") { let who = v.dropFirst(7).lowercased(); if let s = machines.flatMap(\.sessions).first(where: { names[$0.id]?.lowercased() == who }) { callAll(s) } else { print("STAGE nobody called \(who)") } } else if v.hasPrefix("work:") { if let w = works.first(where: { $0.id == v }) { call(w) } else { print("STAGE no work \(v)") } } else if let m { call(m, c) } else { print("STAGE no computer \(v)") }
    case "shout", "slash":
      guard let h = horn else { print("STAGE nobody is called"); return true }
      h.draft = v
      if name == "slash" { await learnSkills(sessions(of: h).map(\.account)); print("SLASH " + skills(sessions(of: h).map(\.account), Slash.asked(v) ?? "").map { "/\($0.name)" }.joined(separator: " ")); return true }
      h.send(self)
      for _ in 0..<200 where h.isGoing { try? await Task.sleep(for: .milliseconds(100)) }
      print("HORN \(called(h)) \(h.isAsked ? "asks once more" : "") to \(h.picked.count) of \(sessions(of: h).count): " + sessions(of: h).map { s in "\(names[s.id] ?? "?") \(h.ways[s.id].map { "\($0)" } ?? "-")" }.joined(separator: ", "))
    case "hush": DemoShell.hushed = v.isEmpty ? nil : v; AccountState.grace = 0.1
    // all places of whoever is looked at: how long it took to read them, and to put them together
    case "every":
      let w = corner, places = w.session.map { spots(of: $0).map(\.session) } ?? [], from = Date.now
      w.turn(all: true)
      for _ in 0..<600 where w.unread(places) > 0 || !w.isRead { try? await Task.sleep(for: .milliseconds(100)) }
      let read = Date.now.timeIntervalSince(from), began = Date.now, all = w.join(), took = Date.now.timeIntervalSince(began) * 1000
      print("EVERY \(all.count) messages of \(Set(all.map(\.from.id)).count) of \(places.count) places, \(zip(all, all.dropFirst()).allSatisfy { $0.at <= $1.at } ? "by the clock" : "MIXED"), read in \(String(format: "%.1f", read)) s, joined in \(String(format: "%.1f", took)) ms, unread \(w.unread(places)), silent \(places.count { w.trouble(at: $0) != nil })")
    case "talk":
      let w = corner, last = w.talk.last { !$0.text.isEmpty }
      print("WATCH " + (w.session.map { "\(names[$0.id] ?? "?")@\(at($0)) \(w.stand) \(w.talk.count) messages, last: \(Transcript.oneLine(last?.text ?? "-", 70))" } ?? "nobody") + (w.isAll ? " ALL" : "") + " SIDE \(w.side) SCROLL \(w.scroller.numbers) shown \(min(w.shown, w.lines.count)) of \(w.lines.count)\(w.hasOlder ? " and more" : "")" + (w.problem.map { " PROBLEM \($0)" } ?? "") + (w.asks.map { " ASKS \($0.options.map(\.label).joined(separator: " / "))" } ?? "") + (held.map { " HELD \(names[$0.session.id] ?? "?")" } ?? ""))
    case "level": if let l = Level(rawValue: v) { show(l) } else { print("STAGE no level \(v)") }
    case "unfold": if let m { if !isOpen(m) { turn(m) }; if let c, !isOpen(c) { turn(c.id) } } else { print("STAGE no computer \(v)") }
    case "new": start(m, c)
    case "computer": opener?.pick(machine: v)
    case "crew": if let t = opener?.at?.crews.first(where: { $0.session == v }) { opener?.pick(crew: t.id) } else { print("STAGE no team \(v)") }
    case "oracle":
      for _ in 0..<60 where opener?.to.map({ opener?.folders[$0.account] == nil }) ?? false { try? await Task.sleep(for: .milliseconds(100)) }
      opener?.search = v
      if let f = opener?.found.first { opener?.folder = f } else { print("STAGE no oracle \(v)") }
    case "first": opener?.words = v
    case "go":
      if opener?.canOpen != true { print("STAGE cannot open") }
      opener?.open()
      for _ in 0..<600 where opener?.isBusy == true { try? await Task.sleep(for: .milliseconds(100)) }
    case "yes", "no":
      guard case .trust(let r)? = opener?.step else { print("STAGE nothing asks"); return true }
      if name == "yes" { opener?.trust(r) } else { opener?.drop(r) }
      for _ in 0..<600 where opener?.isBusy == true { try? await Task.sleep(for: .milliseconds(100)) }
    case "leave": opener?.leave()
    case "tasks", "jot", "idea", "turn", "sorts", "reader", "answer", "approve", "keep", "finish", "undone", "unmake", "visit", "filter", "shows", "give", "trusts", "stuck", "doubt", "work", "board", "whose", "card", "drop", "share", "privates", "still", "cards": await taskStep(name, v)
    case "title", "apart": if let w = works.first(where: { $0.owner == p.first }), name == "apart" || p.count > 1 { self.name(w, name == "apart" ? nil : p[1]) } else { print("STAGE no work \(v)") }
    case "works": for w in works { print("WORK \(w.owner.isEmpty ? "-" : w.owner) \(w.all.count) on \(w.hosts.joined(separator: ",")) as \(w.users.joined(separator: ",")): " + w.all.map { "\(names[$0.id] ?? "?")@\(at($0.session))" }.joined(separator: " ")) }
    case "desk":
      let all = machines
      print("DESK \(all.flatMap(\.sessions).count) sessions on \(all.count) computers, " + Mood.allCases.map { m in "\(m) \(all.flatMap(\.sessions).count(m))" }.joined(separator: " ") + (opener.map { " STEP \($0.step)".prefix(300) } ?? "") + (fresh.map { " FRESH \($0)" } ?? "") + (pins.isEmpty ? "" : " PINS " + pins.map { "\(names[$0.id] ?? "?")@\($0.machine.id)" }.joined(separator: " ")))
      for m in all {
        print("  \(m.id)\(m.isHere ? " (here)" : "") \(m.isLost ? "lost: \(m.troubles.first?.why ?? "")" : m.isAsking ? "asking" : m.isQuiet ? "\(m.sessions.count) silent" : "\(m.sessions.count)")\(isOpen(m) ? " open" : "")")
        for c in m.crews { print("    \(c.session) \(c.user) \(c.sessions.count)\(isOpen(c) ? " open" : ""): " + c.sessions.map { "\(names[$0.id] ?? "?")/\(Mood($0))" }.joined(separator: " ")) }
      }
    default: return false
    }
    return true
  }
  private func taskStep(_ name: String, _ v: String) async {
    let p = v.split(separator: "/").map(String.init), key = (p.first ?? "").lowercased()
    func fits(_ words: String?) -> Bool { !key.isEmpty && words?.lowercased().contains(key) == true }
    let job = jobs.first { fits($0.title) || fits($0.name) }, note = files.notes.values.sorted { $0.id < $1.id }.first { fits($0.text) || fits($0.title) }
    func missing() { print("STAGE nothing with \(v)") }
    switch name {
    case "jot": if !jot(v) { print("STAGE not taken") }
    case "turn": show(level.next)
    case "idea": pad.hasIdea = v != "off"; if pad.hasIdea, !v.isEmpty, v != "on" { pad.draft = v; jotDraft() }
    case "work": showsWork = v != "off"
    case "sorts": pad.sorts = v != "off"
    case "reader": files.reads(v.isEmpty ? nil : oracles.first { $0.name.lowercased() == v.lowercased() }?.id ?? v)
    case "answer": if let n = justWritten.first(where: { $0.state == .asking }) { answer(n, v) } else { print("STAGE nothing asks") }
    case "approve", "keep": if let n = justWritten.first(where: { $0.state == .proposed }) { if name == "keep" { keep(n) } else { approve(n) } } else { print("STAGE nothing is proposed") }
    case "finish": if let n = job?.note, job?.isIssue == false { leave(n, as: .done) } else { missing() }
    case "undone": if let note { putBack(note) } else { missing() }
    case "unmake": if let n = job?.origins.first(where: { $0.reads }) { unmake(n) } else { missing() }
    case "visit": if let job { visit(job) } else { missing() }
    case "filter": pad.only = ["tasks": .tasks, "issues": .issues][v] ?? .all
    case "shows": if let job { pad.open(job.id) } else { missing() }
    case "doubt": var b = files.issues; b.trouble = v.isEmpty ? nil : v; files.issue(b)
    case "board": pad.isBoard = v != "off"
    case "whose": pad.whose = v.isEmpty ? nil : board.owner(called: v)?.id
    case "card": if v.isEmpty { pad.look(nil) } else if let c = board.cards.first(where: { fits($0.job.title) || fits($0.job.name) }) { pad.look(c.id) } else { missing() }
    case "drop":
      let b = board
      guard let c = b.cards.first(where: { fits($0.job.title) || fits($0.job.name) }), let o = b.owner(called: p.last ?? "") else { return missing() }
      print("DROP \(drop(Desk.carried + c.id, on: o))")
      await settled(c.id)
    case "share": pad.shares = v != "off"
    case "privates": pad.privates = v != "off"
    case "still": let f = BoardFile.page(self, privates: pad.privates); try? Data(f.html.utf8).write(to: URL(fileURLWithPath: v)); print("FILE \(f.cards) cards, \(f.privates) private")
    case "cards":
      let b = board
      print("BOARD " + Column.allCases.map { c in "\(c) \(b.cards.count { $0.column == c })" }.joined(separator: " ") + " OWNERS " + b.owners.map { "\($0.name) \($0.open)" }.joined(separator: ", "))
      for c in b.cards { print("  \(c.column) \(c.job.name ?? "NOTE") \(b.of[c.owner]?.name ?? "?") \(Transcript.oneLine(c.job.title, 60))" + (c.who.map { " BY \($0)" } ?? "")) }
    case "give":
      guard let job, let s = oracles.first(where: { $0.name.lowercased() == p.last?.lowercased() }), let h = homes(s).first else { return missing() }
      give(job, to: h)
      await settled(job.id)
    case "stuck":
      guard Boot.shared.store.isDemo, let job, let h = oracles.first.flatMap({ homes($0).first }), let at = try? JSONEncoder().encode(h.account),
        let r = try? JSONDecoder().decode(NewPane.self, from: Data(#"{"account":\#(String(decoding: at, as: UTF8.self)),"session":"home","workspace":"w0","pane":"w0:p1","name":"work","made":"fence-solis-29dec-tue2026"}"#.utf8)) else { return missing() }
      let g = Giving(job, to: h, self)
      g.step = p.last == "trust" ? .trust(r) : p.last == "asks" ? .asks(r, "Choose a colour\n❯ 1. Dark\n  2. Light") : .half(r, h, L("ต่อไม่ติด", "No connection."))
      pad.givings[job.id] = g
    case "trusts":
      guard let g = pad.givings.values.first(where: { if case .trust = $0.step { true } else { false } }), case .trust(let r) = g.step else { print("STAGE nothing asks"); return }
      if v == "no" { g.drop(r) } else { g.trust(r) }
      await settled(g.job.id)
    default:
      let n = openCount
      print("TASKS \(n.issues) issues \(n.tasks) tasks \(n.repos) repos, new \(justWritten.count), for me \(notesForMe), done \(doneToday.count), reader \(files.reader ?? "-"), sorts \(pad.sorts)" + pad.givings.values.map { " GIVING \($0.step)" }.joined())
      for n in justWritten { print("  NEW \(n.state) \(n.text)" + (n.answer.map { " ANSWER \($0)" } ?? "") + (n.wish.map { " WISH \($0)" } ?? "")) }
      for j in jobs { print("  \(j.isIssue ? "ISSUE \(j.name!)" : "TASK") \(j.title)" + (j.origins.isEmpty ? "" : " FROM \(j.origins.count)") + (j.given.map { _ in " GIVEN \(holder(j).map { "\(names[$0.id] ?? "?")@\(at($0)) \($0.worktree ?? "-") \(Mood($0))" } ?? "gone")" } ?? "") + (j.notes.compactMap(\.wish).first.map { " WISH \($0)" } ?? "") + (pad.gone[j.id] == nil ? "" : " GONE")) }
    }
  }
  private func settled(_ id: String) async { for _ in 0..<600 where pad.givings[id]?.isBusy == true { try? await Task.sleep(for: .milliseconds(100)) } }
}
