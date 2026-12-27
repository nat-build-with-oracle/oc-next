import OracleCore
import OracleKit
import SwiftUI

/// Oracle One on an iPad and an iPhone: every oracle on every computer, through the Oracle One of a Mac. Whom one can talk to and to whom a
/// message goes are the same files as on the Mac (Sources/OracleOne); how a chat looks is Oracle Maus' (ios/Maus)
@main struct OracleOneApp: App {
  @UIApplicationDelegateAdaptor(KitDelegate.self) private var delegate
  init() { Boot.begin("one", places: true); Notifier.shared.place = { Here.spot($0) } }
  var body: some Scene {
    WindowGroup {
      Doorway(.one) { Root(nav: $0) }
    }
    .commands { KitCommands(nav: Boot.shared.nav, makes: false) { ListOrder($0).ids($0) } }
    // a chat in a window of its own (iPad)
    WindowGroup(id: "chat", for: ChatID.self) { $id in OwnWindow($id) { Root(nav: $0) } }
  }
}

extension ConnectStyle {
  @MainActor static var one: ConnectStyle {
    ConnectStyle(name: "Oracle One", about: L("oracle ทุกตัว ทุกเครื่อง ในที่เดียว", "Every oracle, on every computer, in one place"), tint: T.accent, ground: T.side, card: T.sheet, text: T.text, second: T.text2, steps: [
      L("เปิด Oracle One บน Mac ของคุณ", "Open Oracle One on your Mac"),
      L("เปิด Tailscale ทั้งสองเครื่อง บัญชีเดียวกัน", "Turn Tailscale on, here and there, with one account"),
      L("ใน Oracle One บน Mac เปิด ตั้งค่า > iPad แล้วสแกน QR", "In Oracle One on the Mac open Settings > iPad and scan the code"),
    ]) { OneMark().frame(width: 96, height: 92) }
  }
}

/// the app's sign as on its icon: a bubble with one star, and the same star again in every corner
struct OneMark: View {
  var body: some View {
    Canvas { c, z in
      let k = min(z.width / 500, z.height / 478)
      c.translateBy(x: (z.width - 500 * k) / 2, y: (z.height - 478 * k) / 2)
      c.scaleBy(x: k, y: k)
      var bubble = Path(roundedRect: CGRect(x: 0, y: 0, width: 500, height: 384), cornerRadius: 132)
      var tail = Path()
      tail.move(to: CGPoint(x: 68, y: 368))
      tail.addQuadCurve(to: CGPoint(x: 34, y: 478), control: CGPoint(x: 74, y: 440))
      tail.addQuadCurve(to: CGPoint(x: 190, y: 378), control: CGPoint(x: 120, y: 458))
      bubble = bubble.union(tail)
      func star(_ x: Double, _ y: Double, _ size: Double) -> Path {
        Path { p in p.addLines((0..<8).map { i in let turn = Double(i) * .pi / 4, reach = (i.isMultiple(of: 2) ? 138.0 : 30) * size; return CGPoint(x: x + cos(turn) * reach, y: y + sin(turn) * reach) }); p.closeSubpath() }
      }
      var shape = bubble.subtracting(star(250, 192, 1))
      for (x, y) in [(-1.0, -1.0), (-1, 1), (1, -1), (1, 1)] { shape = shape.subtracting(star(250 + x * 118, 192 + y * 104, 0.3)) }
      c.fill(shape, with: .color(Color(light: "#0B6B50", dark: "#4CC79E")))
    }.accessibilityHidden(true)
  }
}
