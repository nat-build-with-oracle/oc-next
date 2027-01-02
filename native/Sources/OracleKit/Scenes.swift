import OracleCore
import SwiftUI

// What a Stage can show, on the Mac and on a phone: a scene is a list of steps on made-up data.
extension Stage {
  static func options(_ scene: String?) -> DemoPurr.Options {
    var o = made(scene)
    o.english = Prefs.shared.lang == .en
    return o
  }
  private static func made(_ scene: String?) -> DemoPurr.Options {
    switch scene { case "live", "queue": .init(hold: true); case "bare": .init(bare: true); case "fresh": .init(fresh: true); case "crowd": .init(crowd: true); case "longask", "longmenu": .init(long: true); case "late": .init(late: true); default: .init() }
  }
  static var scenes: [String: String] { [
    "home": "open=solis",
    "live": L("open=odin;say=เช็กตารางสำรองข้อมูล แล้วเพิ่มแจ้งเตือนให้ด้วย;wait=1.4", "open=odin;say=Check the backup schedule, then add an alert for it;wait=1.4"),
    "queue": L("open=odin;say=เช็กตารางสำรองข้อมูล แล้วเพิ่มแจ้งเตือนให้ด้วย;wait=1.4;say=เสร็จแล้วสรุปเป็น 3 บรรทัด;say=แล้วส่งให้ทีมบ้านดูด้วยนะ;draft=อีกเรื่องหนึ่ง", "open=odin;say=Check the backup schedule, then add an alert for it;wait=1.4;say=Then sum it up in 3 lines;say=And show it to the home team;draft=One more thing"),
    "working": "open=petkeeper", "approval": "open=homekeeper", "longask": "open=homekeeper", "menu": "open=pulse", "longmenu": "open=pulse", "late": "open=homekeeper;wait=.8;allow;wait=.6", "limit": "open=argus", "empty": "open=affa",
    "group": "open=g:newyear", "topic": "open=solis~bill", "fleet": "open=s:d-fl1;fold=fleet",
    "attach": L("open=pigment;wait=.5;quote;attach;draft=เอาแบบที่ 2 แต่ขอฟ้าเข้มขึ้นอีกนิด", "open=pigment;wait=.5;quote;attach;draft=Take number 2, but make the blue a little deeper"),
    "offline": L("open=solis;wait=.6;offline;draft=ส่งให้หน่อยเมื่อเน็ตกลับมา", "open=solis;wait=.6;offline;draft=Send this when the network is back"),
    "tasks": "open=solis;page=tasks", "newtask": "open=homekeeper;sheet=job", "newgroup": "open=solis;sheet=group", "picker": "open=solis;page=new",
    "details": "open=solis;panel=details", "needs": "open=solis;panel=needs", "palette": "open=solis;palette",
    "settings": "page=settings", "menubar": "page=menu", "find": L("open=solis;wait=.5;find=ครับ", "open=solis;wait=.5;find=inverter"), "steps": "open=solis;wait=.5;steps",
    "up": "open=solis;wait=.6;up=700", "crowd": "open=solis", "bare": "", "fresh": "",
  ] }
  static func steps(_ scene: String?) -> String { scene.map { (scenes[$0] ?? "open=\($0)") + ";" } ?? "" }

  /// what the open chat holds, one line each
  static func dump(_ nav: Nav, _ store: OracleStore) -> String {
    guard let c = nav.conversation, let chat = nav.current else { return "DUMP no chat" }
    var out = ["DUMP \(chat.id) phase=\(c.phase) state=\(chat.state) session=\(chat.session ?? "-") busy=\(c.isBusy) canStop=\(c.canStop) queue=\(c.queue.count) problem=\(c.problem ?? "-")"]
    for m in c.messages {
      let steps = m.steps.map { "\($0.kind)\($0.tool.map { ":" + $0 } ?? "")/\($0.state)" }.joined(separator: " ")
      out.append("  \(m.author)\(m.name.map { "(" + $0 + ")" } ?? "") \(m.delivery) files=\(m.files.count) took=\(m.took.map { String(format: "%.1f", $0) } ?? "-") fail=\(m.failure.map { "\($0)" } ?? "-") steps=[\(steps)] \(Transcript.oneLine(m.text, 70))")
    }
    if let t = c.turn { out.append("  LIVE own=\(t.own) stopBy=\(t.stopBy ?? "-") doing=\(t.doing.kind)\(t.doing.tool.map { ":" + $0 } ?? "") steps=\(t.steps.count) chars=\(t.text.count) \(Transcript.oneLine(t.text, 50))") }
    for q in c.queue { out.append("  QUEUED \(Transcript.oneLine(q.text, 60)) files=\(q.files.count)") }
    for a in chat.asks {
      out.append("  ASK \(a.id) \(a.kind)".prefix(200).description)
      for p in a.parts { out.append("    PART \(p.kind) \(Transcript.oneLine(p.text, 160))") }
    }
    return out.joined(separator: "\n")
  }


