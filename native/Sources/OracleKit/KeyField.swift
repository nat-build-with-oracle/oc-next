import AppKit
import SwiftUI

/// a one-line search field without a look: ↑ ↓ Return and Esc go to the list under it. Takes the cursor when it appears.
public struct KeyField: NSViewRepresentable {
  public enum Key: Equatable { case up, down, take, escape, backspaceOnEmpty }
  let placeholder: String
  @Binding var text: String
  let size: CGFloat, color: Color, hint: Color, takesFocus: Bool, keys: (Key) -> Bool
  public init(_ placeholder: String, text: Binding<String>, size: CGFloat = 14, color: Color = .primary, hint: Color = .secondary, takesFocus: Bool = true, keys: @escaping (Key) -> Bool = { _ in false }) {
    self.placeholder = placeholder; _text = text; self.size = size; self.color = color; self.hint = hint; self.takesFocus = takesFocus; self.keys = keys
  }
  final class Input: NSTextField {
    var takesFocus = true
    override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); if takesFocus, window != nil { Task { @MainActor [weak self] in if let self { self.window?.makeFirstResponder(self) } } } }
  }
  @MainActor public final class Coordinator: NSObject, NSTextFieldDelegate {
    var parent: KeyField
    init(_ p: KeyField) { parent = p }
    public func controlTextDidChange(_ n: Notification) { if let f = n.object as? NSTextField { parent.text = f.stringValue } }
    public func control(_ c: NSControl, textView v: NSTextView, doCommandBy s: Selector) -> Bool {
      if v.hasMarkedText() { return false }
      switch s {
      case #selector(NSResponder.moveUp(_:)): return parent.keys(.up)
      case #selector(NSResponder.moveDown(_:)), #selector(NSResponder.insertTab(_:)): return parent.keys(.down)
      case #selector(NSResponder.insertBacktab(_:)): return parent.keys(.up)
      case #selector(NSResponder.insertNewline(_:)): return parent.keys(.take)
      case #selector(NSResponder.cancelOperation(_:)): return parent.keys(.escape)
      case #selector(NSResponder.deleteBackward(_:)) where v.string.isEmpty: return parent.keys(.backspaceOnEmpty)
      default: return false
      }
    }
  }
  public func makeCoordinator() -> Coordinator { Coordinator(self) }
  public func makeNSView(context: Context) -> NSTextField {
    let f = Input()
    f.isBordered = false
    f.drawsBackground = false
    f.focusRingType = .none
    f.usesSingleLineMode = true
    f.lineBreakMode = .byTruncatingTail
    f.cell?.isScrollable = true
    f.delegate = context.coordinator
    f.takesFocus = takesFocus
    f.setContentHuggingPriority(.defaultLow, for: .horizontal)
    f.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    return f
  }
  public func updateNSView(_ f: NSTextField, context: Context) {
    context.coordinator.parent = self
    if f.stringValue != text, (f.currentEditor() as? NSTextView)?.hasMarkedText() != true { f.stringValue = text }
    f.font = .systemFont(ofSize: size)
    f.textColor = NSColor(color)
    f.placeholderAttributedString = NSAttributedString(string: placeholder, attributes: [.font: NSFont.systemFont(ofSize: size), .foregroundColor: NSColor(hint)])
    f.setAccessibilityLabel(placeholder)
  }
}

/// the ⌘K list (or any other list under a KeyField): words, the chosen line, and what the keys do. The look only draws it.
@MainActor @Observable public final class PaletteModel {
  public var words = "" { didSet { if words != oldValue { index = 0 } } }
  public private(set) var index = 0
  @ObservationIgnored private let make: (String) -> [PaletteSection]
  @ObservationIgnored private let close: () -> Void
  /// ⌘K itself
  public convenience init(_ nav: Nav) { self.init(close: { nav.palette = false; nav.focus.take() }) { nav.paletteSections($0) } }
  /// another list, for example whom to write to
  public init(close: @escaping () -> Void, _ make: @escaping (String) -> [PaletteSection]) { self.close = close; self.make = make }
  public var sections: [PaletteSection] { make(words) }
  private var items: [PaletteItem] { sections.flatMap(\.items) }
  /// the line that Return takes
  public var chosen: String? { let i = items; return i.isEmpty ? nil : i[min(index, i.count - 1)].id }
  /// the pointer moved onto a line
  public func point(at id: String) { if let i = items.firstIndex(where: { $0.id == id }), i != index { index = i } }
  /// give this to the KeyField
  public func key(_ k: KeyField.Key) -> Bool {
    let n = items.count
    switch k {
    case .up: if n > 0 { index = (min(index, n - 1) + n - 1) % n }; return true
    case .down: if n > 0 { index = (min(index, n - 1) + 1) % n }; return true
    case .take: if n > 0 { items[min(index, n - 1)].run() }; return true
    case .escape: if words.isEmpty { close() } else { words = "" }; return true
    case .backspaceOnEmpty: return false
    }
  }
}
