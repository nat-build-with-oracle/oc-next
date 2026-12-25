import OracleCore
import SwiftUI

// What a Stage can show, on the Mac and on a phone: a scene is a list of steps on made-up data.
extension Stage {
  static func options(_ scene: String?) -> DemoPurr.Options {
    switch scene { case "live", "queue": .init(hold: true); case "bare": .init(bare: true); case "crowd": .init(crowd: true); case "longask": .init(long: true); default: .init() }
  }
  static let scenes: [String: String] = [
    "home": "open=solis",
    "live": "open=odin;say=เช็กตารางสำรองข้อมูล แล้วเพิ่มแจ้งเตือนให้ด้วย;wait=1.4",
    "queue": "open=odin;say=เช็กตารางสำรองข้อมูล แล้วเพิ่มแจ้งเตือนให้ด้วย;wait=1.4;say=เสร็จแล้วสรุปเป็น 3 บรรทัด;say=แล้วส่งให้ทีมบ้านดูด้วยนะ;draft=อีกเรื่องหนึ่ง",
    "working": "open=petkeeper", "approval": "open=homekeeper", "longask": "open=homekeeper", "menu": "open=pulse", "limit": "open=argus", "empty": "open=affa",
    "group": "open=g:newyear", "topic": "open=solis~bill", "fleet": "open=s:d-fl1;fold=fleet",
    "attach": "open=pigment;wait=.5;quote;attach;draft=เอาแบบที่ 2 แต่ขอฟ้าเข้มขึ้นอีกนิด",
    "offline": "open=solis;wait=.6;offline;draft=ส่งให้หน่อยเมื่อเน็ตกลับมา",
    "tasks": "open=solis;page=tasks", "newtask": "open=homekeeper;sheet=job", "newgroup": "open=solis;sheet=group", "picker": "open=solis;page=new",
    "details": "open=solis;panel=details", "needs": "open=solis;panel=needs", "palette": "open=solis;palette",
    "settings": "page=settings", "menubar": "page=menu", "find": "open=solis;wait=.5;find=ครับ", "steps": "open=solis;wait=.5;steps",
    "up": "open=solis;wait=.6;up=700", "crowd": "open=solis", "bare": "",
  ]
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


  /// one step that needs no pointer and no keyboard: what a button would do. false: not one of these
  static func step(_ name: String, _ v: String, _ boot: Boot) async -> Bool {
    let nav = boot.nav, store = boot.store
    switch name {
    case "open": nav.go(v)
    case "start": nav.start()
    case "model": if let c = nav.chat { store.setModel(v, for: c) }
    case "say": if let c = nav.chat { store.say(v, to: c) }
    case "draft": nav.conversation?.draft = v
    case "send": if let c = nav.chat { store.send(c) }
    case "wait": try? await Task.sleep(for: .seconds(Double(v) ?? 1))
    case "panel": nav.panel = Nav.Panel(rawValue: v)
    case "page": nav.page = Nav.Page(rawValue: v) ?? .chat
    case "sheet": nav.sheet = ["group": .newGroup, "job": .newJob(nav.chat), "rename": nav.chat.map { .rename($0) }, "look": nav.chat.map { .look($0) }][v] ?? nil
    case "palette": nav.palette = true
    case "search": nav.words = v
    case "team": nav.team = v.isEmpty ? nil : v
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
    case "allow", "deny": if let c = nav.current, let a = c.asks.first { store.answer(a, in: c.id, name == "allow" ? .allow : .deny(reason: v.isEmpty ? nil : v)) } else { print("NO ASK") }
    case "choose": if let c = nav.current, let a = c.asks.first, case .menu(_, let options) = a.kind, let o = options.first(where: { $0.label.contains(v) }) { store.answer(a, in: c.id, .choose(o.id, text: nil)) } else { print("NO CHOICE \(v)") }
    case "file": if let c = nav.chat { store.attach([URL(fileURLWithPath: v)], to: c) }
    case "group": let m = v.split(separator: ",").map(String.init); if let t = store.chat(m.first ?? "")?.team { nav.go((try? await store.newGroup(team: t, members: m, name: "stage room")) ?? "") }
    case "job": if let c = nav.chat { try? await store.newJob(for: c, title: v, detail: "", run: true) }
    case "jobstop": if let j = store.jobs.first(where: \.canStop) { store.stop(j) } else { print("NO JOB TO STOP") }
    case "jobs": print(store.jobs.map { "JOB \($0.state) canStop=\($0.canStop) session=\($0.session?.prefix(8) ?? "-") \($0.title) => \(Transcript.oneLine($0.result ?? "-", 50))" }.joined(separator: "\n"))
    case "dump": print(dump(nav, store))
    case "list": print(store.chats.values.sorted { $0.id < $1.id }.map { "ROW \($0.id) [\($0.kind)] \($0.state) unread=\($0.unread) queued=\($0.queued) asks=\($0.asks.count) last=\(Transcript.oneLine($0.last?.text ?? "-", 50))" }.joined(separator: "\n") + "\nCONNECTION \(store.connection) teams=\(store.teams.map { "\($0.id):\($0.bots.count)" }) jobs=\(store.jobs.map { "\($0.state):\($0.title)" })")
    default: return false
    }
    return true
  }
}
