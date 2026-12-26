import OracleCore
import OracleKit
import SwiftUI

@main struct OracleGrokApp: App {
  @NSApplicationDelegateAdaptor(KitDelegate.self) private var delegate
  init() { Boot.begin("grok") }
  var body: some Scene {
    let nav = Boot.shared.nav
    Window("Oracle Grok", id: "main") {
      Root(nav: nav).frame(minWidth: 760, minHeight: 600).followsWindow(nav).trafficLights(x: 18, y: 26)
    }
    .windowStyle(.hiddenTitleBar).defaultSize(width: 1280, height: 840)
    .commands { KitCommands(nav: nav) { _ in ListOrder.ids(nav) } }
    // a chat in a window of its own
    WindowGroup(id: "chat", for: ChatID.self) { $id in OwnWindow(id) { ChatWindow(nav: $0) } }
      .windowStyle(.hiddenTitleBar).defaultSize(width: 640, height: 720)
    MenuBarExtra(isInserted: .constant(!Boot.shared.isStage)) { MenuBarPanel(nav: nav) } label: { MenuBarMark(nav.store, symbol: "bubble.left.and.bubble.right") }
      .menuBarExtraStyle(.window)
    Settings { SettingsView() }
  }
}
