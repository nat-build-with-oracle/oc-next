import OracleCore
import OracleKit
import SwiftUI

// The canvas of a card has two fingers of its own, so a card can hardly be torn open there. A press where nothing lies on it brings up what one wants then, round the finger, as the satellites of a face:
// the whole screen, or back; out of the way; a new picture. A press beside them, and they are gone.

struct GroundMoons: View {
  let desk: Desk, w: Watch, s: Session, name: String, at: CGPoint, asks: () -> Void, close: () -> Void
  @State private var out = false
  private struct Moon: Identifiable { let id: Int, symbol: String, short: String, full: String, isDim: Bool, does: () -> Void }
  private var moons: [Moon] {
    let isFull = desk.filled === w
    return [
      Moon(id: 0, symbol: "minus", short: L("ย่อ", "Small"), full: L("ย่อ \(name) ไว้ที่ขอบ", "Make \(name) small"), isDim: false) { desk.fold(w) },
      Moon(id: 1, symbol: isFull ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right", short: isFull ? L("ย่อกลับ", "Shrink") : L("เต็มจอ", "Full screen"), full: isFull ? L("ย่อกระดานกลับ", "Leave full screen from here") : L("กางกระดานเต็มจอ", "Canvas in full screen"), isDim: false) { desk.opens(w) },
      Moon(id: 2, symbol: "wand.and.stars", short: L("ขอภาพใหม่", "New picture"), full: L("ขออัปเดตภาพบนกระดาน", "Ask for a new picture on its canvas"), isDim: s.isAsleep, does: asks),
    // (the card of an app for one oracle is the window: it gets neither smaller nor larger)
    ].filter { !Solo.isOn || $0.id == 2 }
  }
  var body: some View {
    GeometryReader { g in
      let f = g.frame(in: .global), r: CGFloat = 92
      // (all of them stay inside, and a hand does not cover them: they stand over the finger, or under it near the top)
      let c = CGPoint(x: min(max(at.x - f.minX, 134), max(134, g.size.width - 134)), y: min(max(at.y - f.minY, 40), max(40, g.size.height - 40))), up: CGFloat = c.y < r + 70 ? 1 : -1
      ZStack {
        Color.black.opacity(out ? 0.35 : 0).contentShape(Rectangle()).onTapGesture(perform: close).accessibilityAddTraits(.isButton).accessibilityLabel(L("ปิดเมนูของกระดาน", "Close the menu of the canvas"))
        Circle().fill(T.text.opacity(0.9)).frame(width: 12, height: 12).position(c).allowsHitTesting(false)
        ForEach(moons) { m in
          let a = CGFloat(m.id - 1) * 58 * .pi / 180
          moon(m).scaleEffect(out ? 1 : 0.25).opacity(out ? 1 : 0).position(out ? CGPoint(x: c.x + r * sin(a), y: c.y + up * r * cos(a) * (m.id == 1 ? 1.12 : 1)) : c)
            .animation(Motion.isLess ? .easeOut(duration: 0.12) : .spring(duration: 0.3, bounce: 0.3).delay(Double(m.id) * 0.012), value: out)
        }
      }.animation(.easeOut(duration: 0.14), value: out)
    }.onAppear { out = true }.sensoryFeedback(.impact(weight: .light), trigger: out)
  }
  private func moon(_ m: Moon) -> some View {
    let isMain = m.id == 1, z: CGFloat = isMain ? 66 : 54
    return Button { close(); m.does() } label: {
      VStack(spacing: 6) {
        Circle().fill(isMain ? T.text : T.float).overlay { Image(systemName: m.symbol).font(.system(size: z * 0.34, weight: .semibold)).foregroundStyle(isMain ? T.onText : T.text) }
          .overlay { Circle().strokeBorder(T.ink(isMain ? 0 : 0.2), lineWidth: 1) }.frame(width: z, height: z).shadow(color: .black.opacity(0.4), radius: 14, y: 6)
        Text(m.short).font(.system(size: 13, weight: .semibold)).foregroundStyle(T.text).lineLimit(1).fixedSize().padding(.horizontal, 9).frame(height: 24).background(T.float.opacity(0.95), in: .capsule)
      }.contentShape(Rectangle())
    }.buttonStyle(.plain).hand().disabled(m.isDim).opacity(m.isDim ? 0.4 : 1).accessibilityLabel(m.full)
  }
}
