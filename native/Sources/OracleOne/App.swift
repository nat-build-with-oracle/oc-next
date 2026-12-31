import OracleCore
import OracleKit
import OracleRun
import SwiftUI

/// (with `plugin-runner` it is the process in which a plugin calculates, before anything else of it begins; with `plugin-home` it only says where its plugins would live)
@main enum Start { @MainActor static func main() { PluginRunner.takeOver(); PluginHome.takeOver(); Keeper.takeOver(); OracleOneApp.main() } }

struct OracleOneApp: App {
  @NSApplicationDelegateAdaptor(KitDelegate.self) private var delegate
  init() {
    thinScrollers()
    Boot.begin("one", places: true)
    Notifier.shared.place = { Here.spot($0) }
    Plugins.begin()
    Shares.begin()
    if !Boot.shared.isStage { Keeper.watchesOver() }
    // https before it may be gone since the last time (another account in Tailscale)
    if !Boot.shared.isStage, let d = Boot.shared.door, d.isOn { Task { try? await Tailnet.serve(d.outside, to: d.port) } }
    // up to 26.12.27-alpha.2030 it lay in the app's settings
    if !Boot.shared.isStage, let old = UserDefaults.standard.dictionary(forKey: "talked") as? [String: Double] { Boot.shared.store.files.talk(old); UserDefaults.standard.removeObject(forKey: "talked") }
  }
  /// Scrollers that lie over the content, also with a mouse: grey bars in every list, code box and table take 17 points and
  /// look foreign here. Said once for this run of the app, before the first window asks; nothing is saved.
  private func thinScrollers() {
    var d = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
    d["AppleShowScrollBars"] = "WhenScrolling"
    UserDefaults.standard.setVolatileDomain(d, forName: UserDefaults.argumentDomain)
  }
  var body: some Scene {
    let nav = Boot.shared.nav
    Window("Oracle One", id: "main") {
      Root(nav: nav).frame(minWidth: 690, minHeight: 480).followsWindow(nav).trafficLights(x: 16, y: 26)
    }
    .windowStyle(.hiddenTitleBar).defaultSize(width: 1220, height: 800)
    .commands { KitCommands(nav: nav, makes: false) { ListOrder($0).ids($0) } }
    // a chat in a window of its own
    WindowGroup(id: "chat", for: ChatID.self) { $id in OwnWindow(id) { ChatWindow(nav: $0) } }
      .windowStyle(.hiddenTitleBar).defaultSize(width: 640, height: 720)
    MenuBarExtra(isInserted: .constant(!Boot.shared.isStage)) { MenuBarPanel(nav: nav) } label: { MenuBarMark(nav.store, symbol: "circle.hexagongrid.fill") }
      .menuBarExtraStyle(.window)
    Settings { SettingsView() }
  }
}
