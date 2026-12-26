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
    .commands { KitCommands(nav: Boot.shared.nav) { ListModel.ids($0) } }
    // a chat in a window of its own (iPad)
    WindowGroup(id: "chat", for: ChatID.self) { $id in OwnWindow($id) { Root(nav: $0) } }
  }
}

extension ConnectStyle {
  @MainActor static var maus: ConnectStyle { ConnectStyle(name: "Oracle Maus", about: L("คุยกับ oracle ของคุณ ได้ทุกที่", "Chat with your oracles, wherever you are"), tint: T.accent, ground: T.side, card: T.sheet, text: T.text, second: T.text2) {
    AppMark().fill(T.accent).frame(width: 88, height: 84)
  } }
}
