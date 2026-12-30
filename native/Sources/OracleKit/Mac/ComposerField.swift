#if os(macOS)
import AppKit
import OracleCore
import SwiftUI
import UniformTypeIdentifiers

/// put the cursor into a text field, or words into it, from anywhere (a shortcut, a menu, a picked name)
@MainActor @Observable public final class ComposerFocus {
  @ObservationIgnored weak var view: NSTextView?
  /// true while the cursor is in the field, from the first letter on
  public internal(set) var isOn = false
  /// the cursor is in the field, also before anything is typed
  public internal(set) var hasCursor = false
  /// "@pe" at the cursor: what comes after the @, else nil
  public internal(set) var mention: String?
  public init() {}
  /// put the cursor into the field: now, or as soon as the field is there (a chat that is only just opening)
  public func take() { wanted = .now; Task { @MainActor in self.settle() } }
  @ObservationIgnored private var wanted: Date?
  func settle() {
    guard let since = wanted, let v = view, let w = v.window else { return }
    wanted = nil
    // asked a while ago (a computer that was busy just then): not while the person is typing somewhere else by now
    guard since.timeIntervalSinceNow > -1 || (since.timeIntervalSinceNow > -10 && !(w.firstResponder is NSText)) else { return }
    // whoever writes in it already keeps the place where they write
    guard w.firstResponder !== v else { return }
    w.makeFirstResponder(v)
    v.setSelectedRange(NSRange(location: (v.string as NSString).length, length: 0))
  }
  public func insert(_ s: String) {
    take()
    Task { @MainActor in if let v = self.view { let at = v.selectedRange(); v.insertText(ComposerKeys.spaced(s, in: v.string, at: at.location), replacementRange: at) } }
  }
  /// put a picked name where "@pe" stands
  public func complete(_ name: String) {
    guard let v = view, let m = mention else { return }
    let end = v.selectedRange().location, n = (m as NSString).length + 1
    v.insertText("@\(name) ", replacementRange: NSRange(location: end - n, length: n))
    mention = nil
  }
}

/// the text field of a chat: grows with its text, Return sends, Shift-Return makes a line, Thai typing is never cut
/// short, and files can be pasted or dropped. No look of its own but the font and the colour.
public struct ComposerField: View {
  @Binding var text: String
  let focus: ComposerFocus, placeholder: String, size: CGFloat, color: Color, hint: Color, maxHeight: CGFloat, keys: ComposerKeys, onFiles: ([URL]) -> Void
  @State private var height: CGFloat = 0
  public init(text: Binding<String>, focus: ComposerFocus, placeholder: String, size: CGFloat = 15, color: Color = .primary, hint: Color = .secondary, maxHeight: CGFloat = 190, keys: ComposerKeys, onFiles: @escaping ([URL]) -> Void) {
    _text = text; self.focus = focus; self.placeholder = placeholder; self.size = size; self.color = color; self.hint = hint; self.maxHeight = maxHeight; self.keys = keys; self.onFiles = onFiles
  }
  /// one line of this field: a look can centre its buttons on it
  public static func line(_ size: CGFloat) -> CGFloat { ceil(size * 1.62) }
  public var body: some View {
    let one = Self.line(size)
    Field(text: $text, height: $height, focus: focus, name: placeholder, size: size, color: NSColor(color), keys: keys, onFiles: onFiles)
      .frame(height: min(max(one, height), maxHeight))
      .overlay(alignment: .topLeading) { if text.isEmpty { Text(placeholder).font(.system(size: size)).foregroundStyle(hint).lineLimit(1).frame(height: one).allowsHitTesting(false).accessibilityHidden(true) } }
      .accessibilityLabel(placeholder)
  }
}

private struct Field: NSViewRepresentable {
  @Binding var text: String
  @Binding var height: CGFloat
  let focus: ComposerFocus, name: String, size: CGFloat, color: NSColor, keys: ComposerKeys, onFiles: ([URL]) -> Void