  /// waits for something to happen, not for a number of seconds: on a busy computer everything takes longer.
  ///   until=listed   answered (the oracle has the last word, nothing waits)   busy   words (the answer has begun)
  ///   ask   job (one runs)   jobdone   here=WORDS (somebody said them in this chat)   offline   unpaired
  private static func until(_ v: String, _ boot: Boot) async {
    let nav = boot.nav, store = boot.store
    let p = v.split(separator: "=", maxSplits: 1).map(String.init)
    func there() -> Bool {
      switch p.first {
      case "listed": store.isListed
      // (what did not get through stands at the end until somebody sends it again: nothing answers that)
      case "answered": nav.conversation.map { !$0.isBusy && $0.queue.isEmpty && $0.messages.last { $0.delivery != .notSent }.map { $0.author != .me } == true } ?? false
      case "busy": nav.conversation?.isBusy == true
      case "words": nav.conversation?.turn?.text.isEmpty == false
      case "ask": nav.current?.asks.isEmpty == false
      case "lost": nav.conversation?.messages.contains { $0.delivery == .notSent } == true
      case "job": store.jobs.contains(where: \.canStop)
      case "jobdone": store.jobs.contains { $0.state == .done || $0.state == .failed } && !store.jobs.contains { $0.state == .doing }
      case "offline": if case .offline = store.connection { true } else { false }
      case "unpaired": store.connection == .offline(PurrError.unpaired)
      case "here": nav.conversation?.messages.contains { $0.text.contains(p.last ?? "") } == true
      default: true
      }
    }
    // (between a message taken out of the line and the start of its answer there is a moment in which all looks done)
    let calm = p.first == "answered" ? 5 : 1
    var seen = 0
    for _ in 0..<900 { seen = there() ? seen + 1 : 0; if seen >= calm { break }; try? await Task.sleep(for: .seconds(0.1)) }
    if !there() { print("STAGE waited in vain until \(v)") }
    // and a moment for the screen
    try? await Task.sleep(for: .seconds(0.3))
  }

  /// a chat by its id, by its name in a team, or by its folder's name in a list this device made ("solis" is "solis.1k3f9a")
  /// by its id, or by the name an oracle's id begins with; its topics begin with the same, and come after it
  private static func named(_ v: String, _ store: OracleStore) -> Chat? { store.chat(v) ?? store.chats.values.filter { $0.id.hasPrefix(v + ".") }.min { $0.id < $1.id } }

