import AppKit
import OracleCore
import OracleKit
import OracleRun
import SwiftUI

/// The plugins of this Mac (for the person they are apps) and the socket for them. Oracle One has both, because it stays in the menu bar; Oracle Desk and the command `desk plugin` ask here
@MainActor enum Plugins {
  private(set) static var host: PluginHost!
  /// where they live in this start
  static let home = PluginHome.of()
  private static var control: Control?
  /// Never on the person's own plugins while a picture is taken: then it has a folder of its own, and a socket only where one was named
  static func begin() {
    let boot = Boot.shared!, store = boot.store, files = store.files, board = boot.reach!.board, eyes = PluginEyes(store, board), folder = files.folder.appending(path: "plugins"), isDemo = store.isDemo
    host = PluginHost(folder: folder, seal: home.seal(in: folder),
      // (in a made-up run ours are the ones of the folder it names, or there are none)
      ours: isDemo ? boot.madeUp("ours").map { URL(fileURLWithPath: $0) } : PluginOurs.folder, outside: PluginHost.Outside(
      sight: { eyes.look() }, lang: { Prefs.shared.lang.rawValue }, maker: { board.maker($0) },
      note: { words, by in let n = Note(words, by: by, reads: false); files.note([n]); return n },
      notes: { by in let hour = Note.now - 3_600_000; return files.notes.values.count { $0.by == by && $0.at > hour } },
      hasIcon: { Symbols.has($0) }, discard: { f in if isDemo { try? FileManager.default.removeItem(at: f) } else { try? FileManager.default.trashItem(at: f, resultingItemURL: nil) } }))
    (host.outside.card, host.outside.carded, host.outside.went, host.outside.name) = ({ PluginCards.shared.asked($0) }, { PluginCards.shared.open }, { PluginCards.shared.went }, { $0.isEmpty ? "" : maker($0) })
    (host.outside.binds, host.outside.agreed) = ({ HandCard.show() }, { tell($0) })
    host.outside.means = { w, passes, lang in w.words(passes: passes) }
    // a device beside this Mac sees them, too, and may press what stands there. What it may ask for is written in PluginAsk.atDoor
    boot.door?.plugins = { [host] q in await host!.answer((try? JSONEncoder().encode(q)) ?? Data(), atDoor: true) }
    boot.door?.pluginNumber = { [host] in host!.isStarted ? host!.mark : nil }
    if case .none(let why) = home { FileHandle.standardError.write(Data("no plugins in this run: \(why)\n".utf8)); return }
    // (this app as a device, in a check)
    guard isDemo || !boot.isStage else { return }
    Task {
      // (where the real one listens is no matter of the surroundings)
      let path = home == .real ? files.folder.appending(path: "one.sock").path : PluginAsk.socket(files.folder.path)
      if !isDemo || ProcessInfo.processInfo.environment["OC_NEXT_ONE_SOCK"] != nil {
        // Another copy of this app may still have it, for example the one that a new version takes the place of. Without the socket nothing is read and nothing written
        while control == nil { control = Control(path, most: PluginHost.mostLine) { [host] d in await host!.answer(d) }; if control == nil { try? await Task.sleep(for: .seconds(3)) } }
      }
      Mascot.shared.begin()
      await host.start()
      if let d = boot.madeUp("plugins") { await host.seed(from: URL(fileURLWithPath: d), all: boot.madeUp("grants") != nil) }
    }
    if boot.isStage { boot.ownStep = step }
  }
  /// for a check and a picture: plugins (prints them)  plugin=ID (the card about it; none: it goes)  key.card=esc|return|space (a key, sent to the card)  give=FILE (the one whose card is there)
  /// Nothing here says yes: a check presses the button, too
  private static func step(_ name: String, _ v: String) async -> Bool {
    switch name {
    case "plugins":
      for (id, k) in host.plugins.sorted(by: { $0.key < $1.key }) { print("PLUGIN \(id) \(k.now.hash.prefix(12)) \(k.isOn ? "on" : k.hasYes ? "off" : "new") granted \(k.granted.map(\.rawValue)) next \(k.next?.hash.prefix(12) ?? "-") last \(k.last?.hash.prefix(12) ?? "-") news \(k.lines.isEmpty ? "-" : k.lines.map(\.news.rawValue).joined(separator: ",")) by \(k.now.by) mistakes \(k.mistakes) \(k.mistake?.kind.rawValue ?? "-")") }
      print("PLUGINS \(host.plugins.count) mayAdd \(host.mayAdd) started \(host.isStarted) shut \(host.isShut)")
    case "plugin":
      PluginCards.shared.close()
      for _ in 0..<40 where PluginCards.shared.open != nil { try? await Task.sleep(for: .milliseconds(20)) }
      if v != "none" { PluginCards.shared.show(v); try? await Task.sleep(for: .seconds(0.75)) }
    case "key.card": let k: (String, UInt16) = ["esc": ("\u{1b}", 53), "return": ("\r", 36), "space": (" ", 49)][v] ?? (v, 0); PluginCards.shared.key(k.0, k.1)
    case "hand": HandCard.shoot(v)
    case "mascot": await Mascot.shared.step(v)
    case "give": if let id = PluginCards.shared.open { print("GAVE \(put(id, URL(fileURLWithPath: v)))") }
    default: return false
    }
    return true
  }

