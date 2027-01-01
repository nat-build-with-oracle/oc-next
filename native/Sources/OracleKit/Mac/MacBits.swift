#if os(macOS)
import AppKit
import OracleCore
import SwiftUI

extension View {
  /// put it inside a ScrollView's content: thin scrollers that show while scrolling, also with a mouse attached
  public func thinScrollers() -> some View { background(ThinScrollers().frame(width: 0, height: 0)) }
  /// put the window's three round buttons here: x of the first one's left edge, y of their middle (from the top)
  public func trafficLights(x: CGFloat, y: CGFloat) -> some View { background(Lights(x: x, y: y).frame(width: 0, height: 0)) }
  /// the hand over everything one can click
  public func hand() -> some View { pointerStyle(.link) }
  /// this area moves the window, like a title bar (double click: zoom)
  public func dragsWindow() -> some View {
    contentShape(Rectangle()).gesture(WindowDragGesture()).allowsWindowActivationEvents(true)
      .simultaneousGesture(TapGesture(count: 2).onEnded { NSApp.keyWindow?.performZoom(nil) })
  }
}

@MainActor public enum Mac {
  public static func copy(_ s: String) { Clip.copy(s) }
  public static func pickFiles(pictures: Bool = false, _ then: @escaping ([URL]) -> Void) {
    let p = NSOpenPanel()
    p.allowsMultipleSelection = !pictures
    p.canChooseDirectories = false
    if pictures { p.allowedContentTypes = [.image] }
    p.begin { if $0 == .OK { then(p.urls) } }
  }
  public static func reveal(_ path: String) { if !path.isEmpty { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)]) } }
  public static func open(_ url: URL) { NSWorkspace.shared.open(url) }
}

/// a picture of a view, without a window
@MainActor public enum Still {
  public static func png(_ v: some View, dark: Bool, scale: CGFloat = 2) -> Data? {
    let r = ImageRenderer(content: v.environment(\.colorScheme, dark ? .dark : .light))
    r.scale = scale
    var image: CGImage?
    NSAppearance(named: dark ? .darkAqua : .aqua)?.performAsCurrentDrawingAppearance { image = r.cgImage }
    // (a height of half a point leaves a line at the edge that is only half there)
    return image.flatMap { i in i.cropping(to: CGRect(x: 0, y: 0, width: i.width, height: i.height).insetBy(dx: 1, dy: 1)) }.flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
  }
}

private struct ThinScrollers: NSViewRepresentable {
  /// set before the first layout and kept: a mouse's wide scroller would take 15 points from the content and push it aside
  final class Keeper: NSView {
    private var watch: NSKeyValueObservation?
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      watch = window == nil ? nil : enclosingScrollView?.observe(\.scrollerStyle, options: [.initial, .new]) { v, _ in
        MainActor.assumeIsolated { if v.scrollerStyle != .overlay { v.scrollerStyle = .overlay } }
      }
    }
  }
  func makeNSView(context: Context) -> Keeper { Keeper() }
  func updateNSView(_ v: Keeper, context: Context) {}
}

private struct Lights: NSViewRepresentable {
  let x: CGFloat, y: CGFloat
  final class Placer: NSView {
    var x: CGFloat = 0, y: CGFloat = 0
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      NotificationCenter.default.removeObserver(self)
      guard let w = window else { return }
      for n in [NSWindow.didResizeNotification, NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification, NSWindow.didExitFullScreenNotification, NSWindow.didChangeScreenNotification, NSWindow.didUpdateNotification] { NotificationCenter.default.addObserver(self, selector: #selector(place), name: n, object: w) }
      place()
    }
    /// AppKit lays the title bar out anew when light becomes dark
    override func viewDidChangeEffectiveAppearance() {
      super.viewDidChangeEffectiveAppearance()
      DispatchQueue.main.async { [weak self] in self?.place() }
    }
    @objc func place() {
      // The made-up computers are the same app with the same settings: under the name that SwiftUI gives the window, AppKit would keep how large they were made, and the person's own window
      // would open so. (Here, not once: SwiftUI gives the name when it likes)
      if Boot.shared?.store.isDemo == true, let w = window, !w.frameAutosaveName.isEmpty { w.setFrameAutosaveName("") }
      guard let w = window, !w.styleMask.contains(.fullScreen), let close = w.standardWindowButton(.closeButton), let bar = close.superview?.superview else { return }
      let h = y * 2, frame = NSRect(x: 0, y: w.frame.height - h, width: w.frame.width, height: h)
      if bar.frame != frame { bar.frame = frame }
      for (i, b) in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton].compactMap({ w.standardWindowButton($0) }).enumerated() {
        let at = NSPoint(x: x + CGFloat(i) * 22, y: (h - b.frame.height) / 2)
        if b.frame.origin != at { b.setFrameOrigin(at) }
      }
    }
  }
  func makeNSView(context: Context) -> Placer { let v = Placer(); v.x = x; v.y = y; return v }
  func updateNSView(_ v: Placer, context: Context) { v.x = x; v.y = y; v.place() }
}
#endif
