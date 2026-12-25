import AppKit
import SwiftUI

/// keeps a ScrollView's bar over its content for good. The kit sets it once, but SwiftUI puts the wide bar back when a
/// mouse is attached, and then the messages stand 6 pt left of the text field. The boxes with wide code and tables inside
/// it get the thin bar too. Put it inside the scrolling content.
struct KeepsThin: NSViewRepresentable {
  /// a new number scrolls to the end. Straight through AppKit: a ScrollPosition set while the layout changes can make
  /// SwiftUI chase itself until the app hangs
  var toEnd = 0
  final class Keeper: NSView {
    private var watch: NSKeyValueObservation?
    private var waiting = false
    var toEnd = 0
    func end() {
      Task { @MainActor [weak self] in
        try? await Task.sleep(for: .milliseconds(120))
        guard let s = self?.enclosingScrollView, let d = s.documentView else { return }
        // a chat shorter than its room already stands at the bottom: SwiftUI holds it there with a negative offset
        let y = d.frame.height - s.contentView.bounds.height
        guard y > 0, abs(s.contentView.bounds.origin.y - y) > 1 else { return }
        s.contentView.scroll(to: NSPoint(x: 0, y: y))
        s.reflectScrolledClipView(s.contentView)
      }
    }
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      watch = nil
      NotificationCenter.default.removeObserver(self)
      guard window != nil, let s = enclosingScrollView else { return }
      s.scrollerStyle = .overlay
      watch = s.observe(\.scrollerStyle) { s, _ in MainActor.assumeIsolated { if s.scrollerStyle != .overlay { s.scrollerStyle = .overlay } } }
      guard let d = s.documentView else { return }
      d.postsFrameChangedNotifications = true
      NotificationCenter.default.addObserver(self, selector: #selector(grew), name: NSView.frameDidChangeNotification, object: d)
      grew()
    }
    /// something came into the chat: at most five looks a second
    @objc func grew() {
      guard !waiting else { return }
      waiting = true
      Task { @MainActor [weak self] in
        try? await Task.sleep(for: .milliseconds(200))
        guard let self else { return }
        waiting = false
        if let d = enclosingScrollView?.documentView { inner(d) }
      }
    }
    private func inner(_ v: NSView) {
      for x in v.subviews {
        if let s = x as? NSScrollView { if s.scrollerStyle != .overlay { s.scrollerStyle = .overlay } } else { inner(x) }
      }
    }
  }
  func makeNSView(context: Context) -> Keeper { Keeper() }
  func updateNSView(_ v: Keeper, context: Context) {
    if v.enclosingScrollView?.scrollerStyle == .legacy { v.enclosingScrollView?.scrollerStyle = .overlay }
    if v.toEnd != toEnd { v.toEnd = toEnd; v.end() }
  }
}