  // ── its maker ──
  /// The session of its maker that is told of the yes: on this Mac, awake, and with no question of its own open; in its own folder before a worktree. nil: nobody is told
  private static func ear(_ v: PluginHost.Version, of p: Plugin) -> Body? {
    guard v.file == nil, !p.about.tools.isEmpty, !host.isOurs(p.id), host.plugins[p.id]?.told != v.hash else { return nil }
    return (Here.board.souls.first { $0.id == v.by }?.bodies ?? []).filter { $0.account.isHere && !$0.pane.isEmpty && $0.status != "blocked" }.min { ($0.worktree == nil ? 0 : 1, -$0.changed) < ($1.worktree == nil ? 0 : 1, -$1.changed) }
  }
  static func hears(_ v: PluginHost.Version, of p: Plugin) -> String? { ear(v, of: p).map { _ in maker(v.by) } }
  /// Once for each version. The words are ours: of the plugin's own only its id and the names of its tools are in it, which are letters and digits
  static func tell(_ id: String) {
    guard let k = host.plugins[id], let p = host.plugin(id, k.now), let b = ear(k.now, of: p), host.tells(id) else { return }
    let here = b.host.lowercased().wholeMatch(of: /[a-z][a-z0-9]{0,24}/) != nil ? b.host.lowercased() : "mac", tools = p.about.tools.map(\.name).joined(separator: ", ")
    let words = L("แอป \(id) ที่คุณใส่ไว้ เปิดใช้แล้ว เครื่องมือของมัน: \(tools) ส่งข้อมูลแรกมาได้ด้วย `desk plugin call \(id) \(p.about.tools[0].name) '{…}'`", "The app \(id) that you put in is on now. Its tools: \(tools). Bring it its first numbers with `desk plugin call \(id) \(p.about.tools[0].name) '{…}'`")
    Task { try? await Boot.shared.reach?.type("[\(here): Oracle One] \(words)", into: b.id) }
  }

  // ── as a file ──
  /// where the person says
  static func give(_ id: String) {
    guard let k = host.plugins[id], let p = host.plugin(id, k.now) else { return }
    let s = NSSavePanel()
    s.nameFieldStringValue = host.pack(p, k.now).name
    s.level = .modalPanel
    NSApp.activate()
    s.begin { r in MainActor.assumeIsolated { if r == .OK, let to = s.url { _ = put(id, to) } } }
  }
  private static func put(_ id: String, _ to: URL) -> Bool { host.plugins[id].flatMap { k in host.plugin(id, k.now).map { host.pack($0, k.now) } }.map { (try? $0.data.write(to: to, options: .atomic)) != nil } ?? false }

  // ── words about them ──
  static func words(_ h: PluginHeavy) -> String {
    let much = L("วันนี้กินแรงกว่าแอปอื่น \(h.times) เท่า", "It took \(h.times) times as much as the others today"), n = h.calls.formatted(.number.locale(Locale(identifier: "en_US_POSIX")))
    return h.calls < 10 ? much : much + L(" \(maker(h.by)) เรียก \(n) ครั้ง", ". \(maker(h.by)) called it \(n) times")
  }
  /// whoever says that it put it in
  static func maker(_ by: String) -> String { by.isEmpty ? L("ใครสักคน", "somebody") : Here.board.souls.first { $0.id == by }?.name ?? OracleStore.title((by as NSString).lastPathComponent) }
  static func name(_ id: String, _ v: PluginHost.Version) -> String { host.plugin(id, v)?.about.name.said(Prefs.shared.lang.rawValue) ?? id }
  static func said(_ w: PluginWords) -> String { w.said(Prefs.shared.lang.rawValue) }
  static func ago(_ at: Int) -> String { Say.time(Date(timeIntervalSince1970: Double(at))) }
}

