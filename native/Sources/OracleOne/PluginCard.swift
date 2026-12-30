import AppKit
import OracleCore
import OracleKit
import OracleRun
import SwiftUI

// The card about an app (docs/design-lab.md, "The card"): a floating panel of Oracle One. It grows out of what was pressed in Oracle Desk to the middle of its window, and goes back there.
// Whoever asks for it over the socket can open it, and nothing else: only what is pressed on it does something, and no key says yes. What is drawn on it stands in PluginCardView.swift.
// All places here are points from the top left corner of the main screen, as the window server counts them.

@MainActor @Observable final class PluginCards {
  static let shared = PluginCards()
  /// a card on the screen. from: what it grows out of; base: the window it stands over; all: the panel, with room for the way and the shadow; room: where the card may stand
  struct Stand: Equatable { var id: String, number: Int, from: CGRect?, base: CGRect, all: CGRect, room: CGRect }
  private(set) var stand: Stand?
  /// it has grown to its size; false: it is on its way out, or back
  private(set) var isUp = false
  /// it is back where it came from, and only the line below is still there
  private(set) var isAway = false
  /// one that was taken out: a line says so for ten seconds, with the way back
  private(set) var gone: PluginHost.Gone?
  /// It takes no yes yet. The person presses something in Oracle Desk, and a second press of the same finger is no answer to what comes up there
  var isDeaf: Bool { Date.now < hears || !isUp }
  /// another version stands there since a moment ago, and its button is pale for as long as it takes no press
  private(set) var isFresh = false

  static let width: CGFloat = 560, line: CGFloat = 64, out = 0.36, back = 0.3
  private static let shadow: CGFloat = 70, deaf = 0.6, anew = 1.5
  @ObservationIgnored private var panel: CardPanel?
  @ObservationIgnored private var hears = Date.distantPast
  @ObservationIgnored private var asked = Date.distantPast
  @ObservationIgnored private var wants: (id: String, until: Date)?
  @ObservationIgnored private var number = 0
  @ObservationIgnored private var base: Below?
  @ObservationIgnored private var watch: Task<Void, Never>?
  @ObservationIgnored private var end: Task<Void, Never>?
  @ObservationIgnored private var clicks: Any?

  /// whose card is on the screen
  var open: String? { isLeaving ? nil : stand?.id }
  @ObservationIgnored private var isLeaving = false
  /// whose page the person has asked for on the card
  var went: String? { wants.flatMap { $0.until > .now ? $0.id : nil } }

  // ── who may open it ──
  /// Asked for over the socket, by Oracle Desk or by anybody. One that is up is not replaced. After a press in Oracle Desk a card may come every two seconds; out of nowhere every thirty
  func asked(_ q: PluginAsk) -> PluginCard {
    // (that Oracle Desk is in front only the window server can say; a place in its window anybody can name. In a check it is never in front, and there the place has to do)
    let id = q.id ?? "", from = Below.place(q.at)
    if let open { return PluginCard(up: open == id, why: open == id ? nil : "the card about \(open) is on the screen") }
    let desk = Below.desk(from), isPressed = desk?.isFront ?? false || Boot.shared.isStage && desk != nil && from != nil, pause = isPressed ? 2.0 : 30
    guard -asked.timeIntervalSinceNow >= pause else { return PluginCard(up: false, why: "a card was here a moment ago") }
    asked = .now
    show(id, from: from, over: desk, look: q.look, takesKeys: isPressed)
    return PluginCard(up: true)
  }
  /// pressed in a window of this app: out of the place where the pointer is
  func show(_ id: String) {
    guard open == nil else { return }
    let w = NSApp.keyWindow ?? NSApp.windows.first { $0.isVisible && $0.styleMask.contains(.titled) }
    show(id, from: Below.pointer(in: w?.frame), over: w.map { Below(number: CGWindowID($0.windowNumber), pid: getpid(), frame: Below.flip($0.frame)) }, look: nil, takesKeys: true)
  }

