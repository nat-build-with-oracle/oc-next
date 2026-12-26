import OracleCore
import OracleKit
import SwiftUI

@main struct OracleOpenApp: App {
  @NSApplicationDelegateAdaptor(KitDelegate.self) private var delegate
  init() { Boot.begin("open") }
  var body: some Scene {
    let nav = Boot.shared.nav
    Window("Oracle Open", id: "main") {
      Root(nav: nav).frame(minWidth: 640, minHeight: 480).followsWindow(nav).trafficLights(x: 12, y: 19)
    }
    .windowStyle(.hiddenTitleBar).defaultSize(width: 1200, height: 820)
    .commands { KitCommands(nav: nav) { _ in ListOrder.ids(nav) } }
    // a chat in a window of its own
    WindowGroup(id: "chat", for: ChatID.self) { $id in OwnWindow(id) { ChatWindow(nav: $0) } }
      .windowStyle(.hiddenTitleBar).defaultSize(width: 640, height: 720)
    MenuBarExtra(isInserted: .constant(!Boot.shared.isStage)) { MenuBarPanel(nav: nav) } label: { MenuBarMark(nav.store, symbol: "circle.grid.2x1.fill") }
      .menuBarExtraStyle(.window)
    Settings { SettingsView() }
  }
}
