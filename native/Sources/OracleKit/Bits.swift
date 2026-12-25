import AppKit
import OracleCore
import SwiftUI

/// 0:42, counting
public struct RunningClock: View {
  let since: Date
  public init(since: Date) { self.since = since }
  public var body: some View { TimelineView(.periodic(from: since, by: 1)) { Text(Say.clock($0.date.timeIntervalSince(since))).monospacedDigit() } }
}

/// time left, counting down: "2 ชม. 14 นาที"
public struct Countdown: View {
  let to: Date
  public init(to: Date) { self.to = to }
  public var body: some View { TimelineView(.periodic(from: .now, by: 30)) { let s = to.timeIntervalSince($0.date); Text(s > 86400 ? L("อีก \(Int(s / 86400)) วัน", "in \(Int(s / 86400)) d") : L("อีก \(Say.took(max(60, s)))", "in \(Say.took(max(60, s)))")).monospacedDigit() } }
}

extension View {
  /// every line of this text is exactly `height` tall, with the letters in its middle (SwiftUI alone puts all the extra
  /// room under them, so Thai would sit too high)
  public func lineBox(_ height: CGFloat, size: CGFloat) -> some View { lineHeight(.exact(points: height)).offset(y: max(0, height - size * 1.21) / 2) }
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
  /// no reaction animation when the person asked for less motion
  @ViewBuilder public func moves<V: Equatable>(_ a: Animation, _ v: V) -> some View { if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { self } else { animation(a, value: v) } }
}

@MainActor public enum Mac {
  public static func copy(_ s: String) { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(s, forType: .string) }
  public static func pickFiles(pictures: Bool = false, _ then: @escaping ([URL]) -> Void) {
    let p = NSOpenPanel()
    p.allowsMultipleSelection = !pictures
    p.canChooseDirectories = false
    if pictures { p.allowedContentTypes = [.image] }
    p.begin { if $0 == .OK { then(p.urls) } }
  }
  public static func reveal(_ path: String) { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)]) }
  public static func open(_ url: URL) { NSWorkspace.shared.open(url) }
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