  func makeCoordinator() -> Coordinator { Coordinator(self) }
  func makeNSView(context: Context) -> NSScrollView {
    let v = PasteTextView(usingTextLayoutManager: false)
    v.isRichText = false
    v.importsGraphics = false
    v.allowsUndo = true
    v.drawsBackground = false
    v.isVerticallyResizable = true
    v.isHorizontallyResizable = false
    v.autoresizingMask = [.width]
    v.textContainerInset = .zero
    v.textContainer?.widthTracksTextView = true
    v.textContainer?.lineFragmentPadding = 0
    v.isAutomaticQuoteSubstitutionEnabled = false
    v.isAutomaticDashSubstitutionEnabled = false
    v.isAutomaticTextReplacementEnabled = false
    v.writingToolsBehavior = .none
    v.delegate = context.coordinator
    v.owner = context.coordinator
    v.string = text
    context.coordinator.wrote = text
    v.registerForDraggedTypes([.fileURL, .png, .tiff])
    let s = NSScrollView()
    s.drawsBackground = false
    s.borderType = .noBorder
    s.hasVerticalScroller = true
    s.autohidesScrollers = true
    s.scrollerStyle = .overlay
    s.documentView = v
    context.coordinator.view = v
    context.coordinator.dress(v)
    focus.view = v
    return s
  }
  func updateNSView(_ s: NSScrollView, context: Context) {
    guard let v = s.documentView as? PasteTextView else { return }
    context.coordinator.parent = self
    // (another chat stands in the same field: whoever wanted the cursor for it gets it now)
    if focus.view !== v { focus.view = v; Task { @MainActor [focus] in if focus.view === v { focus.hasCursor = v.window?.firstResponder === v; focus.settle() } } }
    // SwiftUI's label stays on the area around it: a screen reader reads the text view itself
    if v.accessibilityLabel() != name { v.setAccessibilityLabel(name) }
    if v.string != text, !v.hasMarkedText() || text != context.coordinator.wrote { context.coordinator.replace(v, text) }
    if v.font?.pointSize != size { context.coordinator.dress(v) }
    context.coordinator.measure()
  }

  @MainActor final class Coordinator: NSObject, NSTextViewDelegate {
    var parent: Field
    weak var view: PasteTextView?
    init(_ p: Field) { parent = p }
    func dress(_ v: NSTextView) {
      let p = NSMutableParagraphStyle()
      p.minimumLineHeight = ComposerField.line(parent.size)
      p.maximumLineHeight = p.minimumLineHeight
      let font = NSFont.systemFont(ofSize: parent.size)
      // the letters sit in the middle of the line, not at its foot
      let up = (p.minimumLineHeight - (font.ascender - font.descender)) / 2
      let look: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: parent.color, .paragraphStyle: p, .baselineOffset: up]
      v.font = font
      v.textColor = parent.color
      v.insertionPointColor = parent.color
      v.defaultParagraphStyle = p
      v.typingAttributes = look
      if !v.string.isEmpty { v.textStorage?.setAttributes(look, range: NSRange(location: 0, length: (v.string as NSString).length)) }
    }
    func measure() {
      guard let v = view, let m = v.layoutManager, let c = v.textContainer else { return }
      m.ensureLayout(for: c)
      let h = ceil(m.usedRect(for: c).height)
      if abs(parent.height - h) > 0.5 { Task { @MainActor in self.parent.height = h } }
    }
    /// What the field said last. Anything else in the draft comes from outside: it was sent, or another chat was opened. That
    /// counts also in the middle of a word on a Japanese or Chinese keyboard, which would go on with the old words.
    var wrote = ""
    private var isReplacing = false
    func replace(_ v: NSTextView, _ text: String) {
      isReplacing = true
      if v.hasMarkedText() { v.inputContext?.discardMarkedText(); v.unmarkText() }
      v.string = text
      v.setSelectedRange(NSRange(location: (text as NSString).length, length: 0))
      isReplacing = false
      wrote = text
      dress(v)
    }
    func textDidChange(_ n: Notification) { guard !isReplacing, let v = view else { return }; wrote = v.string; parent.text = v.string; measure(); mention(v) }
    func textViewDidChangeSelection(_ n: Notification) { if let v = view { mention(v) } }
    func textDidBeginEditing(_ n: Notification) { parent.focus.isOn = true }
    func textDidEndEditing(_ n: Notification) { parent.focus.isOn = false }
    private func mention(_ v: NSTextView) {
      let at = v.selectedRange()
      var found: String?
      if at.length == 0, let r = Range(NSRange(location: 0, length: at.location), in: v.string), let m = v.string[r].firstMatch(of: /(?:^|\s)@([^\s@]{0,24})$/) { found = String(m.1) }
      if parent.focus.mention != found { let f = parent.focus; Task { @MainActor in f.mention = found } }
    }
    func textView(_ v: NSTextView, doCommandBy s: Selector) -> Bool {
      if v.hasMarkedText() { return false }
      let keys = parent.keys, listed = parent.focus.mention != nil || keys.lists()
      switch s {
      case #selector(NSResponder.insertNewline(_:)):
        if listed, keys.pick(.take) { return true }
        // (only the key press itself says so: another event may be the current one, and carries whatever is held down elsewhere)
        if let e = NSApp.currentEvent, e.type == .keyDown, e.modifierFlags.contains(.shift) { return false }
        keys.send()
        return true
      case #selector(NSResponder.insertTab(_:)): return listed && keys.pick(.take)
      case #selector(NSResponder.moveUp(_:)): return listed && keys.pick(.up) || (v.string.isEmpty && keys.up())
      case #selector(NSResponder.moveDown(_:)): return listed && keys.pick(.down)
      case #selector(NSResponder.moveLeft(_:)): return v.string.isEmpty && keys.side(-1)
      case #selector(NSResponder.moveRight(_:)): return v.string.isEmpty && keys.side(1)
      case #selector(NSResponder.cancelOperation(_:)): return keys.escape()
      default: return false
      }
    }
    func digit(_ e: NSEvent) -> Bool {
      guard view?.string.isEmpty == true, e.modifierFlags.intersection([.command, .option, .control]).isEmpty, let n = e.characters.flatMap({ Int($0) }), (1...9).contains(n) else { return false }
      // held down: only its first press is an answer, and what follows is not text either
      if e.isARepeat { return true }
      return parent.keys.digit(n)
    }
    /// files, or a picture out of another app (saved first), on a pasteboard
    func files(_ p: NSPasteboard) -> [URL] {
      if let u = p.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !u.isEmpty { return u }
      guard p.string(forType: .string) == nil, let i = NSImage(pasteboard: p), let t = i.tiffRepresentation, let d = NSBitmapImageRep(data: t)?.representation(using: .png, properties: [:]) else { return [] }
      let f = DateFormatter()
      f.locale = Locale(identifier: "en_US_POSIX")
      f.dateFormat = "yyyy-MM-dd-HHmmss"
      let to = FileManager.default.temporaryDirectory.appending(path: "picture-\(f.string(from: .now)).png")
      return (try? d.write(to: to)) == nil ? [] : [to]
    }
    func take(_ p: NSPasteboard) -> Bool { let f = files(p); if f.isEmpty { return false }; parent.onFiles(f); return true }
  }
}

