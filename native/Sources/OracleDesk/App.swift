import OracleCore
import OracleKit
import SwiftUI

/// with `tell` (the command `desk`) it is the other end of itself, and shows no window
@main enum Start { @MainActor static func main() { let a = CommandLine.arguments; if a.count > 1, ["tell", "mcp"].contains(a[1]) { exit(Tell.run(Array(a.dropFirst(a[1] == "tell" ? 2 : 1)))) }; OracleDeskApp.main() } }

/// How many computers, how many sessions on each, what they do, and a new one on whichever computer. Nothing is said to an oracle here: that is
/// what the other apps are for
struct OracleDeskApp: App {
  @NSApplicationDelegateAdaptor(KitDelegate.self) private var delegate
  private let desk: Desk, reach: Reach, control: Control?
  init() {
    Self.thinScrollers()
    let boot = Boot.begin("desk", places: true, chats: false)
    let reach = boot.reach!, desk = Desk(reach, remembers: !boot.isStage || CommandLine.arguments.contains("--remembers"))   // (a check wants to see what is remembered)
    (self.reach, self.desk) = (reach, desk)
    // (a run for a picture or a check has one only when it is told where)
    let asked = ProcessInfo.processInfo.environment["OC_NEXT_DESK_SOCK"] != nil
    control = !asked && (boot.isStage || boot.store.isDemo) ? nil : Control(Control.path) { await desk.answer($0) }
    boot.ownStep = { await desk.step($0, $1) }
    boot.ownChat = { desk.shows($0) }
  }
  /// scrollers that lie over the content, also with a mouse; said once for this run of the app, nothing is saved
  private static func thinScrollers() {
    var d = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
    d["AppleShowScrollBars"] = "WhenScrolling"
    UserDefaults.standard.setVolatileDomain(d, forName: UserDefaults.argumentDomain)
  }
  var body: some Scene {
    Window("Oracle Desk", id: "main") {
      Root(desk: desk, reach: reach).frame(minWidth: 420, minHeight: 480).trafficLights(x: 20, y: 26)
    }
    .windowStyle(.hiddenTitleBar).defaultSize(width: 760, height: 820)
    .commands {
      CommandGroup(replacing: .newItem) { Button(L("เปิด session…", "New session…")) { if desk.opener == nil { desk.start() } }.keyboardShortcut("n") }
      CommandGroup(replacing: .toolbar) {
        ForEach(Array(Level.allCases.enumerated()), id: \.element) { i, l in Button(l.words) { desk.show(l) }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)"))) }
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
      Turner(desk: desk)
      Idea(desk: desk)
      if let h = desk.held { Moons(desk: desk, held: h).transition(.opacity) }
      ToldBar(desk: desk)
    }
    .coordinateSpace(.named(Desk.space)).moves(.easeOut(duration: 0.14), desk.held == nil)
    .moves(.easeOut(duration: 0.16), desk.opener == nil)
    .background(T.page).background { Seen { reach.every = $0 ? 4 : 60; desk.isSeen = $0 } }
    .ignoresSafeArea()
    .task { await desk.watch() }
    // (what Oracle One of this Mac noted meanwhile: when somebody said something last)
    .task { while !Task.isCancelled { if desk.isSeen { await Boot.shared.store.rereadLasts() }; try? await Task.sleep(for: .seconds(8)) } }
  }
}

/// is the window on the screen? One that nobody sees need not ask every computer every four seconds
private struct Seen: NSViewRepresentable {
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
