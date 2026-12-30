import AppKit
import ExtensionFoundation
import Observation
import OracleCore
import OracleKit

extension AppExtensionPoint {
  /// "<our bundle id>.guest". The bundle has to say so, too: Contents/Extensions/guest.appexpt, which scripts/app.sh writes
  @Definition public static var guest: AppExtensionPoint { Name("guest"); UserInterface(true); Scope(restriction: .none) }
}

/// Every guest of this app: made and checked once, shown to macOS, alive for as long as somebody looks and a minute longer, and ended when it takes too much. One that was ended
/// for what it did does not begin again by itself
@MainActor @Observable public final class GuestHouse {
  public static let shared = GuestHouse()
  public enum State: Equatable, Sendable {
    /// not here yet · compiled at this moment · macOS waits for the person's switch · can be shown · it did something, and stands still until somebody says so · not possible, and why
    case none, making, asks, ready, ended(End), no(String)
  }
  public enum End: Equatable, Sendable { case crashed, silent, other, greedy(Int), large(Int), windows }
  /// seconds: how long it lives when nobody looks; how often it is looked at; how long it may take more than `share` of a core. And bytes of memory, and how long a word about a window stands there
  public struct Pace: Sendable { public var away = 60.0, look = 2.0, long = 10.0, share = 0.1, hint = 10.0, memory = 500 << 20; public init() {} }

  public struct One: Sendable {
    public var guest: PluginGuest, name: String, state = State.none
    /// what the person should know, for ten seconds: it wanted a window
    public var hint: String?
    var cdhash = "", identity: AppExtensionIdentity?
  }
  /// what nobody draws: it changes every two seconds, and by the guest's own doing
  private struct Life {
    var pid: pid_t = 0, seats = 0, left = Date.now, touched = Date.distantPast, took: [(at: Date, cpu: Double)] = [], windows = 0, isEnding = false, refused = 0
    weak var view: NSView?
  }
  public private(set) var all: [String: One] = [:]
  @ObservationIgnored private var lives: [String: Life] = [:]
  /// two fingers of the person's move over these now
  public private(set) var walked: Set<String> = []
  /// an address that a guest wants to have opened: nothing happens before the person has seen it
  public var link: (id: String, address: String)?
  /// for a check, which has no pointer: it is over the guest, or not. nil: the real one counts
  public var isPointed: Bool?
  @ObservationIgnored public var pace = Pace()
  /// not for somebody who asked for less motion, nor when the battery has to last
  @ObservationIgnored public var mayMove: @MainActor () -> Bool = { !Motion.isLess && !ProcessInfo.processInfo.isLowPowerModeEnabled }
  /// for a check: did a hand of the person's do this. In the app: `touches`
  @ObservationIgnored public var hand: (NSView?) -> Bool = GuestHouse.touches
  /// and are two fingers over it, or does a hand draw something along. In the app: `walks`
  @ObservationIgnored public var fingers: (NSView?) -> Bool = GuestHouse.walks
  /// for whoever made it: how it fares, each time that is something else
  @ObservationIgnored private var tells: (_ id: String, _ hash: String, _ fares: String) -> Void = { _, _, _ in }
  @ObservationIgnored private var told: [String: String] = [:]

  @ObservationIgnored private var folder: URL?
  @ObservationIgnored private var files: (String) async -> GuestFiles? = { _ in nil }
  @ObservationIgnored private var registers = false
  @ObservationIgnored private var kept: Set<String>?
  @ObservationIgnored private var monitor: AppExtensionPoint.Monitor?
  @ObservationIgnored private var clock: Task<Void, Never>?
  @ObservationIgnored private var eyes: [NSObjectProtocol] = []
  private let host = Bundle.main.bundleIdentifier ?? ""
  private struct Book: Codable { struct Line: Codable { var hash: String, cdhash: String, app: String }; var guests: [String: Line] = [:] }

