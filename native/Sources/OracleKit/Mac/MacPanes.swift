#if os(macOS)
import AppKit
import OracleCore
import SwiftUI

/// the line between two panes: drag it to resize, double-click it to go back
public struct PaneDivider: View {
  @Binding var width: Double
  let range: ClosedRange<Double>, normal: Double, fromRight: Bool, line: Color, thickness: CGFloat
  @State private var start: Double?
  /// fromRight: the pane on the right side of the line gets the width
  public init(width: Binding<Double>, range: ClosedRange<Double>, normal: Double, fromRight: Bool = false, line: Color, thickness: CGFloat = 1) {
    _width = width; self.range = range; self.normal = normal; self.fromRight = fromRight; self.line = line; self.thickness = thickness
  }
  public var body: some View {
    Rectangle().fill(line).frame(width: thickness).overlay {
      Color.clear.frame(width: 9).contentShape(Rectangle()).pointerStyle(.columnResize)
        .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
          .onChanged { g in
            let from = start ?? width
            if start == nil { start = from }
            width = min(range.upperBound, max(range.lowerBound, (from + g.translation.width * (fromRight ? -1 : 1)).rounded()))
          }
          .onEnded { _ in start = nil })
        .simultaneousGesture(TapGesture(count: 2).onEnded { width = normal })
        .accessibilityElement().accessibilityLabel(L("ปรับความกว้าง", "Resize")).accessibilityValue("\(Int(width))")
        .accessibilityAdjustableAction { d in width = min(range.upperBound, max(range.lowerBound, width + (d == .increment ? 20 : -20))) }
    }.zIndex(1)
  }
}

extension View {
  /// on a window's root: the chat of the window in front is the one that counts as open (and gets read)
  public func followsWindow(_ nav: Nav) -> some View { background(KeyWatcher { FrontWindow.shared.nav = nav; if let c = nav.inView { nav.shows(c); nav.store.front(c) } }.frame(width: 0, height: 0)).background(Follower(nav: nav)) }
}

/// a chat in a window of its own, with its own state
public struct OwnWindow<Content: View>: View {
  let id: ChatID?, content: (Nav) -> Content
  @State private var nav = Nav(store: Boot.shared.store)
  public init(_ id: ChatID?, @ViewBuilder content: @escaping (Nav) -> Content) { self.id = id; self.content = content }
  public var body: some View {
    content(nav).followsWindow(nav).onAppear { if let id { nav.go(id) } }
      .navigationTitle(nav.current.map(Say.name) ?? "")
  }
}

private struct KeyWatcher: NSViewRepresentable {
  let then: () -> Void
  final class Watcher: NSView {
    var then: () -> Void = {}
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      NotificationCenter.default.removeObserver(self)
      if let w = window { NotificationCenter.default.addObserver(self, selector: #selector(front), name: NSWindow.didBecomeKeyNotification, object: w); if w.isKeyWindow { then() } }
    }
    @objc func front() { then() }
  }
  func makeNSView(context: Context) -> Watcher { let v = Watcher(); v.then = then; return v }
  func updateNSView(_ v: Watcher, context: Context) { v.then = then }
}
#endif
