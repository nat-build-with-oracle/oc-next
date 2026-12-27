import AppKit
import SwiftUI

extension View {
  /// Behind a box with a one-line field in it: a click anywhere in the box puts the cursor into the field. The field itself
  /// is only as high as its letters, and people aim at the box.
  func fieldRim() -> some View { background(FieldRim()) }
}

private struct FieldRim: NSViewRepresentable {
  final class Rim: NSView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
      let box = convert(bounds, to: nil)
      func field(_ v: NSView) -> NSTextField? {
        if let f = v as? NSTextField, f.isEditable, box.intersects(f.convert(f.bounds, to: nil)) { return f }
        for s in v.subviews { if let f = field(s) { return f } }
        return nil
      }
      guard let root = window?.contentView, let f = field(root) else { return super.mouseDown(with: event) }
      window?.makeFirstResponder(f)
      // the cursor to the end, not everything marked: the next letter must not wipe the words
      f.currentEditor()?.selectedRange = NSRange(location: (f.stringValue as NSString).length, length: 0)
    }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .iBeam) }
  }
  func makeNSView(context: Context) -> Rim { Rim() }
  func updateNSView(_ v: Rim, context: Context) {}
}
