import OracleCore
import OracleKit
import SwiftUI

@main struct OracleOpenApp: App {
  @UIApplicationDelegateAdaptor(KitDelegate.self) private var delegate
  init() { Boot.begin("open") }
  var body: some Scene {
    WindowGroup { Doorway(.open) { Root(nav: $0) } }
      .commands { KitCommands(nav: Boot.shared.nav) { ListOrder.ids($0) } }
    // a chat in a window of its own (iPad)
    WindowGroup(id: "chat", for: ChatID.self) { $id in OwnWindow($id) { Root(nav: $0) } }
  }
}

extension ConnectStyle {
  @MainActor static var open: ConnectStyle {
    ConnectStyle(name: "Oracle Open", about: L("ทีม oracle ของคุณ ในมือคุณ", "Your team of oracles, in your hand"), tint: T.accent, ground: T.page, card: T.raised, text: T.text, second: T.text3) { AppMark(side: 92) }
  }
}

/// the app's own picture: a bubble with a spark in it
struct AppMark: View {
  let side: CGFloat
  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: side * 0.26, style: .continuous).fill(LinearGradient(colors: [Color(light: "#5C95FF", dark: "#5C95FF"), Color(light: "#1D4FC4", dark: "#1D4FC4")], startPoint: .top, endPoint: .bottom))
      Image(systemName: "bubble.fill").font(.system(size: side * 0.56)).foregroundStyle(.white)
      Image(systemName: "sparkle").font(.system(size: side * 0.27, weight: .semibold)).foregroundStyle(T.accent).offset(y: -side * 0.035)
    }.frame(width: side, height: side)
  }
}