  /// one step that needs no pointer and no keyboard: what a button would do. false: not one of these
  static func step(_ name: String, _ v: String, _ boot: Boot) async -> Bool {
    let nav = boot.nav, store = boot.store
    switch name {
    // how often a picture was fetched from the disk of a made-up computer
    case "asked": print("ASKED \(DemoShell.fetched)")
    case "open":
      // the list may still be on its way
      for _ in 0..<200 where named(v, store) == nil { try? await Task.sleep(for: .seconds(0.1)) }
      if named(v, store) == nil { print("STAGE no chat and no scene called \(v)") }
      nav.go(named(v, store)?.id ?? v)
    case "start": nav.start()
    case "topic": nav.newTopic()
    case "retry": if let c = nav.chat { store.retry(c) }
    case "model": if let c = nav.chat { store.setModel(v, for: c) }
    // Oracle One: mind (with which model the open chat thinks), think=FAMILY[/EFFORT] (another one, for it alone). Oracle Desk has the same two for the card that is open
    case "mind", "think":
      guard let id = nav.current?.session, let reach = store.api as? any Reaching else { return await boot.ownStep?(name, v) ?? false }
      let turn = MindTurn.of(id), p = v.split(separator: "/").map(String.init)
      var now: String { Minds.shared.of[id].map { "\($0.name) \($0.effort ?? "-")" } ?? "none" }
      if name == "mind" { print("MIND \(now)"); break }
      turn.takes(id, reach, p.first ?? "", p.count > 1 ? p[1] : nil)
      for _ in 0..<900 where turn.isGoing { try? await Task.sleep(for: .milliseconds(50)) }
      print("THOUGHT \(now) | \(turn.trouble ?? "")")
    // Oracle One: the open chat goes to sleep (sleep=anyway: also when something stops with it), and comes up again
    case "sleep", "wake":
      guard let id = nav.current?.session, let reach = store.api as? any Reaching else { return false }
      let mark = name == "sleep" ? "SLEPT" : "WOKE"
      do {
        if name == "sleep" { try await reach.sleep(id, anyway: v == "anyway"); print(mark) } else {
          switch try await reach.rouse(id).opened { case .ready(let b): print("\(mark) \(b.session)"); case .trust: print("\(mark) trust"); case .signedOut: print("\(mark) signed out"); case .asks(let s): print("\(mark) asks \(Transcript.oneLine(s, 300))") }
        }
      } catch { print("\(mark) trouble: \(error.localizedDescription)") }
    case "say": if let c = nav.chat { store.say(v, to: c) }
    case "draft": nav.conversation?.draft = v
    case "send": if let c = nav.chat { store.send(c) }
    case "wait": try? await Task.sleep(for: .seconds(Double(v) ?? 1))
    case "until": await until(v, boot)
    case "note": print("NOTE \(v)")
    case "panel": nav.panel = Nav.Panel(rawValue: v)
    case "page": nav.page = Nav.Page(rawValue: v) ?? .chat
    case "sheet": nav.sheet = ["group": .newGroup, "job": .newJob(nav.chat), "rename": nav.chat.map { .rename($0) }, "look": nav.chat.map { .look($0) }, "close": nav.chat.map { .close($0) }, "branch": boot.reach?.board.soul(of: nav.chat).map { .branch($0.id, from: nav.chat) }][v] ?? nil
    case "palette": nav.palette = true
    case "search": nav.words = v
    case "team": nav.team = v.isEmpty ? nil : v
    // Oracle One: the list as a tree, with side jobs; how wide the next message goes (as many times as ⌘J, or ⌘L); a page about an oracle
    case "tree": if v.isEmpty || v == "on" || v == "off" { nav.asTree = v != "off" } else { return false }
    case "sidejobs": nav.showsJobs = v != "off"
    case "wide": if nav.wide == nil { print("STAGE no text field for several") }; for k in v { nav.wide?(k == "l") }
    case "about": nav.about = v; nav.page = .places
    case "find": nav.find = v
    case "steps": nav.openSteps = Set(nav.conversation?.messages.map(\.id) ?? [])
    case "fold": nav.fold(v)
    case "quote": if let m = nav.conversation?.messages.last(where: { $0.author == .oracle }) { nav.conversation?.quote = Quote(name: nav.current?.name ?? "", text: Transcript.oneLine(Transcript.plain(m.text), 200)) }
    case "attach": if let c = nav.chat, let d = boot.demo { let csv = d.folder.appending(path: "inverter-log.csv"); try? Data("at,kwh\n".utf8).write(to: csv); store.attach([d.folder.appending(path: "warm.png"), csv], to: c) }
    case "offline": boot.demo?.goOffline()
    case "online": boot.demo?.goOnline(); store.reconnect()
    case "up": nav.scroller.move(by: Double(v) ?? 600)
    case "bottom": nav.scroller.jump(animated: false)
    case "scroll": print("SCROLL \(v) \(nav.scroller.numbers)")
    case "older": if let c = nav.chat { store.loadOlder(c) }
    case "escape": nav.escape()
    case "hover": nav.hovered = v.isEmpty ? nil : v
    case "look": Prefs.shared.look = Look(rawValue: v) ?? .light
    case "lang": Prefs.shared.lang = Lang(rawValue: v) ?? .th
    case "text": Prefs.shared.textSize = ["small": .small, "large": .large][v] ?? .normal
    case "stop": if let c = nav.chat { store.stopTurn(c) }
    case "nav": print("NAV chat=\(nav.chat ?? "-") page=\(nav.page) panel=\(nav.panel.map { "\($0)" } ?? "-") sheet=\(nav.sheet.map { "\($0)" } ?? "-") palette=\(nav.palette) find=\(nav.find ?? "-") asks=\(nav.current?.asks.count ?? 0) \(nav.scroller.numbers)")
    case "allow", "deny": if let c = nav.current, let a = c.asks.first { store.answer(a, in: c.id, name == "allow" ? .allow : .deny(reason: v.isEmpty ? nil : v), sure: true) } else { print("NO ASK") }
    // the question of a terminal, away with it: an Esc there
    case "cancel": if let c = nav.current, let a = c.asks.first { store.answer(a, in: c.id, .cancel, sure: true) } else { print("NO ASK") }
    // with real chats: ends the app unless this one is open, so that nothing is ever written into another
    case "only": if nav.chat != v { print("ONLY \(v), but \(nav.chat ?? "nothing") is open: stopped"); exit(3) }
    // tick=Umbrella,Map or tick=Map+some words of one's own: on the card of a question with boxes; boxes=… sends them, too
    case "tick", "boxes":
      // (a person waits until it is there, too)
      for _ in 0..<30 where nav.current?.asks.last?.boxes.isEmpty != false { try? await Task.sleep(for: .milliseconds(200)) }
      guard let c = nav.current, let a = c.asks.last, !a.boxes.isEmpty else { print("NO BOXES"); break }
      let p = v.split(separator: "+", maxSplits: 1).map(String.init), want = Set(p.first?.split(separator: ",").map(String.init) ?? [])
      for o in a.boxes where AskGate.shared.ticked(a).contains(o.id) != (o.takesText ? p.count > 1 : want.contains(o.label)) { AskGate.shared.tick(o.id, a) }
      if p.count > 1 { AskGate.shared.own[a.id] = p[1] }
      if name == "boxes" { if let all = AskGate.shared.several(a) { store.answer(a, in: c.id, all) } else { print("NOTHING TICKED") } }
    // choose=Green, or choose=Type something+words of one's own
    case "choose":
      let p = v.split(separator: "+", maxSplits: 1).map(String.init)
      func isThere() -> Bool { if case .menu(_, let o)? = nav.current?.asks.first?.kind { o.contains { $0.label.contains(p.first ?? "") } } else { false } }
      for _ in 0..<30 where !isThere() { try? await Task.sleep(for: .milliseconds(200)) }
      if let c = nav.current, let a = c.asks.first, case .menu(_, let options) = a.kind, let o = options.first(where: { $0.label.contains(p.first ?? "") }) { store.answer(a, in: c.id, .choose(o.id, text: p.count > 1 ? p[1] : nil), sure: true) } else { print("NO CHOICE \(v)") }
    // pictures: how large those of the last own message are that can be looked at
    case "pictures":
      for f in nav.conversation?.messages.last(where: { $0.author == .me && !$0.files.isEmpty })?.files ?? [] {
        let img = await store.shown(f).flatMap { Pictures.image($0, max: 4096) }
        print("PICTURE \(f.name) \(img.map { "\(Int($0.size.width * 2)) x \(Int($0.size.height * 2))" } ?? "cannot be shown") from=\(f.local == nil ? "the transcript" : "here")")
      }
    // this app as a device: lies=FOLDER reads that canvas with its small pictures, deed=JSON does something there (SlateDeed)
    case "lies":
      guard let far = store.api as? FarReach else { print("NO DOOR"); break }
      await far.canvas(v)
      let all = store.files.slates.values.filter { $0.of == v }.sorted { $0.id < $1.id }
      for r in all { for t in r.things { if let s = t.sum, SlatePictures.url(s, large: false, in: SlatePictures.folder(store.files)) == nil { _ = await far.slatePicture(s, large: false) } } }
      print("LIES " + store.files.slateHeads.sorted { $0.key < $1.key }.map { "\($0.key)\($0.value.asks == true ? "?" : "")\($0.value.isNew == true ? "*" : "")" }.joined(separator: " ") + " | " + all.map { "\($0.id) \($0.things.count)\($0.mine?.took.map { " took \($0)" } ?? "")" }.joined(separator: ", "))
    case "deed": if let d = try? JSONDecoder().decode(SlateDeed.self, from: Data(v.utf8)) { print("DEED \(store.files.slate(d))") } else { print("NO DEED") }
    case "file": if let c = nav.chat { store.attach([URL(fileURLWithPath: v)], to: c) }
    case "group": let m = v.split(separator: ",").map(String.init); if let t = store.chat(m.first ?? "")?.team { nav.go((try? await store.newGroup(team: t, members: m, name: "stage room")) ?? "") }
    case "job": if let c = nav.chat { try? await store.newJob(for: c, title: v, detail: "", run: true) }
    case "jobstop": if let j = store.jobs.first(where: \.canStop) { store.stop(j) } else { print("NO JOB TO STOP") }
    case "jobs": print(store.jobs.map { "JOB \($0.state) canStop=\($0.canStop) session=\($0.session?.prefix(8) ?? "-") \($0.title) => \(Transcript.oneLine($0.result ?? "-", 50))" }.joined(separator: "\n"))
    case "dump": print(dump(nav, store))
    #if os(macOS)
    // who a folder belongs to: whose=FOLDER
    case "whose": print("WHOSE \(v) -> \(Soul.key(v)), work \(Soul.work(v) ?? "-")")
    // a screen of Claude Code out of a file: menu=FILE
    case "menu": print(readsScreen(v)); print("SHOWS \(showsQuestion(v))")
    // the addresses a line of a chat leads to
    case "leads": print("LEADS \(v) => " + Markdown.inline(v).runs[\.link].compactMap { l, _ in l.map { $0.absoluteString.removingPercentEncoding ?? "" } }.joined(separator: " | "))
    // where the sessions of an account stand at the side of herdr, out of a made-up list
    case "sideof":
      let list = #"[{"target":"kim@studio.example","label":"river songs","session":"river","enabled":true},{"target":"kim@attic.example","label":"attic","session":"garden","enabled":true},{"target":"kim@localhost","label":"old","session":"old","enabled":false},{"target":"kim@localhost","label":"the den","session":"den","enabled":true}]"#
      for t in ["", "kim@attic.example", "ada@barn.example"] { print("SIDE \(t) = \(linesOf(t, in: list, own: ["kim@studio.example", "kim@localhost"]))") }
      print("SIDE empty = \(linesOf("", in: "[]", own: []))")
    // whether an address is this very account: made-up ones, then real ones (the user's own name is put in for ME)
    case "owndoor":
      let leads = ["localhost": ["127.0.0.1", "::1"], "studio.example": ["100.64.0.7"], "attic.example": ["100.64.0.8"]] as [String: Set<String>]
      for t in ["", "kim@localhost", "kim@studio.example", "ada@localhost", "kim@attic.example", "kim@studio.example:2230", "studio.example", "kim@nowhere.example"] { print("DOOR \(t) = \(ownDoor(t, user: "kim", mine: ["127.0.0.1", "::1", "100.64.0.7"], leads: leads))") }
      for t in v.split(separator: ",") { let a = t.replacingOccurrences(of: "ME", with: NSUserName()); print("REAL \(t) = \(ownDoor(a))") }
    // a conversation of this account as its own computer reads it: reads=SESSION
    case "reads": do { for l in try await readsHere(v) { print("READ " + l) } } catch { print("READ failed: \(error.localizedDescription)") }
    #endif
    case "list": print(store.chats.values.sorted { $0.id < $1.id }.map { "ROW \($0.id) [\($0.kind)] \($0.state) unread=\($0.unread) queued=\($0.queued) asks=\($0.asks.count) last=\(Transcript.oneLine($0.last?.text ?? "-", 50))" }.joined(separator: "\n") + "\nCONNECTION \(store.connection) teams=\(store.teams.map { "\($0.id):\($0.bots.count)" }) jobs=\(store.jobs.map { "\($0.state):\($0.title)" })")
    default: return await boot.ownStep?(name, v) ?? false
    }
    return true
  }
}