  /// folder: where the made ones lie. files: asks Oracle One for the source that the person said yes to. registers: false in a run for a picture or a check, which only
  /// shows what lies in this app's own bundle
  public func begin(folder: URL, registers: Bool, files: @escaping (String) async -> GuestFiles?, tells: @escaping (String, String, String) -> Void) { (self.folder, self.registers, self.files, self.tells) = (folder, registers, files, tells) }
  public func state(_ id: String) -> State { all[id]?.state ?? .none }

  // ── to be there ──
  /// somebody looks at its place. Makes it when it is not there yet
  func enter(_ id: String, _ g: PluginGuest, _ name: String) {
    if let o = all[id], o.guest.hash != g.hash { end(id); (all[id], lives[id]) = (nil, nil) }
    if all[id] == nil { all[id] = One(guest: g, name: name) }
    lives[id, default: Life()].seats += 1
    wake(id)
    tick()
  }
  func leave(_ id: String) {
    if all[id]?.hint != nil { all[id]!.hint = nil }
    if let n = lives[id]?.seats, n > 0 { lives[id]!.seats = n - 1; lives[id]!.left = .now }
  }
  /// the person wants it again after it was ended, or after something did not work
  public func again(_ id: String) { switch state(id) { case .ended, .no: all[id]?.state = .none; all[id]?.hint = nil; lives[id]?.windows = 0; wake(id); default: break } }
  /// The list has come, and these are on: every other one is ended and taken out of macOS's list, with its files
  public func keep(_ on: Set<String>) {
    guard on != kept else { return }
    kept = on
    for id in all.keys where !on.contains(id) { end(id); (all[id], lives[id], told[id]) = (nil, nil, nil) }
    guard registers, let folder else { return }
    let gone = book.guests.filter { !on.contains($0.key) }
    guard !gone.isEmpty else { return }
    book.guests = book.guests.filter { on.contains($0.key) }
    Task {
      await Task.detached { for (id, l) in gone { Self.unregister(folder.appending(path: l.app)); try? FileManager.default.removeItem(at: folder.appending(path: id)) } }.value
      await watch()
      look()
    }
  }

