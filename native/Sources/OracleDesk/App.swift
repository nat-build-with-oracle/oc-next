import OracleCore
import OracleKit
import SwiftUI

/// How many computers, how many sessions on each, what they do, and a new one on whichever computer. Nothing is said to an oracle here: that is
/// what the other apps are for
@main struct OracleDeskApp: App {
  @NSApplicationDelegateAdaptor(KitDelegate.self) private var delegate
  private let desk: Desk, reach: Reach
  init() {
    Self.thinScrollers()
    let boot = Boot.begin("desk", places: true, chats: false)
    let reach = boot.reach!, desk = Desk(reach, remembers: !boot.isStage)
    (self.reach, self.desk) = (reach, desk)
    boot.ownStep = { await desk.step($0, $1) }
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
        Button(L("กางทุกเครื่อง", "Unfold every computer")) { desk.unfold(true) }.keyboardShortcut(.downArrow, modifiers: [.command, .option])
        Button(L("พับทั้งหมด", "Fold everything")) { desk.unfold(false) }.keyboardShortcut(.upArrow, modifiers: [.command, .option])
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
      Overview(desk: desk) { Color.clear.frame(height: 52).dragsWindow() }.opacity(desk.opener == nil ? 1 : 0).allowsHitTesting(desk.opener == nil).accessibilityHidden(desk.opener != nil)
      if let o = desk.opener { NewSession(desk: desk, o: o).transition(.opacity) }
    }
    .moves(.easeOut(duration: 0.16), desk.opener == nil)
    .background(T.page).background { Seen { reach.every = $0 ? 4 : 60 } }
    .ignoresSafeArea()
    .task { await desk.watch() }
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
