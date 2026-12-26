import OracleCore
import OracleKit
import SwiftUI

@main struct OracleGrokApp: App {
  @UIApplicationDelegateAdaptor(KitDelegate.self) private var delegate
  init() {
    Boot.begin("grok")
    // one mostly talks with one oracle at a time: a phone opens where one left off, not with the list
    Boot.shared.startsInChat = true
  }
  var body: some Scene {
    WindowGroup { Doorway(.grok) { Root(nav: $0) } }
      .commands { KitCommands(nav: Boot.shared.nav) { ListPlan.order($0) } }
    // a chat in a window of its own (iPad)
    WindowGroup(id: "chat", for: ChatID.self) { $id in OwnWindow($id) { Root(nav: $0) } }
  }
}

extension ConnectStyle {
  @MainActor static var grok: ConnectStyle {
    ConnectStyle(name: "Oracle Grok", about: L("คุยกับ oracle ของคุณ จากทุกที่", "Talk with your oracles, from anywhere"), tint: T.accent, onTint: T.onAccent, ground: T.page, card: T.field, text: T.text, second: T.text2) { AppMark(size: 88) }
  }
}

/// the app's sign as on its icon: a bubble that holds the oracle's star, here in ink on the page
struct AppMark: View {
  let size: CGFloat
  var body: some View {
    ZStack {
      Bubble().fill(T.text)
      Star().fill(T.page).frame(width: size * 0.55, height: size * 0.55).offset(y: size * -0.094)
    }.frame(width: size, height: size * 0.956)
  }
  /// drawn on the icon's grid: 500 wide, 384 of its 478 points are the body, the rest is the tail
  private struct Bubble: Shape {
    func path(in r: CGRect) -> Path {
      let k = r.width / 500
      func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * k, y: r.minY + y * k) }
      var p = Path(roundedRect: CGRect(x: r.minX, y: r.minY, width: 500 * k, height: 384 * k), cornerRadius: 132 * k, style: .continuous)
      p.move(to: at(68, 368))
      p.addQuadCurve(to: at(34, 478), control: at(74, 440))
      p.addQuadCurve(to: at(190, 378), control: at(120, 458))
      p.closeSubpath()
      return p
    }
  }
  private struct Star: Shape {
    func path(in r: CGRect) -> Path {
      var p = Path()
      for i in 0..<8 {
        let a = CGFloat(i) * .pi / 4, d = r.width / 2 * (i.isMultiple(of: 2) ? 1 : 0.217), at = CGPoint(x: r.midX + cos(a) * d, y: r.midY + sin(a) * d)
        if i == 0 { p.move(to: at) } else { p.addLine(to: at) }
      }
      p.closeSubpath()
      return p
    }
  }
}
