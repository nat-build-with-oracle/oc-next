import OracleCore
import OracleKit
import OracleRun
import SwiftUI

/// with `tell` (the command `desk`) it is the other end of itself, and shows no window
/// (and with `plugin-runner` it is the process in which a plugin calculates, before anything else of it begins)
@main enum Start { @MainActor static func main() { PluginRunner.takeOver(); let a = CommandLine.arguments; if a.count > 1, ["tell", "mcp", "plugin"].contains(a[1]) { exit(Tell.run(Array(a.dropFirst(a[1] == "tell" ? 2 : 1)))) }; OracleDeskApp.main() } }

/// How many computers, how many sessions on each, what they do, and a new one on whichever computer. Nothing is said to an oracle here: that is
/// what the other apps are for
struct OracleDeskApp: App {
  @NSApplicationDelegateAdaptor(KitDelegate.self) private var delegate
  private let desk: Desk, reach: Reach, control: Control?
  init() {
    Self.thinScrollers()
    let boot = Boot.begin("desk", places: true, chats: false)
    let reach = boot.reach!, desk = Desk(boot.far ?? reach, remembers: !(boot.isStage || boot.store.isDemo) || CommandLine.arguments.contains("--remembers"))   // (a check wants to see what is remembered)
    // (whoever looks around among the made-up ones sees the Dock, as at a first start. Nothing of it is kept: these are the person's own settings)
    if boot.store.isDemo, !boot.isStage { desk.docks = true }
    (self.reach, self.desk) = (reach, desk)
    // (an app for one oracle: a computer where it does not live is asked once in a while only)
    if Solo.isOn { reach.only = { Solo.mayBeMine($0) } }
    // (a run for a picture or a check has one only when it is told where. And the command `desk` means Oracle Desk, never the app of one oracle)
    let asked = ProcessInfo.processInfo.environment["OC_NEXT_DESK_SOCK"] != nil
    control = Solo.isOn || !asked && (boot.isStage || boot.store.isDemo) ? nil : Control.desk(Control.path) { await desk.answer($0) }
    boot.ownStep = { n, v in if n == "thumb" { ThumbSpots.show(v); return true }; if n == "speed" { Self.time(desk, v); return true }; if await ShareSteps.step(n, v) { return true }; return await desk.step(n, v) }
    boot.ownChat = { desk.shows($0) }
    // Whoever closes the app ends its shares: the server and the friend hear of it before it is gone, and for that the words need a moment to leave
    NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: nil) { _ in
      MainActor.assumeIsolated { guard let k = Boot.shared.sharing, k.isOn else { return }; k.stopsAll(); RunLoop.current.run(until: .now + 0.3) }
    }
  }
  /// speed=apps: goes there, or speed=menu/Solis: brings out that menu, and prints how long it took until all of it was laid out and drawn: by the clock, and of this processor's time (a busy Mac changes only the first)
  private static func time(_ desk: Desk, _ v: String) {
    let who = v.hasPrefix("menu/") ? desk.machines.flatMap(\.sessions).first { desk.names[$0.id]?.lowercased() == v.dropFirst(5).lowercased() } : nil
    guard let p = Page(v), let w = NSApp.windows.filter({ $0.isVisible && $0.styleMask.contains(.titled) }).max(by: { $0.frame.width < $1.frame.width })?.contentView else { return }
    func used() -> Double { var t = timespec(); clock_gettime(CLOCK_THREAD_CPUTIME_ID, &t); return Double(t.tv_sec) * 1000 + Double(t.tv_nsec) / 1e6 }
    let from = ContinuousClock.now, was = used()
    if let who { desk.openMenu(who, from: .row, box: CGRect(x: 280, y: 370, width: 200, height: 52), at: CGPoint(x: 380, y: 396)) } else { desk.show(p) }
    w.layoutSubtreeIfNeeded(); w.displayIfNeeded()
    let d = (ContinuousClock.now - from).components
    print("SPEED \(v) \(d.attoseconds / 1_000_000_000_000_000 + d.seconds * 1000) ms, worked \(Int(used() - was)) ms")
  }
  /// scrollers that lie over the content, also with a mouse; said once for this run of the app, nothing is saved
  private static func thinScrollers() {
    var d = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
    d["AppleShowScrollBars"] = "WhenScrolling"
    UserDefaults.standard.setVolatileDomain(d, forName: UserDefaults.argumentDomain)
  }
  var body: some Scene {
    Window(Solo.name ?? (Lab.isOn ? "Oracle Desk Lab" : "Oracle Desk"), id: "main") {
      if Solo.isOn { SoloRoot(desk: desk, reach: reach).frame(minWidth: 420, minHeight: 480).trafficLights(x: 20, y: 26) } else {
      // (whoever has nobody of their own on the page has nothing to go to meanwhile)
      Root(desk: desk, reach: reach).takesPacks(desk).under(visit: desk.machines.contains { !$0.sessions.isEmpty || !$0.asleep.isEmpty }).frame(minWidth: 420, minHeight: 480).trafficLights(x: 20, y: 26)
      }
    }
    .windowStyle(.hiddenTitleBar).defaultSize(width: 760, height: 820)
    .commands {
      CommandGroup(replacing: .newItem) {
        if !Solo.isOn {
        Button(L("เปิด session…", "New session…")) { Visits.shared.stepsAside(); if desk.opener == nil { desk.start() } }.keyboardShortcut("n")
        Button(L("หา oracle…", "Find an Oracle…")) { Visits.shared.stepsAside(); if desk.seek == nil { desk.seeks() } else { desk.seek = nil } }.keyboardShortcut("k")
        Divider()
        Button(L("เข้าแชทจากลิงก์ที่คัดลอกไว้", "Join a Chat from the Copied Link")) { Visits.shared.opensCopied() }
        }
      }
      CommandGroup(replacing: .toolbar) {
        if !Solo.isOn { PageKeys(desk: desk) }
      }
    }
    Settings { SettingsView(desk: desk) }
  }
}