extension Want {
  var symbol: String { switch self { case .agents: "person.2"; case .tasks: "checklist"; case .note: "square.and.pencil"; case .oracle: "person.crop.circle.badge.checkmark"; case .remind: "bell" } }
  /// what one of ours is told on the button when its switch is off
  @MainActor var without: String { switch self { case .agents: L("โดยไม่ให้ดู oracle", "without seeing your oracles"); case .tasks: L("โดยไม่ให้อ่านโน้ต", "without your notes"); case .note: L("โดยไม่ให้จดโน้ต", "without writing notes"); case .oracle: L("โดยไม่ให้รู้ว่าเมนูของใคร", "without knowing whose menu it is"); case .remind: L("โดยไม่ให้เตือน", "without reminders") } }
  /// what a yes to it means, in our words. passes: it has tools, and any agent can call them
  @MainActor func words(passes: Bool) -> String {
    switch self {
    case .agents: passes ? L("ดูว่ามี oracle ตัวไหน อยู่เครื่องไหน ทำอะไรอยู่ และบอกต่อให้ agent ตัวไหนก็ได้ที่มาถาม", "See which oracles you have, where, and what they do, and tell any agent that asks") : L("ดูว่ามี oracle ตัวไหน อยู่เครื่องไหน และทำอะไรอยู่", "See which oracles you have, where, and what they do")
    case .tasks: passes ? L("อ่านโน้ตที่ยังเปิดอยู่ของคุณ และบอกต่อให้ agent ตัวไหนก็ได้ที่มาถาม", "Read your open notes, and tell them to any agent that asks") : L("อ่านโน้ตที่ยังเปิดอยู่ของคุณ", "Read your open notes")
    case .note: L("จดโน้ตลงรายการของคุณ เฉพาะตอนที่คุณกดปุ่มของมัน", "Write a note into your list, only when you press one of its buttons")
    case .oracle: L("เห็นเฉพาะ oracle ที่คุณเปิดเมนู ตอนที่เปิดอยู่เท่านั้น และไม่เขียนถึงใครเอง", "It sees the one whose menu you open, while it is open. It writes to nobody") + (passes ? L(" บอกต่อให้ agent ที่มาถามได้", ", but it can tell any agent that asks what it saw") : "")
    case .remind: L("ให้ oracle มายืนหน้าสุดพร้อมกระดิ่ง ตามเวลาที่คุณกดเลือก", "Bring an oracle to the front, with a bell, at the time you choose with a press")
    }
  }
}
extension PluginTool {
  /// Everything else that an agent reads of it, as deep as it goes: its fields, what they may be, and what is said about them. Where `PluginAbout.schema` allows words, they stand here
  @MainActor var fields: String {
    func said(_ name: String, _ f: JSON) -> [String] {
      let about = [f["enum"]?.array?.map { $0.string ?? $0.text }.joined(separator: ", "), f["description"]?.string, f["pattern"]?.string].compactMap { $0 }.joined(separator: ", ")
      let inner: [String] = if case .object(let p)? = f["properties"] { p.sorted { $0.key < $1.key }.flatMap { said($0.key, $0.value) } } else { [] }
      let line = [name, about].filter { !$0.isEmpty }.joined(separator: ": ")
      return (line.isEmpty ? [] : [line]) + inner + (f["items"].map { said("\(name) \(L("แต่ละอัน", "each"))", $0) } ?? [])
    }
    return said("", input).joined(separator: " · ")
  }
}