  /// (its names become paths: only those that we would write ourselves)
  private var book: Book {
    get {
      var b = folder.flatMap { try? Data(contentsOf: $0.appending(path: "guests.json")) }.flatMap { try? JSONDecoder().decode(Book.self, from: $0) } ?? Book()
      b.guests = b.guests.filter { id, l in id.wholeMatch(of: /[a-z][a-z0-9-]{1,23}/) != nil && l.app.hasPrefix(id + "/") && l.app.dropFirst(id.count + 1).wholeMatch(of: /[0-9a-f]{12}\/[^\/]+\.app/) != nil }
      return b
    }
    set { if let folder, let d = try? JSONEncoder().encode(newValue) { try? d.write(to: folder.appending(path: "guests.json"), options: .atomic) } }
  }
  private func wake(_ id: String) {
    guard all[id]?.state == State.none else { return }
    all[id]!.state = .making
    let hash = all[id]!.guest.hash
    Task {
      let now: State
      do {
        let made = try await ready(id, hash)
        guard all[id]?.guest.hash == hash else { return }
        all[id]!.cdhash = made
        await watch()
        now = .asks
      } catch { now = .no(String(describing: error)) }
      guard all[id]?.guest.hash == hash, all[id]?.state == .making else { return }
      become(id, now)
      if now == .asks { look(); tell(id) }
    }
  }
  /// In our own bundle; or made before out of the same source, and still good; or made now. What is checked here is what the line to it asks for later (cdhash)
  private func ready(_ id: String, _ hash: String) async throws -> String {
    let n = GuestName(id, host: host)
    if let mine = Self.inside(n) {
      let f = GuestCheck.view(mine, n)
      guard f.wrong.isEmpty else { throw PluginRefused(f.wrong.joined(separator: "\n")) }
      return f.cdhash
    }
    guard registers, let folder else { throw PluginRefused("this run shows no guest but one of its own bundle") }
    if let l = book.guests[id], l.hash == hash {
      let app = folder.appending(path: l.app), f = await Task.detached { GuestCheck.app(app, n) }.value
      if f.wrong.isEmpty, f.cdhash == l.cdhash { try await Self.register(app); return f.cdhash }
    }
    guard let g = await files(id), g.hash == hash else { throw PluginRefused("Oracle One did not give its source") }
    // (each version has a folder of its own. In the place of the old one macOS would lose the new one, too, when it hears that the old one is gone)
    let v = "\(id)/\(hash.prefix(12))", to = folder.appending(path: v), old = book.guests[id].map { folder.appending(path: $0.app) }
    let made = try await Task.detached(priority: .utility) {
      try GuestMaker.wrap(GuestMaker.compile(g.source), n, name: g.name, in: to)
    }.value
    guard all[id]?.guest.hash == hash else { throw PluginRefused("another version came") }
    book.guests[id] = Book.Line(hash: hash, cdhash: made.cdhash, app: "\(v)/\(made.app.lastPathComponent)")
    if let old, old != made.app { await Task.detached { Self.unregister(old); try? FileManager.default.removeItem(at: old.deletingLastPathComponent()) }.value }
    try await Self.register(made.app)
    return made.cdhash
  }
  private static func inside(_ n: GuestName) -> URL? {
    guard let at = Bundle.main.bundleURL.pathExtension == "app" ? Bundle.main.bundleURL.appending(path: "Contents/Extensions") : nil else { return nil }
    return ((try? FileManager.default.contentsOfDirectory(at: at, includingPropertiesForKeys: nil)) ?? []).first { $0.pathExtension == "appex" && Bundle(url: $0)?.bundleIdentifier == n.view }
  }
  /// macOS takes an extension in when the app round it is started once, as it does for any app. Ours is a script that ends at once; nothing of it is seen
  private static func register(_ app: URL) async throws {
    let r = try await Task.detached { try GuestMaker.run("/usr/bin/open", ["-g", "-j", app.path], time: 60) }.value
    guard r.code == 0 else { throw PluginRefused("macOS did not take it in: " + String(decoding: r.out, as: UTF8.self)) }
  }
  nonisolated static func unregister(_ app: URL) { _ = try? GuestMaker.run("/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister", ["-u", app.path], time: 20) }

  // ── what macOS says ──
  /// With a new monitor each time: one that is there does not hear when we take something out, and might still have the program of the version before
  private func watch() async {
    do { monitor = try await AppExtensionPoint.Monitor(appExtensionPoint: .guest) } catch { for id in all.keys where all[id]!.state == .making { all[id]!.state = .no("this program has no place for guests: \(error)") }; return }
    // (a switch in macOS's list changes it, and so does whatever is registered)
    observe()
  }
  private func observe() { guard let monitor else { return }; withObservationTracking { _ = monitor.state } onChange: { Task { @MainActor in GuestHouse.shared.observe(); GuestHouse.shared.look() } } }
  /// Which of ours are switched on. Others may have been made for the same point by somebody else: nobody asks for them
  private func look() {
    guard let monitor else { return }
    let on = monitor.identities
    for (id, o) in all where [.asks, .ready].contains(o.state) {
      let mine = on.first { $0.bundleIdentifier == GuestName(id, host: host).view }
      if o.identity != mine { all[id]!.identity = mine }
      let now: State = mine == nil ? .asks : .ready
      if o.state != now { all[id]!.state = now; if now == .asks { end(id); tell(id) } }
    }
  }

