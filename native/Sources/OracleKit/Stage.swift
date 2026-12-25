import AppKit
import OracleCore
import SwiftUI

/// drives an app from the command line and takes its picture, on made-up data and without taking the focus:
///   OracleMaus --scene approval --look dark --lang en --size 1200x800 --do "wait=1;shot=/tmp/a.png"
/// A scene is a list of steps; `--do` adds more. The app quits at the end.
///   open=ID  say=TEXT  draft=TEXT  send  wait=SECONDS  panel=details|needs|none  page=chat|tasks|new|menu|settings
///   sheet=group|job|rename|look|none  palette  search=TEXT  team=ID  find=TEXT  steps  fold=SECTION  quote  attach
///   offline  up=POINTS  bottom  escape  look=dark|light  lang=th|en  text=small|normal|large  size=WxH
///   click=X,Y (from the window's top left)  dclick=X,Y  rclick=X,Y  wheel=X,Y,DY (up is +)  key=cmd+k  type=TEXT  press=LABEL (a control by its name)
///   hover=ID (the pointer over a Hover with that id: a chat, a message)
///   tree=FILE (every control: role, name, place, size)  shot=FILE.png
@MainActor enum Stage {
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
  private static func dump(_ nav: Nav, _ store: OracleStore) -> String {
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

  /// a stage never outlives its script: a loop or a hang ends here, with its number
  private static func watchdog(_ seconds: Double) { let t = Thread { Thread.sleep(forTimeInterval: seconds); print("STAGE stuck for \(Int(seconds)) s, stopped"); exit(3) }; t.start() }
  static func run(_ boot: Boot, _ script: String) async {
    setvbuf(stdout, nil, _IOLBF, 0)
    watchdog(Double(boot.argument("limit") ?? "") ?? 40)
    let nav = boot.nav, store = boot.store
    for _ in 0..<80 where window == nil { try? await Task.sleep(for: .seconds(0.1)) }
    guard let w = window else { print("STAGE no window"); exit(2) }
    try? await Task.sleep(for: .seconds(0.2))
    let size = (boot.argument("size") ?? "").split(separator: "x").compactMap { Double($0) }
    place(w, size.count == 2 ? CGSize(width: size[0], height: size[1]) : CGSize(width: 1280, height: 820))
    try? await Task.sleep(for: .seconds(0.25))
    for part in script.split(separator: ";", omittingEmptySubsequences: true) {
      let p = part.split(separator: "=", maxSplits: 1).map(String.init)
      let name = p[0].trimmingCharacters(in: .whitespaces), v = p.count > 1 ? p[1] : ""
      let xy = v.split(separator: ",").compactMap { Double($0) }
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
      case "size": let s = v.split(separator: "x").compactMap { Double($0) }; if s.count == 2 { place(w, CGSize(width: s[0], height: s[1])) }
      case "click": if xy.count == 2 { mouse(w, xy[0], xy[1], .leftMouseDown, .leftMouseUp) }
      case "dclick": if xy.count == 2 { mouse(w, xy[0], xy[1], .leftMouseDown, .leftMouseUp, clicks: 2) }
      case "rclick": if xy.count == 2 { mouse(w, xy[0], xy[1], .rightMouseDown, .rightMouseUp) }
      case "wheel": if xy.count == 3 { await wheel(w, xy[0], xy[1], xy[2]) }
      case "key": key(w, v)
      case "type": (w.firstResponder as? NSTextView)?.insertText(v, replacementRange: NSRange(location: NSNotFound, length: 0))
      case "press": let ok = press(v); print(ok ? "PRESSED \(v)" : "NOT FOUND \(v)")
      case "tree": let t = tree(w); if v.isEmpty { print(t) } else { try? t.write(toFile: v, atomically: true, encoding: .utf8) }
      case "shot": try? await Task.sleep(for: .seconds(0.45)); shoot(v)
      // for proving the real client: do what a button does, and print what the store holds
      case "stop": if let c = nav.chat { store.stopTurn(c) }
      case "menus": NSApp.mainMenu?.items.forEach { top in
        top.submenu?.update()
        top.submenu?.items.filter { !$0.isSeparatorItem && !$0.keyEquivalent.isEmpty }.forEach { print("MENU \(top.title) | \($0.title) | \($0.keyEquivalent.debugDescription) \($0.keyEquivalentModifierMask.rawValue >> 17) enabled=\($0.isEnabled)") }
      }
      case "nav": print("NAV chat=\(nav.chat ?? "-") page=\(nav.page) panel=\(nav.panel.map { "\($0)" } ?? "-") sheet=\(nav.sheet.map { "\($0)" } ?? "-") palette=\(nav.palette) find=\(nav.find ?? "-") asks=\(nav.current?.asks.count ?? 0) \(nav.scroller.numbers)")
      case "allow", "deny": if let c = nav.current, let a = c.asks.first { store.answer(a, in: c.id, name == "allow" ? .allow : .deny(reason: v.isEmpty ? nil : v)) } else { print("NO ASK") }
      case "file": if let c = nav.chat { store.attach([URL(fileURLWithPath: v)], to: c) }
      case "group": let m = v.split(separator: ",").map(String.init); if let t = store.chat(m.first ?? "")?.team { nav.go((try? await store.newGroup(team: t, members: m, name: "stage room")) ?? "") }
      case "job": if let c = nav.chat { try? await store.newJob(for: c, title: v, detail: "", run: true) }
      case "jobstop": if let j = store.jobs.first(where: \.canStop) { store.stop(j) } else { print("NO JOB TO STOP") }
      case "jobs": print(store.jobs.map { "JOB \($0.state) canStop=\($0.canStop) session=\($0.session?.prefix(8) ?? "-") \($0.title) => \(Transcript.oneLine($0.result ?? "-", 50))" }.joined(separator: "\n"))
      case "dump": print(dump(nav, store))
      case "list": print(store.chats.values.sorted { $0.id < $1.id }.map { "ROW \($0.id) [\($0.kind)] \($0.state) unread=\($0.unread) queued=\($0.queued) asks=\($0.asks.count) last=\(Transcript.oneLine($0.last?.text ?? "-", 50))" }.joined(separator: "\n") + "\nCONNECTION \(store.connection) teams=\(store.teams.map { "\($0.id):\($0.bots.count)" }) jobs=\(store.jobs.map { "\($0.state):\($0.title)" })")
      default: print("STAGE unknown step \(name)")
      }
      await Task.yield()
      if ["click", "dclick", "key", "press", "type", "open", "panel", "page", "look", "lang", "size"].contains(name) { try? await Task.sleep(for: .seconds(0.12)) }
    }
    exit(0)
  }

