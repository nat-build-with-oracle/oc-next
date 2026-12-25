import AppKit
import OracleCore
import QuickLook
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

/// draws its content anew when the pointer comes or goes. With an id, a stage can point at it too (`hover=ID`).
public struct Hover<Content: View>: View {
  let id: String, content: (Bool) -> Content
  @State private var over = false
  public init(_ id: String = "", @ViewBuilder content: @escaping (Bool) -> Content) { self.id = id; self.content = content }
  public var body: some View { content(over || (!id.isEmpty && Boot.shared.nav.hovered == id)).onHover { over = $0 } }
}

extension View {
  /// files dropped anywhere on this view
  public func takesFiles(over: Binding<Bool>, _ then: @escaping ([URL]) -> Void) -> some View {
    dropDestination(for: URL.self) { urls, _ in let f = urls.filter(\.isFileURL); if !f.isEmpty { then(f) }; return !f.isEmpty } isTargeted: { over.wrappedValue = $0 }
  }
  /// on a window's root: the chat of the window in front is the one that counts as open (and gets read)
  public func followsWindow(_ nav: Nav) -> some View { background(KeyWatcher { FrontWindow.shared.nav = nav; if nav.chat != nil { nav.store.open = nav.chat } }.frame(width: 0, height: 0)) }
}

/// a picture in a chat, cut to fill its box or fitted into it; a click shows it large
public struct Picture: View {
  let file: Attachment, width: CGFloat, height: CGFloat, radius: CGFloat, crop: Bool
  @State private var shown: URL?
  public init(_ file: Attachment, width: CGFloat, height: CGFloat, radius: CGFloat = 12, crop: Bool = true) { self.file = file; self.width = width; self.height = height; self.radius = radius; self.crop = crop }
  public var body: some View {
    if let url = file.local, let img = Pictures.image(url, max: max(width, height)) {
      let s = img.size, k = min(1, min(width / max(1, s.width), height / max(1, s.height)))
      Button { shown = url } label: {
        Image(nsImage: img).resizable().interpolation(.high).aspectRatio(contentMode: crop ? .fill : .fit)
          .frame(width: crop ? width : s.width * k, height: crop ? height : s.height * k).clipShape(.rect(cornerRadius: radius, style: .continuous))
      }.buttonStyle(.plain).hand().help(file.name).accessibilityLabel(L("ดูรูป \(file.name)", "Look at \(file.name)")).quickLookPreview($shown)
    }
  }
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