/// What the person has not looked at yet stands over the chat, one after the other, until it is looked at or closed
struct PluginNews: View {
  let nav: Nav
  /// What was done comes before what is asked: thirty new ones do not bury a line that says that a program is another one now
  private static let order: [PluginHost.News] = [.odd, .stopped, .changed, .off, .waits, .new]
  /// since when this line stands there. They come at one place, and the second click of a double click is not meant for the next one
  @State private var came = Date.distantPast
  private func pressed(_ go: () -> Void) { if -came.timeIntervalSinceNow > 0.5 { go() } }
  var body: some View {
    let all = (Plugins.host?.plugins ?? [:]).flatMap { id, k in k.lines.map { (id: id, k: k, line: $0, rank: (Self.order.firstIndex(of: $0.news)!, (k.next ?? k.now).at, id)) } }.sorted { $0.rank < $1.rank }
    let one = nav.sheet == nil && PluginCards.shared.open == nil ? all.first : nil
    ZStack(alignment: .top) {
      if let (id, k, line, _) = one {
        let news = line.news
        HStack(spacing: 10) {
          Image(systemName: "puzzlepiece.extension").font(.system(size: 14, weight: .medium)).foregroundStyle(news == .stopped || news == .odd ? T.needs : T.text2).accessibilityHidden(true)
          Txt(words(id, k, line), .body, T.text).lineLimit(2).fixedSize(horizontal: false, vertical: true)
          if all.count > 1 { Txt(L("อีก \(all.count - 1)", "\(all.count - 1) more"), .small, T.text2).fixedSize() }
          if news == .changed || news == .stopped, let l = k.last { Button(news == .changed ? L("ย้อน", "Undo") : PluginCardView.back(l)) { pressed { Plugins.host.takeBack(id) } }.buttonStyle(Pill(height: 28)) }
          // (whoever looks has read what was done. A question stays until it is answered)
          if news != .changed || k.last == nil { Button(L("ดู", "Look")) { pressed { if news == .off || news == .stopped { Plugins.host.seen(id, [news]) }; PluginCards.shared.show(id) } }.buttonStyle(Pill(kind: .primary, height: 28)).accessibilityLabel(L("ดูแอป \(id)", "Look at the app \(id)")) }
          RoundButton(symbol: "xmark", words: L("ปิด", "Close"), size: 26) { pressed { Plugins.host.seen(id, [news]) } }
        }.padding(.leading, 14).padding(.trailing, 8).padding(.vertical, 7).background(T.sheet, in: .rect(cornerRadius: 17, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(T.ink(0.12), lineWidth: 0.5))
          .shadow(color: Floating.shadow, radius: 10, y: 4).frame(maxWidth: 620).padding(.horizontal, 16).padding(.top, 70).transition(.move(edge: .top).combined(with: .opacity)).id("\(id) \(news)")
      }
    }.moves(.easeOut(duration: 0.2), one.map { "\($0.id) \($0.line.news.rawValue)" }).onChange(of: one.map { "\($0.id) \($0.line)" }, initial: true) { came = .now }
  }
  private func words(_ id: String, _ k: PluginHost.Kept, _ line: PluginHost.Line) -> String {
    // (the one that waits may have another name: a line about what works now has its own)
    let v = line.news == .waits ? k.next ?? k.now : k.now, name = Plugins.name(id, v), file = line.news == .waits || line.news == .new ? v.file : nil, by = file.flatMap { $0.isEmpty ? nil : $0 } ?? Plugins.maker(line.by ?? v.by)
    return switch line.news {
    case .new: L("มีแอปใหม่ “\(name)” บอกว่ามาจาก \(by)", "A new app, “\(name)”. It says it is from \(by)")
    case .waits: L("“\(name)” มีรุ่นใหม่รอคุณดู บอกว่ามาจาก \(by)", "A new version of “\(name)” waits for you. It says it is from \(by)")
    case .changed: L("“\(name)” เปลี่ยนเป็นรุ่นใหม่แล้ว บอกว่ามาจาก \(by)", "“\(name)” has a new version now. It says it is from \(by)")
    case .stopped: (k.has(.changed) ? L("หยุดใช้รุ่นใหม่ของ “\(name)” ให้แล้ว: ", "The new version of “\(name)” was switched off: ") : L("หยุดใช้ “\(name)” ให้แล้ว: ", "“\(name)” was switched off: ")) + (k.mistake.map { Say.stopped($0.kind) } ?? "")
    case .off: L("\(by) สั่งหยุดใช้ “\(name)”", "\(by) switched “\(name)” off")
    case .odd: L("“\(name)” หยุดอยู่ เพราะไฟล์หรือการตั้งค่าของมันถูกแก้จากข้างนอก ดูอีกครั้งก่อนเปิดใช้", "“\(name)” is off, because its files or its settings were changed from outside. Look at it once more")
    }
  }
}