  private func show(_ id: String, from: CGRect?, over: Below?, look: String?, takesKeys: Bool) {
    end?.cancel()
    let screen = Below.screen(over?.frame), room = screen.insetBy(dx: 12, dy: 40), base = over?.frame ?? screen, from = from.flatMap { base.contains(CGPoint(x: $0.midX, y: $0.midY)) ? $0 : nil }
    let most = CGRect(x: base.midX - Self.width / 2, y: room.minY, width: Self.width, height: room.height)
    number += 1
    (self.base, gone, isUp, isAway, isLeaving, isFresh, hears) = (over, nil, false, false, false, false, .now + Self.deaf)
    stand = Stand(id: id, number: number, from: from, base: base, all: (from.map { most.union($0) } ?? most).insetBy(dx: -Self.shadow, dy: -Self.shadow), room: room)
    let p = panel ?? CardPanel()
    panel = p
    p.appearance = look.map { NSAppearance(named: $0 == "dark" ? .darkAqua : .aqua) } ?? nil
    p.put(stand!.all)
    if takesKeys, !Boot.shared.isStage { p.makeKey() }
    // (drawn once as small as what was pressed; from there it grows)
    let me = number
    Task { try? await Task.sleep(for: .milliseconds(30)); guard number == me, !isLeaving else { return }; withAnimation(Motion.isLess ? .easeOut(duration: 0.15) : .spring(duration: Self.out, bounce: 0.06)) { isUp = true } }
    follow()
  }
  /// Another version came while somebody was reading: what is drawn now was not there a moment ago
  func isAnew() {
    (hears, isFresh) = (.now + Self.anew, true)
    let me = number
    Task { repeat { try? await Task.sleep(for: .milliseconds(50)) } while number == me && isDeaf; if number == me { isFresh = false } }
  }
  /// Pressed too early. Whoever presses quickly, one after the other, means none of these: only a press after a pause is for what stands there
  func tooEarly() { hears = max(hears, .now + Self.deaf) }

  // ── away ──
  /// back to where it came from. Nothing has changed by that
  func close() {
    guard stand != nil, !isLeaving else { return }
    isLeaving = true
    watch?.cancel(); clicks.map(NSEvent.removeMonitor); clicks = nil
    withAnimation(Motion.isLess ? .easeOut(duration: 0.15) : .spring(duration: Self.back, bounce: 0)) { isUp = false }
    leave(after: Self.back + 0.06)
  }
  private func leave(after s: Double) {
    end?.cancel()
    end = Task { try? await Task.sleep(for: .seconds(s)); guard !Task.isCancelled else { return }; isAway = true; if gone == nil { stand = nil; panel?.orderOut(nil) } else if s < 5 { leave(after: 10 - s) } else { withAnimation(.easeOut(duration: 0.2)) { gone = nil }; leave(after: 0.25) } }
  }
  /// "Not now", said by the person: that answers the line that asks. One about what was done stays: anybody can bring a card up, and a card that is sent away says nothing about it
  func notNow() { if let id = open { Plugins.host.seen(id, [.new, .waits]) }; close() }
  func takeOut(_ id: String) { gone = Plugins.host.takeOut(id); close() }
  func bringBack() { if let g = gone { Plugins.host.bringBack(g) }; withAnimation(.easeOut(duration: 0.15)) { gone = nil }; leave(after: 0.2) }
  /// Its page in Oracle Desk, which asks four times a second while a card is there, so a moment is enough. From a window of this app Oracle Desk has to come to the front first
  func go(_ id: String) {
    let isThere = base?.isDesk == true
    wants = (id, .now + (isThere ? 1.5 : 5))
    close()
    guard !isThere, !Boot.shared.isStage else { return }
    if let lab = NSRunningApplication.runningApplications(withBundleIdentifier: "com.buildwithoracle.ocnext.desk.lab").first { lab.activate() } else { Sister.desk.open() }
  }

  /// While it is up: the window under it moves or goes, somebody presses beside it, or another app comes to the front. Then it goes, too
  private func follow() {
    watch?.cancel(); clicks.map(NSEvent.removeMonitor); clicks = nil
    guard let base else { return }
    let wasFront = base.isFront
    watch = Task { while !Task.isCancelled { try? await Task.sleep(for: .seconds(0.25)); guard !Task.isCancelled else { return }; if !base.isStill || wasFront && !base.isFront && !NSApp.isActive { close(); return } } }
    if !Boot.shared.isStage { clicks = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { _ in MainActor.assumeIsolated { if !PluginCards.shared.isDeaf { PluginCards.shared.close() } } } }
  }
  /// for a check: a key, as the keyboard sends it to the panel
  func key(_ chars: String, _ code: UInt16) {
    guard let p = panel, let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: p.windowNumber, context: nil, characters: chars, charactersIgnoringModifiers: chars, isARepeat: false, keyCode: code) else { return }
    p.sendEvent(e)
  }
}