  // ── life ──
  func began(_ id: String, _ pid: pid_t) { guard all[id] != nil else { return }; let new = lives[id]?.pid != pid; (lives[id]!.pid, lives[id]!.took, lives[id]!.isEnding, lives[id]!.touched) = (pid, [], false, .now); if new, all[id]!.state == .ready { tell(id) } }
  func refused(_ id: String) { lives[id]?.refused += 1 }
  /// for a check: so often it said something without a hand of the person's, and nothing was done
  public func refusals(_ id: String) -> Int { lives[id]?.refused ?? 0 }
  /// for a check: as if another program answered than the one that was looked at
  public func forge(_ id: String) { all[id]?.cdhash = String(repeating: "0", count: 40) }
  /// more: a pointer that has just moved counts for so many seconds, because so long the guest may move, too
  func touched(_ id: String, more: Double = 0) { lives[id]?.touched = .now + more }
  /// where it draws, to look for a hand there
  func stands(_ id: String, _ v: NSView?) { lives[id]?.view = v }
  /// for a check: where it draws
  public func view(_ id: String) -> NSView? { lives[id]?.view }
  /// its process is gone, or the line to it. Nothing bad when we ended it ourselves
  func gone(_ id: String, _ why: End) {
    guard let o = all[id], o.state == .ready else { return }
    lives[id]?.pid = 0
    if lives[id]?.isEnding != true { become(id, .ended(why)) }
  }
  func stop(_ id: String, _ why: End) { end(id); if all[id] != nil { become(id, .ended(why)) } }
  private func become(_ id: String, _ s: State) { all[id]!.state = s; if s != .asks { tell(id) } }
  /// (words for whoever wrote it, not for the person: GuestPlace has those)
  private func tell(_ id: String) {
    guard let o = all[id] else { return }
    let s: String
    switch o.state {
    case .none, .making: return
    case .asks: s = "waits for macOS's switch, which the person sees on its page in Oracle Desk"
    case .ready: s = "draws"
    case .no(let why): s = "cannot be shown: " + why
    case .ended(let e): s = "stopped: " + { switch e {
      case .crashed: "it crashed"
      case .silent: "it did not answer"
      case .other: "another program answered in its name"
      case .greedy(let n): "it took \(n) % of a processor core while nobody touched it"
      case .large(let n): "it took \(n) MB of memory"
      case .windows: "it kept opening windows of its own"
      } }() + ". The closed parts stand there until the person presses Try again, or there is a new version"
    }
    if told[id] != s { told[id] = s; tells(id, o.guest.hash, s) }
  }
  private func end(_ id: String) {
    guard let l = lives[id] else { return }
    lives[id]!.isEnding = true
    // (the number may belong to somebody else by now)
    if l.pid > 1, Self.path(l.pid).hasSuffix(".appex/Contents/MacOS/view") { kill(l.pid, SIGKILL) }
    (lives[id]!.pid, lives[id]!.took) = (0, [])
    if walked.contains(id) { walked.remove(id) }
  }
  /// for a check: how many guests macOS has for us, switched on, not yet, and switched off
  public var counts: String { monitor.map { "\($0.state.identities.count) on, \($0.state.unapprovedCount) not asked yet, \($0.state.disabledCount) off" } ?? "not looked" }
  /// for a check: its process
  public func process(_ id: String) -> pid_t { lives[id]?.pid ?? 0 }