/// one window, one page at a time: everything there is, or a new session
struct Root: View {
  let desk: Desk, reach: Reach
  var body: some View {
    ZStack {
      Overview(desk: desk) { Color.clear.frame(height: 52).dragsWindow().overlay(alignment: .trailing) { if desk.pinsAside, !desk.pins.isEmpty { PinSwitch(desk: desk).padding(.trailing, 22) } } }.opacity(desk.opener == nil ? 1 : 0).allowsHitTesting(desk.opener == nil).accessibilityHidden(desk.opener != nil)
      if let o = desk.opener { NewSession(desk: desk, o: o).transition(.opacity) }
      Sides(desk: desk).opacity(desk.opener == nil ? 1 : 0).allowsHitTesting(desk.opener == nil)
      Corner(desk: desk).opacity(desk.opener == nil ? 1 : 0).allowsHitTesting(desk.opener == nil)
      Dock(desk: desk)
      Idea(desk: desk)
      Turner(desk: desk)
      SlateOver(desk: desk)
      if let t = desk.seats { RoomPage(desk: desk, t: t).id(t.key).transition(.opacity) }
      if let s = desk.seek { Finder(desk: desk, seek: s).transition(.opacity) }
      if let m = desk.many { if m.isFull { BucketPage(desk: desk, m: m).transition(.opacity) } else { ManySheet(desk: desk, m: m).transition(.opacity) } }
      if let p = desk.plan { RoomMaker(desk: desk, p: p).transition(.opacity) }
      MenuLayer(desk: desk)
      Zones(desk: desk)
      KittenWalk(desk: desk)
      SleepAlert(desk: desk)
      SproutCard(desk: desk)
      AgentCard(desk: desk)
      // (Oracle One shows its card over this window)
      if desk.shelf.card != nil { Veil() }
      ToldBar(desk: desk)
      #if os(iOS)
      SpeedLine().padding(.top, 26).padding(.horizontal, 12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
      #else
      SpeedLine().padding(.top, 8).padding(.horizontal, 90).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
      #endif
    }.onAppear { Speed.shared.wakes() }
    .coordinateSpace(.named(Desk.space)).moves(.easeOut(duration: 0.12), desk.seek == nil).moves(.easeOut(duration: 0.12), desk.many == nil).moves(.easeOut(duration: 0.18), desk.seats?.key).moves(.easeOut(duration: 0.24), desk.shelf.card == nil)
    .moves(.easeOut(duration: 0.16), desk.opener == nil)
    // (a chat that is open to a friend is looked at as if somebody saw this window: on the other side somebody reads it)
    .background(T.page).background { Seen { reach.every = $0 || desk.isShared ? 4 : 60; desk.isSeen = $0; if !Boot.shared.isStage { Visits.shared.isSeen = $0 } } }.onChange(of: desk.isShared) { reach.every = desk.isSeen || desk.isShared ? 4 : 60 }
    .ignoresSafeArea()
    .task { if !Boot.shared.isStage { Signs.shared.show() } }
    .task { await desk.watch() }
    .task { await desk.followShelf() }
    // (what Oracle One of this Mac noted meanwhile: when somebody said something last)
    .task { while !Task.isCancelled { if desk.isSeen { await Boot.shared.store.rereadLasts() }; try? await Task.sleep(for: .seconds(8)) } }
  }
}

/// is the window on the screen? One that nobody sees need not ask every computer every four seconds
struct Seen: NSViewRepresentable {
  let then: (Bool) -> Void
  final class Watcher: NSView {
    var then: (Bool) -> Void = { _ in }
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      NotificationCenter.default.removeObserver(self)
      if let w = window { NotificationCenter.default.addObserver(self, selector: #selector(changed), name: NSWindow.didChangeOcclusionStateNotification, object: w) }
    }
    @objc func changed() { if let w = window { then(w.occlusionState.contains(.visible)) } }
  }
  func makeNSView(context: Context) -> Watcher { let v = Watcher(); v.then = then; return v }
  func updateNSView(_ v: Watcher, context: Context) { v.then = then }
}
