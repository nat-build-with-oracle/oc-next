import OracleCore
import OracleKit
import SwiftUI

// The Dock can be pushed down, out of the way (Nat, 1 Jan 2027: it lay on the button of the page Voice). A finger draws it down, wherever on it, and it follows; a small arrow stays at the foot of the page, and brings it
// back. It stays down on every page and after a restart. That it makes way by itself while one reads is something else, and goes on as it was (Dock.swift)

extension Desk {
  /// it follows the finger, downwards alone
  func sinks(_ far: CGFloat) { let to = max(0, far); if dockPull != to { dockPull = to } }
  /// far enough or fast enough, and it goes; else it comes back up
  func letsSink(_ far: CGFloat, _ speed: CGFloat) {
    if far > 34 || far > 8 && speed > 500 { (dockLow, dockPull) = (true, 0) } else { withAnimation(Motion.isLess ? nil : .spring(duration: 0.3, bounce: 0.12)) { dockPull = 0 } }
  }
}

extension View {
  /// what is drawn down here takes the Dock along
  func sinks(_ desk: Desk, isOn: Bool = true) -> some View {
    gesture(Sink(isOn: isOn) { far, speed, isOver in if isOver { desk.letsSink(far, speed) } else { desk.sinks(far) } })
  }
}

/// what is left of it at the foot of the page
struct DockBack: View {
  let desk: Desk
  static let wide: CGFloat = 96
  var body: some View {
    Button { desk.dockLow = false } label: {
      Image(systemName: "chevron.up").font(.system(size: 13, weight: .bold)).foregroundStyle(T.text2).frame(width: 60, height: 26).background(T.bar, in: .capsule).overlay(PillRim(T.ink(0.16), lineWidth: 1)).frame(width: Self.wide, height: 46).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().help(L("เรียก Dock กลับมา", "Bring the Dock back")).accessibilityLabel(L("เรียก Dock กลับมา", "Bring the Dock back"))
  }
}

#if os(iOS)
/// A finger that goes down. To the side it scrolls the faces or draws one of them off, and resting it brings a menu, as ever: this one begins only when the way is down
private struct Sink: UIGestureRecognizerRepresentable {
  let isOn: Bool, then: (_ far: CGFloat, _ speed: CGFloat, _ isOver: Bool) -> Void
  final class Way: NSObject, UIGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { guard let p = g as? UIPanGestureRecognizer else { return true }; let v = p.velocity(in: nil); return v.y > abs(v.x) * 1.2 }
  }
  func makeCoordinator(converter: CoordinateSpaceConverter) -> Way { Way() }
  func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer { let r = UIPanGestureRecognizer(); r.maximumNumberOfTouches = 1; r.delegate = context.coordinator; r.isEnabled = isOn; return r }
  func updateUIGestureRecognizer(_ r: UIPanGestureRecognizer, context: Context) { if r.isEnabled != isOn { r.isEnabled = isOn } }
  // (measured in the window: what it stands on moves with the finger)
  func handleUIGestureRecognizerAction(_ r: UIPanGestureRecognizer, context: Context) {
    let far = r.translation(in: nil).y
    switch r.state { case .began, .changed: then(far, 0, false); case .ended: then(far, r.velocity(in: nil).y, true); default: then(0, 0, true) }
  }
}
#else
/// with a mouse: between the faces. One that is taken itself is carried to a side, as ever
private struct Sink: Gesture {
  let isOn: Bool, then: (_ far: CGFloat, _ speed: CGFloat, _ isOver: Bool) -> Void
  var body: some Gesture { DragGesture(minimumDistance: 8, coordinateSpace: .global).onChanged { if isOn { then($0.translation.height, 0, false) } }.onEnded { if isOn { then($0.translation.height, $0.velocity.height, true) } } }
}
#endif