  /// Runs only while a guest does
  private func tick() {
    guard clock == nil else { return }
    let names = [NSWindow.didChangeOcclusionStateNotification, NSWindow.didChangeScreenNotification, NSWindow.didMoveNotification, NSWindow.didResizeNotification, NSWindow.didExposeNotification]
    eyes = names.map { NotificationCenter.default.addObserver(forName: $0, object: nil, queue: .main) { n in MainActor.assumeIsolated { if let w = n.object as? NSWindow, Self.isForeign(w) { GuestHouse.shared.shut(w) } } } }
    clock = Task {
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(pace.look))
        for id in all.keys { check(id) }
        if all.values.contains(where: { $0.state == .asks }) { look() }
        for w in NSApp.windows where Self.isForeign(w) { shut(w) }
        if lives.values.allSatisfy({ $0.pid == 0 && $0.seats == 0 }) { break }
      }
      for e in eyes { NotificationCenter.default.removeObserver(e) }
      (clock, eyes) = (nil, [])
    }
  }
  private func check(_ id: String) {
    guard let l = lives[id], l.pid > 1 else { return }
    let now = Date.now
    if l.seats == 0, now.timeIntervalSince(l.left) >= pace.away { return end(id) }
    // (we look for the hand ourselves. What the guest says of it counts for nothing: it could say so for ever)
    let walks = l.seats > 0 && fingers(l.view)
    if walks != walked.contains(id) { if walks { walked.insert(id) } else { walked.remove(id) } }
    guard let u = Self.usage(l.pid) else { return }
    if u.memory > pace.memory { return stop(id, .large(u.memory >> 20)) }
    if walks || now.timeIntervalSince(l.touched) < pace.look * 1.5 { lives[id]!.took = []; return }
    var took = l.took + [(now, u.cpu)]
    // (as many as reach back so far, and the one before them)
    while took.count > 2, now.timeIntervalSince(took[1].at) >= pace.long { took.removeFirst() }
    lives[id]!.took = took
    let span = now.timeIntervalSince(took[0].at)
    if span >= pace.long { let share = (u.cpu - took[0].cpu) / span; if share > pace.share { stop(id, .greedy(Int((share * 100).rounded()))) } }
  }
  /// seconds of a processor so far, and bytes
  public static func usage(_ pid: pid_t) -> (cpu: Double, memory: Int)? {
    var r = rusage_info_v4(), t = mach_timebase_info()
    guard withUnsafeMutablePointer(to: &r, { $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) } }) == 0 else { return nil }
    mach_timebase_info(&t)
    return (Double(r.ri_user_time + r.ri_system_time) * Double(t.numer) / Double(t.denom) / 1e9, Int(r.ri_phys_footprint))
  }
  private static func path(_ pid: pid_t) -> String { var b = [CChar](repeating: 0, count: 4096); return proc_pidpath(pid, &b, 4096) > 0 ? String(cString: b) : "" }

  // ── windows and hands ──
  /// A window that a guest opened stands among ours, and looks like one of ours. Its class tells them apart
  private static func isForeign(_ w: NSWindow) -> Bool { w.isVisible && String(describing: type(of: w)).contains("ViewBridge") }
  private func shut(_ w: NSWindow) {
    w.parent?.removeChildWindow(w)
    w.orderOut(nil)
    // (which of them it was nobody can tell from the window. Nearly always there is one)
    for (id, l) in lives where l.pid > 1 && l.seats > 0 {
      lives[id]!.windows += 1
      if l.windows >= 4 { stop(id, .windows); continue }
      all[id]?.hint = "window"
      Task { try? await Task.sleep(for: .seconds(pace.hint)); if lives[id]?.windows == l.windows + 1, all[id]?.hint != nil { all[id]!.hint = nil } }
    }
  }
  /// The person's mouse went down or up a moment ago with the pointer on this place. A guest cannot press by itself
  public static func touches(_ v: NSView?) -> Bool {
    isOn(v) && (ago(.leftMouseDown) < 1.5 || ago(.leftMouseUp) < 1.5)
  }
  /// Two fingers or a wheel turned a moment ago, or something is drawn along, with the pointer on this place
  public static func walks(_ v: NSView?) -> Bool { (ago(.scrollWheel) < 3 || ago(.leftMouseDragged) < 3) && isOn(v) }
  /// did a hand move the pointer just now. (A program can set it somewhere without one)
  static var isMoved: Bool { ago(.mouseMoved) < 2 || ago(.leftMouseDragged) < 2 }
  private static func ago(_ t: CGEventType) -> Double { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: t) }
  /// the pointer is on it, and no window of another app lies over it there
  private static func isOn(_ v: NSView?) -> Bool {
    guard let v, let w = v.window, w.isVisible else { return false }
    let p = NSEvent.mouseLocation
    guard w.convertToScreen(v.convert(v.visibleRect, to: nil)).contains(p) else { return false }
    let n = NSWindow.windowNumber(at: p, belowWindowWithWindowNumber: 0)
    if n <= 0 || n == w.windowNumber { return true }
    // (the guest's own picture is a window of its process)
    let owner = (CGWindowListCopyWindowInfo(.optionIncludingWindow, CGWindowID(n)) as? [[CFString: Any]])?.first?[kCGWindowOwnerPID] as? pid_t
    return owner == nil || owner == getpid() || shared.lives.values.contains { $0.pid == owner }
  }
}
