import OracleCore
import OracleKit
import SwiftUI

// A row of the list, a computer, a team or a project, is drawn to the left, and what one does with all of them lies behind it: message everybody, let the free ones sleep, a new session. The row
// comes along with the finger and snaps. Nothing is done by the way alone: each of them is a press, and sleep asks first as ever. One row is open at a time.

struct RowDeed: Identifiable { let id: String, symbol: String, words: String, ink: Color, then: () -> Void }

extension View {
  @ViewBuilder func swiped(_ desk: Desk, _ id: String, _ deeds: [RowDeed]) -> some View {
    #if os(iOS)
    if deeds.isEmpty { self } else { modifier(RowSwipe(desk: desk, id: id, deeds: deeds)) }
    #else
    self
    #endif
  }
}

extension Desk {
  /// what lies behind a row. start: nil where it is not said on which computer
  func deeds(_ all: [Session], _ title: String, call: @escaping () -> Void, start: (() -> Void)?) -> [RowDeed] {
    guard !all.isEmpty else { return [] }
    var out = [RowDeed(id: "call", symbol: "megaphone.fill", words: L("บอกทุกตัว", "Tell all"), ink: RGB("#2F6FED").color, then: call)]
    if !free(all).isEmpty { out.append(RowDeed(id: "sleep", symbol: Resting.moon, words: L("ให้หลับ", "Sleep"), ink: RGB("#6B4FBB").color) { [weak self] in self?.ask(many: all, title) }) }
    if let start { out.append(RowDeed(id: "new", symbol: "plus", words: L("เปิดใหม่", "New"), ink: RGB("#2E7D5B").color, then: start)) }
    return out
  }
}

#if os(iOS)
private struct RowSwipe: ViewModifier {
  let desk: Desk, id: String, deeds: [RowDeed]
  @State private var x: CGFloat = 0
  private static let one: CGFloat = 86
  private var wide: CGFloat { CGFloat(deeds.count) * Self.one }
  private var isOpen: Bool { desk.swiped == id }
  func body(content: Content) -> some View {
    content.offset(x: x)
      .overlay { if isOpen { Color.clear.contentShape(Rectangle()).padding(.trailing, wide).onTapGesture { snaps(false) } } }
      .background(alignment: .trailing) {
        if x < 0 {
          HStack(spacing: 6) {
            ForEach(deeds) { d in
              Button { snaps(false); d.then() } label: {
                VStack(spacing: 5) { Image(systemName: d.symbol).font(.system(size: 18, weight: .semibold)); Text(d.words).font(.system(size: 12.5, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8) }
                  .foregroundStyle(.white).frame(width: Self.one - 6).frame(maxHeight: .infinity).background(d.ink, in: .rect(cornerRadius: 14, style: .continuous)).contentShape(Rectangle())
              }.buttonStyle(.plain)
            }
          }.padding(.vertical, 6).frame(width: wide, alignment: .trailing).opacity(min(1, Double(-x / 60)))
        }
      }.clipped()
      .gesture(Sideways(isOpen: isOpen) { state, far, push in
        switch state {
        case .began, .changed: let to = (isOpen ? -wide : 0) + far; x = to < -wide ? -wide + (to + wide) * 0.2 : min(0, to)
        case .ended: snaps(x + push * 0.15 < -wide * 0.45)
        default: snaps(isOpen)
        }
      })
      .onChange(of: desk.swiped) { if desk.swiped != id, x != 0 { withAnimation(Motion.isLess ? nil : .spring(duration: 0.28, bounce: 0.12)) { x = 0 } } }
      .sensoryFeedback(.impact(weight: .light), trigger: isOpen) { _, new in new }
      .accessibilityActions { ForEach(deeds) { d in Button(d.words) { d.then() } } }
  }
  private func snaps(_ open: Bool) {
    if open { desk.swiped = id } else if isOpen { desk.swiped = nil }
    withAnimation(Motion.isLess ? nil : .spring(duration: 0.28, bounce: 0.14)) { x = open ? -wide : 0 }
  }
}
/// to the left, or back again. Up and down the page moves as ever
private struct Sideways: UIGestureRecognizerRepresentable {
  let isOpen: Bool, then: (UIGestureRecognizer.State, _ far: CGFloat, _ push: CGFloat) -> Void
  final class Way: NSObject, UIGestureRecognizerDelegate {
    var isOpen = false
    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
      guard let p = g as? UIPanGestureRecognizer else { return true }
      let v = p.velocity(in: p.view)
      return abs(v.x) > abs(v.y) * 1.4 && (v.x < 0 || isOpen)
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool { other is UIPanGestureRecognizer && other.view is UIScrollView }
  }
  func makeCoordinator(converter: CoordinateSpaceConverter) -> Way { Way() }
  func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer { let r = UIPanGestureRecognizer(); r.maximumNumberOfTouches = 1; r.delegate = context.coordinator; context.coordinator.isOpen = isOpen; return r }
  func updateUIGestureRecognizer(_ r: UIPanGestureRecognizer, context: Context) { context.coordinator.isOpen = isOpen }
  func handleUIGestureRecognizerAction(_ r: UIPanGestureRecognizer, context: Context) { then(r.state, r.translation(in: r.view?.window).x, r.velocity(in: r.view?.window).x) }
}
#endif