/// It floats over Oracle Desk without bringing this app to the front. Of all keys it knows Esc alone: a card may come up while somebody types
private final class CardPanel: NSPanel {
  init() {
    super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    (isOpaque, backgroundColor, hasShadow, hidesOnDeactivate, isReleasedWhenClosed) = (false, .clear, false, false, false)
    (level, animationBehavior, collectionBehavior) = (.floating, .none, [.moveToActiveSpace, .fullScreenAuxiliary, .transient, .ignoresCycle])
    title = "Oracle One"
    contentView = CardHost(rootView: PluginCardStage())
  }
  override var canBecomeKey: Bool { true }
  override func sendEvent(_ e: NSEvent) {
    switch e.type {
    case .keyDown: if e.keyCode == 53 { PluginCards.shared.notNow() }
    case .keyUp: break
    default: super.sendEvent(e)
    }
  }
  override func performKeyEquivalent(with e: NSEvent) -> Bool { true }
  /// (a check has it where its other window is: past the edge of the last screen, where nobody looks)
  func put(_ r: CGRect) {
    if Boot.shared.isStage {
      level = .normal
      setFrame(NSRect(x: (NSScreen.screens.map(\.frame.maxX).max() ?? 0) - 1, y: 0, width: r.width, height: r.height), display: false)
      orderBack(nil)
    } else { setFrame(Below.flip(r), display: false); orderFrontRegardless() }
  }
}
/// (the first press counts, also when another app is in front)
private final class CardHost: NSHostingView<PluginCardStage> {
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
  required init(rootView: PluginCardStage) { super.init(rootView: rootView); sizingOptions = [] }
  @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
}

/// The window a card stands over, as the window server knows it: which it is, whose, and its place. Nothing of what stands in it
struct Below {
  var number: CGWindowID, pid: pid_t, frame: CGRect
  @MainActor var isDesk: Bool { Self.isDesk(pid) }
  @MainActor var isFront: Bool { NSWorkspace.shared.frontmostApplication?.processIdentifier == pid }
  /// it is on the screen, where it was. (Whatever comes to the front between it and the card is another matter: then the card goes, too)
  @MainActor var isStill: Bool {
    guard let w = (CGWindowListCopyWindowInfo([.optionIncludingWindow], number) as? [[String: Any]])?.first, let f = Self.frame(w), w[kCGWindowIsOnscreen as String] as? Bool == true else { return false }
    return abs(f.minX - frame.minX) < 2 && abs(f.minY - frame.minY) < 2 && abs(f.width - frame.width) < 2 && abs(f.height - frame.height) < 2
  }
  private static func frame(_ w: [String: Any]) -> CGRect? { (w[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) } }
  /// by its bundle, and in a check by the program that lies beside this one. (It decides over places alone)
  @MainActor private static func isDesk(_ pid: pid_t) -> Bool {
    guard let a = NSRunningApplication(processIdentifier: pid) else { return false }
    return a.bundleIdentifier?.hasPrefix("com.buildwithoracle.ocnext.desk") == true || Boot.shared.store.isDemo && a.executableURL?.resolvingSymlinksInPath() == Bundle.main.executableURL?.resolvingSymlinksInPath().deletingLastPathComponent().appending(path: "OracleDesk")
  }
  /// The window of Oracle Desk at that place, else its first one. nil: it is not on the screen
  @MainActor static func desk(_ at: CGRect?) -> Below? {
    let all = ((CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]) ?? []).compactMap { w -> Below? in
      guard w[kCGWindowLayer as String] as? Int == 0, let n = w[kCGWindowNumber as String] as? CGWindowID, let pid = w[kCGWindowOwnerPID as String] as? pid_t, let f = frame(w), f.width > 300, f.height > 300, isDesk(pid) else { return nil }
      return Below(number: n, pid: pid, frame: f)
    }
    return at.flatMap { r in all.first { $0.frame.contains(CGPoint(x: r.midX, y: r.midY)) } } ?? all.first { $0.isFront } ?? all.first
  }
  /// what somebody says about a place: four numbers that can be one
  static func place(_ at: [Double]?) -> CGRect? {
    guard let a = at, a.count == 4, a.allSatisfy({ $0.isFinite && abs($0) < 40_000 }), a[2] >= 1, a[3] >= 1, a[2] < 4000, a[3] < 4000 else { return nil }
    return CGRect(x: a[0], y: a[1], width: a[2], height: a[3])
  }
  @MainActor private static var high: CGFloat { NSScreen.screens.first?.frame.height ?? 0 }
  /// between the two ways of counting: AppKit's begins at the bottom of the main screen
  @MainActor static func flip(_ r: CGRect) -> CGRect { CGRect(x: r.minX, y: high - r.maxY, width: r.width, height: r.height) }
  /// what is free for windows on the screen where most of it is
  @MainActor static func screen(_ r: CGRect?) -> CGRect {
    func shared(_ s: NSScreen) -> CGFloat { r.map { let i = flip($0).intersection(s.frame); return i.isNull ? 0 : i.width * i.height } ?? 0 }
    return flip((NSScreen.screens.max { shared($0) < shared($1) }.flatMap { shared($0) > 0 ? $0 : nil } ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900))
  }
  /// a small place around the pointer, when it is in this window (a frame of AppKit's)
  @MainActor static func pointer(in w: NSRect?) -> CGRect? {
    let p = NSEvent.mouseLocation
    return w?.contains(p) == true ? flip(NSRect(x: p.x - 36, y: p.y - 18, width: 72, height: 36)) : nil
  }
}
