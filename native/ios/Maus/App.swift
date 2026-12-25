import OracleCore
import OracleKit
import SwiftUI

@main struct OracleMausApp: App {
  @UIApplicationDelegateAdaptor(KitDelegate.self) private var delegate
  init() { Boot.begin("maus") }
  var body: some Scene {
    WindowGroup {
      Doorway(.maus) { Root(nav: $0) }
    }
    .commands { KitCommands(nav: Boot.shared.nav) { Boot.shared.store.recent.map(\.id) } }
    // a chat in a window of its own (iPad)
    WindowGroup(id: "chat", for: ChatID.self) { $id in OwnWindow(id) { nav in NavigationStack { if let id = nav.chat { ChatView(nav: nav, id: id) } } } }
  }
}

extension ConnectStyle {
  @MainActor static var maus: ConnectStyle { ConnectStyle(name: "Oracle Maus", about: L("คุยกับ oracle ของคุณ จากมือถือ", "Your oracles, on your phone"), tint: T.accent, ground: T.side, card: T.sheet, text: T.text, second: T.text2) {
    Image(systemName: "bubble.left.fill").font(.system(size: 56)).foregroundStyle(T.accent)
  } }
}
