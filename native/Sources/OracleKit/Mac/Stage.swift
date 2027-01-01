#if os(macOS)
import AppKit
import OracleCore
import SwiftUI

/// drives an app from the command line and takes its picture, on made-up data and without taking the focus:
///   OracleMaus --scene approval --look dark --lang en --size 1200x800 --do "wait=1;shot=/tmp/a.png"
/// A scene is a list of steps; `--do` adds more. The app quits at the end.
///   open=ID  say=TEXT  draft=TEXT  send  wait=SECONDS  panel=details|needs|none  page=chat|tasks|new|menu|settings
///   sheet=group|job|rename|look|none  palette  search=TEXT  team=ID  find=TEXT  steps  fold=SECTION  quote  attach
///   offline  up=POINTS  bottom  escape  look=dark|light  lang=th|en  text=small|normal|large  size=WxH
///   click=X,Y (from the window's top left)  dclick=X,Y  rclick=X,Y  oclick=X,Y (with Option)  wheel=X,Y,DY (up is +)  key=cmd+k  type=TEXT  press=LABEL (a control by its name)
///   url=ADDRESS (as macOS hands one to the app)
///   (a place may be a name, too: click=[Solis, attic] is the middle of the first button whose name begins with that, [Solis, attic|37] is 37 points under its upper edge)
///   carry=X1,Y1,X2,Y2 (held, taken along and let go there)  pull=X1,Y1,X2,Y2 (pressed and drawn at once)  grab=X1,Y1,X2,Y2 (the same, and it stays down), hang=… (the same after a hold), letgo=X,Y, stay=X,Y,MS (down for so long)
///   mark=WORD (as a Japanese keyboard holds it before it is chosen)  field (what the text field shows)
///   hover=ID (the pointer over a Hover with that id: a chat, a message)
///   follow=FILE (every line that somebody writes at the end of this file is a step, until `quit`: for a check that does something from outside in between)
///   motion=less|full (Reduce Motion, for this app alone)  rings[=still|=turn] (prints how many of the marks for work move, and with a word it waits for that)
///   tree=FILE (every control: role, name, place, size)  shot=FILE.png
@MainActor enum Stage {
  /// a stage never outlives its script: a loop or a hang ends here, with its number
  private static func watchdog(_ seconds: Double) { let t = Thread { Thread.sleep(forTimeInterval: seconds); print("STAGE stuck for \(Int(seconds)) s, stopped"); exit(3) }; t.start() }
  static func run(_ boot: Boot, _ script: String) async {
    setvbuf(stdout, nil, _IOLBF, 0)
    watchdog(Double(boot.argument("limit") ?? "") ?? 40)
    // ten of these may run while somebody works on this Mac: no sign in the Dock, and nothing is seen of the window before it stands where nobody looks
    NSApp.setActivationPolicy(.accessory)
    for _ in 0..<800 where window == nil { try? await Task.sleep(for: .seconds(0.01)) }
    guard let w = window else { print("STAGE no window"); exit(2) }
    // (the size of a check is not the person's. AppKit keeps the last one for the next start, and run with the installed app each check changed how large Oracle Desk came back)
    w.setFrameAutosaveName("")
    w.alphaValue = 0
    // The mouse of this Mac is somebody's: where it happens to lie is no part of a check. (The window opens in the middle of the screen. With the pointer there the page took it for one that lies over it, and
    // held the faces in the order in which they came in: another one from run to run.) What a script does with a mouse goes to the window itself, and that it still hears
    w.ignoresMouseEvents = true
    away(w)
    try? await Task.sleep(for: .seconds(0.2))
    let size = (boot.argument("size") ?? "").split(separator: "x").compactMap { Double($0) }
    place(w, size.count == 2 ? CGSize(width: size[0], height: size[1]) : CGSize(width: 1280, height: 820))
    w.alphaValue = 1
    try? await Task.sleep(for: .seconds(0.25))
    var parts = script.split(separator: ";", omittingEmptySubsequences: true).map(String.init), heard = 0
    while !parts.isEmpty {
      let part = parts.removeFirst()
      let p = part.split(separator: "=", maxSplits: 1).map(String.init)
      let name = p[0].trimmingCharacters(in: .whitespaces), v = p.count > 1 ? named(p[1], w) : ""
      let xy = v.split(separator: ",").compactMap { Double($0) }
      switch name {
      case "follow":
        let lines = ((try? String(contentsOfFile: v, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init), new = lines.dropFirst(heard)
        heard = lines.count
        if new.isEmpty { try? await Task.sleep(for: .seconds(0.1)) }
        parts = new + ["follow=" + v] + parts
      case "quit": exit(0)
      case "size": let s = v.split(separator: "x").compactMap { Double($0) }; if s.count == 2 { place(w, CGSize(width: s[0], height: s[1])) }
      // (like a hand's, by the queue, and it takes a moment: what listens at a view of AppKit hears only this one)
      case "tap": if xy.count == 2 { post(w, .leftMouseDown, xy[0], xy[1]); try? await Task.sleep(for: .milliseconds(70)); post(w, .leftMouseUp, xy[0], xy[1]); try? await Task.sleep(for: .milliseconds(120)) }
      case "click": if xy.count == 2 { mouse(w, xy[0], xy[1], .leftMouseDown, .leftMouseUp) }
      case "dclick": if xy.count == 2 { mouse(w, xy[0], xy[1], .leftMouseDown, .leftMouseUp, clicks: 2) }
      // with Option down
      case "oclick": if xy.count == 2 { post(w, .leftMouseDown, xy[0], xy[1], .option); post(w, .leftMouseUp, xy[0], xy[1], .option); try? await Task.sleep(for: .seconds(0.12)) }
      case "rclick": if xy.count == 2 { post(w, .rightMouseDown, xy[0], xy[1]); post(w, .rightMouseUp, xy[0], xy[1]); try? await Task.sleep(for: .seconds(0.12)) }
      case "carry": if xy.count == 4 { await carry(w, xy) }
      // held still first, for as long as a hold takes, and then taken along
      case "held": if xy.count == 4 { await carry(w, xy, still: true) }
      case "pull", "grab": if xy.count == 4 { await carry(w, xy, holds: false, stays: name == "grab") }
      case "hang": if xy.count == 4 { await carry(w, xy, still: true, stays: true) }
      // what gets a click there: that view and those around it, the innermost first
      case "hit":
        if xy.count == 2, let root = w.contentView {
          var v = root.hitTest(NSPoint(x: xy[0], y: root.frame.height - xy[1])), all: [String] = []
          while let x = v, all.count < 9 { let f = x.convert(x.bounds, to: nil); all.append("\(String(describing: type(of: x)).prefix(60)) \(Int(f.minX)),\(Int(root.frame.height - f.maxY)) \(Int(f.width))x\(Int(f.height))"); v = x.superview }
          print("HIT " + (all.isEmpty ? "nothing" : all.joined(separator: " < ")))
        }
      // down for so many milliseconds, and up again: stay=X,Y,MS
      case "stay":
        if xy.count == 3 {
          post(w, .leftMouseDown, xy[0], xy[1])
          let until = ContinuousClock.now + .milliseconds(Int(xy[2]))
          while ContinuousClock.now < until { try? await Task.sleep(for: .milliseconds(20)); post(w, .leftMouseDragged, xy[0], xy[1]) }
          post(w, .leftMouseUp, xy[0], xy[1]); try? await Task.sleep(for: .seconds(0.12))
        }
      case "letgo": if xy.count == 2 { post(w, .leftMouseUp, xy[0], xy[1]); try? await Task.sleep(for: .seconds(0.12)) }
      case "wheel": if xy.count == 3 { await wheel(w, xy[0], xy[1], xy[2]) }
      case "key": key(w, v)
      case "type": (w.firstResponder as? NSTextView)?.insertText(v, replacementRange: NSRange(location: NSNotFound, length: 0))
      case "mark": (w.firstResponder as? NSTextView)?.setMarkedText(v, selectedRange: NSRange(location: (v as NSString).length, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0))
      case "field": print("FIELD \"\((w.firstResponder as? NSTextView)?.string ?? "-")\" draft \"\(boot.nav.conversation?.draft ?? "-")\" files \((boot.nav.conversation?.files ?? []).map { "\($0.name) \($0.mediaType)\($0.path.isEmpty ? " on its way" : "")" }) \(boot.nav.conversation?.problem.map { "problem \"\(Say.problem($0))\"" } ?? "")")
      // as macOS hands an address to the app: url=oracle-one://chat/ID
      case "url": if let u = URL(string: v) { NSApp.delegate?.application?(NSApp, open: [u]) }
      case "press": let ok = press(v); print(ok ? "PRESSED \(v)" : "NOT FOUND \(v)")
      // Reduce Motion, for this app alone, and told to it as macOS tells it: the setting of this Mac is the person's
      // (less and full are ours. on and off are for the plugins that draw by themselves, OracleDesk/Guests.swift)
      case "motion" where ["less", "full"].contains(v): Motion.pretended = v == "less"; switched = .now
      case "rings": await rings(v)
      case "tree": let t = tree(w); if v.isEmpty { print(t) } else { try? t.write(toFile: v, atomically: true, encoding: .utf8) }
      // appears=WORDS: goes on as soon as they stand there, after 25 seconds at the latest. How long a busy computer takes no script can know
      case "appears":
        let last = ContinuousClock.now + .seconds(25)
        var isThere = tree(w).contains(v)
        while !isThere, ContinuousClock.now < last { try? await Task.sleep(for: .milliseconds(100)); isThere = tree(w).contains(v) }
        print(isThere ? "SEEN \(v)" : "NOT SEEN \(v)")
      case "shot": try? await Task.sleep(for: .seconds(0.45)); shoot(v)
      // for proving the real client: do what a button does, and print what the store holds
      case "menus": NSApp.mainMenu?.items.forEach { top in
        top.submenu?.update()
        top.submenu?.items.filter { !$0.isSeparatorItem && !$0.keyEquivalent.isEmpty }.forEach { print("MENU \(top.title) | \($0.title) | \($0.keyEquivalent.debugDescription) \($0.keyEquivalentModifierMask.rawValue >> 17) enabled=\($0.isEnabled)") }
      }
      default: if !(await step(name, v, boot)) { print("STAGE unknown step \(name)") }
      }
      await Task.yield()
      if ["click", "dclick", "key", "press", "type", "open", "panel", "page", "look", "lang", "size"].contains(name) { try? await Task.sleep(for: .seconds(0.12)) }
    }
    exit(0)
  }

  private static var window: NSWindow? { NSApp.windows.filter { $0.isVisible && $0.frame.width > 200 && $0.styleMask.contains(.titled) }.max { $0.frame.width < $1.frame.width } }
  private static var switched = ContinuousClock.now, seen = Set<CALayer>()
  /// Looks at the marks of those at work for a third of a second: how many have moved, how many have an order to, how many stood, and how many are other ones than in the last look. (Where Core Animation has
  /// each of them at that moment, and not only what it was told.) until: still or turn, and it looks again until it is so, ten times at most
  private static func rings(_ until: String) async {
    func all(_ v: NSView) -> [Moving] { ((v as? Moving).map { [$0] } ?? []) + v.subviews.flatMap(all) }
    func now() -> [CALayer: String] {
      let marks = NSApp.windows.filter(\.isVisible).compactMap(\.contentView).flatMap(all).flatMap { $0.layer?.sublayers ?? [] }
      return Dictionary(marks.map { l in let p = l.presentation() ?? l; return (l, "\(p.transform.m11) \(p.transform.m12) \(p.transform.m42) \(p.opacity)") }) { a, _ in a }
    }
    for look in 1...10 {
      let since = Int((ContinuousClock.now - switched) / .milliseconds(1)), first = now()
      var moved = Set<CALayer>(), isSame = true
      for _ in 0..<6 {
        try? await Task.sleep(for: .milliseconds(50))
        let at = now()
        isSame = isSame && Set(at.keys) == Set(first.keys)
        for (l, place) in at where first[l] != nil && first[l] != place { moved.insert(l) }
      }
      // (one in which some of them were made anew says nothing)
      guard look == 10 || isSame && (until.isEmpty || moved.isEmpty == (until == "still")) else { continue }
      print("RINGS \(moved.count) move, \(first.keys.count { $0.animationKeys()?.isEmpty == false }) told to, \(first.count - moved.count) stand, \(first.keys.count { !seen.contains($0) }) new, \(since) ms after the switch")
      seen = Set(first.keys)
      return
    }
  }
  /// [NAME] or [NAME|37] in a step: where the first button stands whose name begins with that, its middle, or so many points under its upper edge. So a check presses what it means, and not where that stood once
  private static func named(_ v: String, _ w: NSWindow) -> String {
    guard v.hasPrefix("[") || v.contains(",[") else { return v }
    return v.replacing(/\[([^\]|]+)(?:\|(\d+))?\]/) { m in
      let top = NSScreen.screens.first?.frame.height ?? 0
      var at: CGRect?
      ask { _, role, label, r in if role == "Button", label.hasPrefix(m.1), r.width > 0 { at = r }; return at != nil }
      guard let at else { print("NOT FOUND \(m.1)"); return "-1,-1" }
      return "\(Int(at.midX - w.frame.minX)),\(Int((m.2.flatMap { Double($0) }.map { at.minY + $0 } ?? at.midY) - (top - w.frame.maxY)))"
    }
  }
  private static func away(_ w: NSWindow) { w.setFrameOrigin(NSPoint(x: (NSScreen.screens.map(\.frame.maxX).max() ?? 0) - 1, y: NSScreen.main?.visibleFrame.minY ?? 0)) }
  private static func place(_ w: NSWindow, _ size: CGSize?) {
    if let size { w.setContentSize(size) }
    // behind everything, and past the edge of the last screen, so nobody is disturbed
    away(w)
    w.orderBack(nil)
  }
  private static func mouse(_ w: NSWindow, _ x: Double, _ y: Double, _ down: NSEvent.EventType, _ up: NSEvent.EventType, clicks: Int = 1) {
    let at = NSPoint(x: x, y: (w.contentView?.frame.height ?? 0) - y)
    for c in 1...clicks { for t in [down, up] {
      if let e = NSEvent.mouseEvent(with: t, location: at, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: c, pressure: t == down ? 1 : 0) { w.sendEvent(e) }
    } }
  }
  /// by the app's own queue, like a hand's: whoever asks for the event that is on now finds this one
  private static func post(_ w: NSWindow, _ t: NSEvent.EventType, _ x: Double, _ y: Double, _ flags: NSEvent.ModifierFlags = []) {
    if let e = NSEvent.mouseEvent(with: t, location: NSPoint(x: x, y: (w.contentView?.frame.height ?? 0) - y), modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { NSApp.postEvent(e, atStart: false) }
  }
  /// held with the left button, taken along while it is down, and let go there: x1,y1,x2,y2
  private static func carry(_ w: NSWindow, _ p: [Double], holds: Bool = true, still: Bool = false, stays: Bool = false) async {
    post(w, .leftMouseDown, p[0], p[1])
    // (A hand is never quite still, and a trackpad goes on telling how hard it is pressed: so it is here. The tap of a button gives up after three quarters of a second only, and until then
    // whatever else listens on it waits: a hold on a Mac takes that long, and one of a face at a side a third of a second more)
    if still { for _ in 1...13 { try? await Task.sleep(for: .milliseconds(100)); post(w, .leftMouseDragged, p[0], p[1]) } } else { try? await Task.sleep(for: .seconds(holds ? 0.7 : 0.05)) }
    for i in 1...15 { let k = Double(i) / 15; post(w, .leftMouseDragged, p[0] + (p[2] - p[0]) * k, p[1] + (p[3] - p[1]) * k); try? await Task.sleep(for: .milliseconds(16)) }
    try? await Task.sleep(for: .seconds(0.5)); if stays { return }; post(w, .leftMouseUp, p[2], p[3]); try? await Task.sleep(for: .seconds(0.12))
  }
  /// like two fingers on the trackpad: many small steps
  private static func wheel(_ w: NSWindow, _ x: Double, _ y: Double, _ dy: Double) async {
    // (a place for hitTest is told as the view above sees it, and the window counts from below)
    guard let root = w.contentView, let v = root.hitTest(NSPoint(x: x, y: root.frame.height - y)) else { return }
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
    // (A hair beside a whole point is that point. The page of Oracle Desk is laid a fiftieth of a point aside now and then, on purpose: macOS 27.3 tells 24 for it, 27.0 tells 23.98, and cut off that was 23)
    func whole(_ v: CGFloat) -> Int { abs(v - v.rounded()) < 0.05 ? Int(v.rounded()) : Int(v) }
    ask { _, role, label, r in
      // a control that is not laid out yet has no place that can be printed
      let placed = [r.minX, r.minY, r.width, r.height].allSatisfy(\.isFinite)
      if placed, !label.isEmpty || ["Button", "TextField", "TextArea", "PopUpButton", "MenuButton", "CheckBox"].contains(role) { out += "\(role) \"\(label.replacingOccurrences(of: "\n", with: " ").prefix(90))\" at \(whole(r.minX - x)),\(whole(r.minY - y)) size \(whole(r.width))x\(whole(r.height))\n" }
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
      // without the permission to record the screen the window draws itself: the same picture, without its shadow and the window's buttons
      if p.terminationStatus != 0, let v = w.contentView?.superview ?? w.contentView, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
        v.cacheDisplay(in: v.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: to))
      }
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
#endif