private final class PasteTextView: NSTextView {
  weak var owner: Field.Coordinator?
  override func becomeFirstResponder() -> Bool { let ok = super.becomeFirstResponder(); if ok { owner?.parent.focus.hasCursor = true }; return ok }
  override func resignFirstResponder() -> Bool { let ok = super.resignFirstResponder(); if ok { owner?.parent.focus.hasCursor = false }; return ok }
  override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); if window != nil { Task { @MainActor [weak self] in self?.owner?.parent.focus.settle() } } }
  /// a text view takes ⌘. for Esc; here it means "stop the answer" and belongs to the menu bar
  override func performKeyEquivalent(with e: NSEvent) -> Bool {
    if e.modifierFlags.intersection([.command, .shift, .option, .control]) == .command, e.keyCode == 47 { return NSApp.mainMenu?.performKeyEquivalent(with: e) == true }
    return super.performKeyEquivalent(with: e)
  }
  /// AppKit says nothing while a Japanese or Chinese word is still being chosen; the draft holds what one sees
  override func setMarkedText(_ s: Any, selectedRange: NSRange, replacementRange: NSRange) {
    super.setMarkedText(s, selectedRange: selectedRange, replacementRange: replacementRange)
    owner?.textDidChange(Notification(name: NSText.didChangeNotification))
  }
  override func paste(_ sender: Any?) { if owner?.take(.general) != true { pasteAsPlainText(sender) } }
  override func keyDown(with e: NSEvent) { if owner?.digit(e) != true { super.keyDown(with: e) } }
  override func performDragOperation(_ s: any NSDraggingInfo) -> Bool { owner?.take(s.draggingPasteboard) == true || super.performDragOperation(s) }
  override var acceptableDragTypes: [NSPasteboard.PasteboardType] { super.acceptableDragTypes + [.fileURL, .png, .tiff] }
}
#endif