  private static var window: NSWindow? { NSApp.windows.filter { $0.isVisible && $0.frame.width > 200 && $0.styleMask.contains(.titled) }.max { $0.frame.width < $1.frame.width } }
  private static func place(_ w: NSWindow, _ size: CGSize?) {
    if let size { w.setContentSize(size) }
    // behind everything, and past the edge of the last screen, so nobody is disturbed
    let right = NSScreen.screens.map(\.frame.maxX).max() ?? 0
    w.setFrameOrigin(NSPoint(x: right - 1, y: NSScreen.main?.visibleFrame.minY ?? 0))
    w.orderBack(nil)
  }
  private static func mouse(_ w: NSWindow, _ x: Double, _ y: Double, _ down: NSEvent.EventType, _ up: NSEvent.EventType, clicks: Int = 1) {
    let at = NSPoint(x: x, y: (w.contentView?.frame.height ?? 0) - y)
    for c in 1...clicks { for t in [down, up] {
      if let e = NSEvent.mouseEvent(with: t, location: at, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: c, pressure: t == down ? 1 : 0) { w.sendEvent(e) }
    } }
  }
  /// like two fingers on the trackpad: many small steps
  private static func wheel(_ w: NSWindow, _ x: Double, _ y: Double, _ dy: Double) async {
    guard let root = w.contentView, let v = root.hitTest(NSPoint(x: x, y: root.isFlipped ? y : root.frame.height - y)) else { return }
    let target = (v as? NSScrollView) ?? v.enclosingScrollView ?? v
    var left = dy
    while abs(left) > 0.5 {
      let d = max(-60, min(60, left))
      left -= d
      if let c = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: Int32(d), wheel2: 0, wheel3: 0), let e = NSEvent(cgEvent: c) { target.scrollWheel(with: e) }
      try? await Task.sleep(for: .seconds(0.012))
    }
  }
  private static func key(_ w: NSWindow, _ s: String) {
    var flags: NSEvent.ModifierFlags = []
    var c = ""
    for p in s.lowercased().split(separator: "+").map(String.init) {
      switch p { case "cmd": flags.insert(.command); case "shift": flags.insert(.shift); case "alt", "opt": flags.insert(.option); case "ctrl": flags.insert(.control); default: c = p }
    }
    let codes: [String: (String, UInt16)] = ["return": ("\r", 36), "esc": ("\u{1b}", 53), "tab": ("\t", 48), "up": ("\u{F700}", 126), "down": ("\u{F701}", 125), "left": ("\u{F702}", 123), "right": ("\u{F703}", 124), "delete": ("\u{7f}", 51), "space": (" ", 49)]
    let letters: [String: UInt16] = ["a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "9": 25, "7": 26, "8": 28, "0": 29, "o": 31, "u": 32, "i": 34, "p": 35, "l": 37, "j": 38, "k": 40, "n": 45, "m": 46, ".": 47]
    let (chars, code) = codes[c] ?? (c, letters[c] ?? 0)
    // made the way the keyboard makes it: a shortcut with Shift is only found by a real key code and real modifier bits
    guard let real = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: true) else { return }
    real.flags = CGEventFlags(rawValue: UInt64(flags.rawValue))
    let typed = !flags.intersection([.command, .control]).isEmpty
    guard let e = typed ? NSEvent(cgEvent: real) : NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, characters: chars, charactersIgnoringModifiers: chars, isARepeat: false, keyCode: code) else { return }
    // a shortcut goes to the view first, then to the menu bar, like a real key press
    if typed { if !w.performKeyEquivalent(with: e), NSApp.mainMenu?.performKeyEquivalent(with: e) != true { print("KEY \(s) did nothing") } } else { w.sendEvent(e) }
  }

  // ── what the window says to a screen reader: also the quickest way to check names and sizes ──
  /// asked the way VoiceOver asks, so SwiftUI builds its tree. On the main thread: an app that asks itself is answered
  /// on the thread that asks, and from another one SwiftUI deadlocks.
  private static func ask(_ visit: (AXUIElement, String, String, CGRect) -> Bool) {
    func get<T>(_ e: AXUIElement, _ k: String) -> T? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, k as CFString, &v) == .success ? v as? T : nil }
    func rect(_ e: AXUIElement) -> CGRect {
      var p: CFTypeRef?, s: CFTypeRef?, at = CGPoint.zero, size = CGSize.zero
      if AXUIElementCopyAttributeValue(e, kAXPositionAttribute as CFString, &p) == .success { AXValueGetValue(p as! AXValue, .cgPoint, &at) }
      if AXUIElementCopyAttributeValue(e, kAXSizeAttribute as CFString, &s) == .success { AXValueGetValue(s as! AXValue, .cgSize, &size) }
      return CGRect(origin: at, size: size)
    }
    func walk(_ e: AXUIElement, _ depth: Int) -> Bool {
      let role: String = (get(e, kAXRoleAttribute) ?? "").replacingOccurrences(of: "AX", with: "")
      let label = [get(e, kAXDescriptionAttribute), get(e, kAXTitleAttribute), get(e, kAXValueAttribute), get(e, kAXHelpAttribute)].compactMap { $0 as String? }.first { !$0.isEmpty } ?? ""
      if visit(e, role, label, rect(e)) { return true }
      guard depth < 60 else { return false }
      for c in (get(e, kAXChildrenAttribute) as [AXUIElement]?) ?? [] { if walk(c, depth + 1) { return true } }
      return false
    }
    let app = AXUIElementCreateApplication(getpid())
    for w in (get(app, kAXWindowsAttribute) as [AXUIElement]?) ?? [] { if walk(w, 0) { break } }
  }
  static func tree(_ w: NSWindow) -> String {
    var out = ""
    // screen points from the top left of the first screen
    let top = NSScreen.screens.first?.frame.height ?? 0, x = w.frame.minX, y = top - w.frame.maxY
    ask { _, role, label, r in
      // a control that is not laid out yet has no place that can be printed
      let placed = [r.minX, r.minY, r.width, r.height].allSatisfy(\.isFinite)
      if placed, !label.isEmpty || ["Button", "TextField", "TextArea", "PopUpButton", "MenuButton", "CheckBox"].contains(role) { out += "\(role) \"\(label.replacingOccurrences(of: "\n", with: " ").prefix(90))\" at \(Int(r.minX - x)),\(Int(r.minY - y)) size \(Int(r.width))x\(Int(r.height))\n" }
      return false
    }
    return out
  }
  static func press(_ label: String) -> Bool {
    // the control with just this name, else the first one that has it in its name
    var hit: AXUIElement?
    ask { e, role, name, _ in
      guard ["Button", "PopUpButton", "MenuButton", "CheckBox", "RadioButton", "Link"].contains(role), name.localizedCaseInsensitiveContains(label) else { return false }
      let same = name.trimmingCharacters(in: .whitespaces).localizedCaseInsensitiveCompare(label) == .orderedSame
      if hit == nil || same { hit = e }
      return same
    }
    guard let e = hit else { return false }
    return AXUIElementPerformAction(e, kAXPressAction as CFString) == .success
  }
  /// the main window, then any other window of the app (a sheet, a popover) beside it as name-2.png …
  private static func shoot(_ path: String) {
    guard let main = window else { return }
    let others = NSApp.windows.filter { $0.isVisible && $0 !== main && $0.frame.width > 40 && $0.frame.height > 40 && $0.level != .statusBar }
    for (i, w) in ([main] + others).enumerated() {
      let to = i == 0 ? path : path.replacingOccurrences(of: ".png", with: "-\(i + 1).png")
      let p = Process()
      p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
      p.arguments = ["-o", "-x", "-l\(w.windowNumber)", to]
      try? p.run()
      p.waitUntilExit()
      // screencapture puts the screen's colour profile into the picture, with the serial number of the monitor in it
      let plain = Process()
      plain.executableURL = URL(fileURLWithPath: "/usr/bin/sips")
      plain.arguments = ["--matchTo", "/System/Library/ColorSync/Profiles/sRGB Profile.icc", to]
      plain.standardOutput = FileHandle.nullDevice
      try? plain.run()
      plain.waitUntilExit()
      print("SHOT \(to) \(Int(w.frame.width))x\(Int(w.frame.height))")
    }
  }
}
