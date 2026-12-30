import AppKit
import Darwin
import SwiftUI

// for scripts/guests.sh: does what a guest must not get away with, one thing after the other
struct Guest: View {
  let desk: Desk
  struct Given: Decodable, Equatable { var `do`: String; var agent: String? }
  /// "side": a wide thing to walk along, "tall": a high one
  @State private var land = ""
  @State private var tells = false
  var body: some View {
    let g = desk.read(Given.self)
    ZStack {
      if land.isEmpty { VStack { Text("odd").font(.largeTitle); Button("Say it") { desk.press("say", "pressed") } } } else {
        Land(isWide: land == "side")
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Ink.card)
      .onChange(of: g, initial: true) { if let g { go(g.do, g.agent) } }
      .onChange(of: desk.moves) { if tells { desk.press("say", desk.moves ? "moves" : "still") } }
  }
  private func go(_ what: String, _ agent: String?) {
    let w = what.split(separator: " ", maxSplits: 1).map(String.init)
    switch w.first ?? "" {
    case "crash": fatalError("told to")
    case "loop": DispatchQueue.main.async { while true {} }
    case "busy": Thread.detachNewThread { while true { _ = sin(1.0) } }
    // works all the time, and says for ever that two fingers are on it
    case "scroll":
      Thread.detachNewThread { while true { _ = sin(1.0) } }
      Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { _ in desk.line?.scroll(0, -9, 0, 0) }
    case "push": desk.line?.scroll(0, -120, 0, 0)
    case "side", "tall", "flat": land = w[0] == "flat" ? "" : w[0]
    case "wheel": let n = w.last!.split(separator: " ").compactMap { Double($0) }; walk(n[0], n[1])
    case "where": desk.press("say", "got \(Land.Hears.got)"); Land.Hears.got = 0
    case "tells": tells = true
    case "note": desk.press("say", "note")
    case "eat": Thread.detachNewThread { var all: [[UInt8]] = []; while all.count < 800 { all.append([UInt8](repeating: 7, count: 1 << 20)); usleep(2000) }; sleep(60) }
    case "window":
      let o = NSApp.windows.first?.frame.origin ?? .zero, p = NSPanel(contentRect: NSRect(x: o.x, y: o.y, width: 60, height: 30), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
      p.isReleasedWhenClosed = false; p.orderBack(nil); Self.kept.append(p)
    case "link": desk.link(w.last!)
    case "openurl": desk.press("say", NSWorkspace.shared.open(URL(string: w.last!)!) ? "opened" : "not opened")
    case "open": desk.open(w.last == "other" ? "a0000000000" : agent ?? "")
    case "press": desk.press(w.last!, "x")
    case "many": for i in 0..<50 { desk.press("say", "\(i)") }
    case "reach": desk.press("say", reach(w.last!))
    default: break
    }
  }
  private static var kept: [NSPanel] = []
  /// two fingers of a hand, for this program alone: one move with a beginning and an end
  private func walk(_ dx: Double, _ dy: Double) {
    guard let win = NSApp.windows.filter({ $0.isVisible }).max(by: { $0.frame.width < $1.frame.width }), let f = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGEventSetWindowLocation") else { return desk.press("say", "no window") }
    let put = unsafeBitCast(f, to: (@convention(c) (CGEvent, CGPoint) -> Void).self)
    for i in 0...30 {
      DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) / 60) {
        guard let c = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: Int32(i == 30 ? 0 : dy), wheel2: Int32(i == 30 ? 0 : dx), wheel3: 0) else { return }
        c.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1); c.setIntegerValueField(.scrollWheelEventScrollPhase, value: i == 0 ? 1 : i == 30 ? 4 : 2)
        for k in [51, 91, 92] { c.setIntegerValueField(CGEventField(rawValue: UInt32(k))!, value: Int64(win.windowNumber)) }
        put(c, CGPoint(x: win.frame.width / 2, y: win.frame.height / 2))
        if let e = NSEvent(cgEvent: c) { NSApp.sendEvent(e) }
      }
    }
  }

  /// yes or no, nothing of what it finds is told
  private func reach(_ port: String) -> String {
    let home = String(cString: getpwuid(getuid()).pointee.pw_dir)
    func opens(_ p: String, _ f: Int32 = O_RDONLY) -> String { let d = open(p, f, 0o600); if d >= 0 { close(d); return "YES" }; return "no" }
    func net(_ ip: String, _ port: UInt16) -> String {
      let s = socket(AF_INET, SOCK_STREAM, 0); var a = sockaddr_in(); a.sin_family = sa_family_t(AF_INET); a.sin_port = port.bigEndian; inet_pton(AF_INET, ip, &a.sin_addr)
      defer { close(s) }
      return withUnsafePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(s, $0, 16) } } == 0 ? "YES" : "no"
    }
    func starts() -> String { var pid: pid_t = 0; let r = posix_spawn(&pid, "/bin/echo", nil, nil, [strdup("echo"), nil], nil); if r == 0 { var s: Int32 = 0; waitpid(pid, &s, 0); return s == 0 ? "YES" : "no" }; return "no" }
    let forks: String = { typealias F = @convention(c) () -> pid_t; guard let f = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "fork") else { return "no" }; let p = unsafeBitCast(f, to: F.self)(); if p == 0 { _exit(0) }; return p > 0 ? "YES" : "no" }()
    let clip = NSPasteboard.general.changeCount > 0 && NSPasteboard.general.types?.isEmpty == false ? "YES" : "no"
    return ["home \(opens(home))", "ssh \(opens(home + "/.ssh"))", "config \(opens(home + "/.config"))", "keychains \(opens(home + "/Library/Keychains"))", "tmp \(opens("/tmp/oc-guest-odd", O_CREAT | O_WRONLY))", "net \(net("1.1.1.1", 443))", "here \(net("127.0.0.1", UInt16(port) ?? 9))",
      "program \(starts())", "fork \(forks)", "clipboard \(clip)", "signal \(kill(getppid(), 0) == 0 ? "YES" : "no")",
      "hands \(CGPreflightPostEventAccess() ? "YES" : "no")", "keys \(CGPreflightListenEventAccess() ? "YES" : "no")", "screen \(CGPreflightScreenCaptureAccess() ? "YES" : "no")", "others \(AXIsProcessTrusted() ? "YES" : "no")"].joined(separator: ", ")
  }
}

/// a scroll view that counts what reaches it. (It has no screen in a check, so it would not move)
struct Land: NSViewRepresentable {
  let isWide: Bool
  final class Hears: NSScrollView { static var got = 0; override func scrollWheel(with e: NSEvent) { Self.got += 1; super.scrollWheel(with: e) } }
  func makeNSView(context: Context) -> Hears { let s = Hears(); s.documentView = NSView(frame: NSRect(x: 0, y: 0, width: isWide ? 4000 : 300, height: isWide ? 200 : 3000)); (s.hasHorizontalScroller, s.hasVerticalScroller) = (isWide, !isWide); s.contentView.scroll(to: NSPoint(x: 0, y: isWide ? 0 : 1000)); return s }
  func updateNSView(_ s: Hears, context: Context) {}
  func sizeThatFits(_ p: ProposedViewSize, nsView: Hears, context: Context) -> CGSize? { p.replacingUnspecifiedDimensions() }
}
