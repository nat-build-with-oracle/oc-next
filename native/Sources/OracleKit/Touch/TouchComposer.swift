#if os(iOS)
import GameController
import OracleCore
import SwiftUI
import UIKit

/// put the cursor into a text field, or words into it, from anywhere (a shortcut, a menu, a picked name)
@MainActor @Observable public final class ComposerFocus {
  @ObservationIgnored weak var view: UITextView?
  /// true while the cursor is in the field
  public internal(set) var isOn = false
  public var hasCursor: Bool { isOn }
  /// "@pe" at the cursor: what comes after the @, else nil
  public internal(set) var mention: String?
  @ObservationIgnored private var wanted: Date?
  /// when the app put the cursor into the field, not the person
  @ObservationIgnored private var took: Date?
  public init() {}
  /// a real keyboard is there: the cursor may go into the field at any time, because no keyboard comes up over the chat.
  /// What is connected may only call itself one (a simulator always has one), so iOS has the last word: `showsOwn`.
  public static var hasKeys: Bool { GCKeyboard.coalesced != nil && !showsOwn }
  /// iOS brought up its own keyboard although one is connected
  fileprivate static var showsOwn = false
  /// a chat was opened, a card was answered: the cursor goes back into the field, unless that would bring the on-screen keyboard up
  /// The field is held while nothing stands in it: where the finger is, in the window, from its beginning to its end. nil: the field has only what iPadOS gives it
  @ObservationIgnored public var held: ((UIGestureRecognizer.State, CGPoint) -> Void)?
  public func take() { if Self.hasKeys { took = .now; want() } }
  /// the person wants to type now (a reply, a suggestion to change)
  public func call() { took = nil; want() }
  private func want() { wanted = .now; Task { @MainActor in self.settle() } }
  /// a keyboard comes up: iOS's own, or only the small bar that goes with a real one. Nobody asked for the former: away with it.
  fileprivate func keyboardComes(whole: Bool) {
    Self.showsOwn = whole
    // (a slow start brings it late)
    if whole, let t = took, t.timeIntervalSinceNow > -10 { took = nil; Task { @MainActor in self.drop() } }
  }
  /// a finger in the field: from here on a keyboard is wished for
  fileprivate func touched() { took = nil }
  /// what Return does on a real keyboard (for a picture that has none)
  func pressReturn() { (view as? PasteTextView)?.owner?.parent.keys.send() }
  /// the on-screen keyboard goes away
  public func drop() { wanted = nil; view?.resignFirstResponder() }
  /// What stands in the field at this moment, also words that a dictation or a keyboard still holds as not yet settled: a press on "send" means all of them
  public func commits() -> String? { guard let v = view else { return nil }; if v.markedTextRange != nil { v.unmarkText() }; return v.text }
  public func pastes() { call(); Task { @MainActor in self.view?.paste(nil) } }
  func settle() {
    guard let since = wanted, let v = view, v.window != nil else { return }
    wanted = nil
    guard since.timeIntervalSinceNow > -1 else { return }
    // whoever writes in it already keeps the place where they write
    guard !v.isFirstResponder else { return }
    v.becomeFirstResponder()
    v.selectedRange = NSRange(location: (v.text as NSString).length, length: 0)
  }
  public func insert(_ s: String) { call(); Task { @MainActor in if let v = self.view { v.insertText(ComposerKeys.spaced(s, in: v.text, at: v.selectedRange.location)) } } }
  /// put a picked name where "@pe" stands
  public func complete(_ name: String) {
    guard let v = view, let m = mention else { return }
    let end = v.selectedRange.location, n = (m as NSString).length + 1
    if let a = v.position(from: v.beginningOfDocument, offset: end - n), let b = v.position(from: a, offset: n), let r = v.textRange(from: a, to: b) { v.replace(r, withText: "@\(name) ") }
    mention = nil
  }
}

/// the text field of a chat: grows with its text; on the on-screen keyboard Return makes a line and the button sends, on a
/// real keyboard Return sends and Shift-Return makes a line. Pictures can be pasted. No look of its own but font and colour.
public struct ComposerField: View {
  @Binding var text: String
  let focus: ComposerFocus, placeholder: String, size: CGFloat, color: Color, hint: Color, maxHeight: CGFloat, keys: ComposerKeys, onFiles: ([URL]) -> Void
  @Environment(\.dynamicTypeSize) private var reader
  public init(text: Binding<String>, focus: ComposerFocus, placeholder: String, size: CGFloat = 17, color: Color = .primary, hint: Color = .secondary, maxHeight: CGFloat = 190, keys: ComposerKeys, onFiles: @escaping ([URL]) -> Void) {
    _text = text; self.focus = focus; self.placeholder = placeholder; self.size = size; self.color = color; self.hint = hint; self.maxHeight = maxHeight; self.keys = keys; self.onFiles = onFiles
  }
  /// one line of this field at the normal text size: a look can centre its buttons on it
  public static func line(_ size: CGFloat) -> CGFloat { ceil(size * 1.62) }
  public var body: some View {
    let size = Role.scaled(size, reader), one = Self.line(size)
    Field(text: $text, focus: focus, name: placeholder, size: size, color: UIColor(color), maxHeight: max(maxHeight, one * 2), keys: keys, onFiles: onFiles)
      .overlay(alignment: .topLeading) { if text.isEmpty { Text(placeholder).font(.system(size: size)).foregroundStyle(hint).lineLimit(1).frame(height: one).allowsHitTesting(false).accessibilityHidden(true) } }
  }
}

private struct Field: UIViewRepresentable {
  @Binding var text: String
  let focus: ComposerFocus, name: String, size: CGFloat, color: UIColor, maxHeight: CGFloat, keys: ComposerKeys, onFiles: ([URL]) -> Void

  func makeCoordinator() -> Coordinator { Coordinator(self) }
  func makeUIView(context: Context) -> PasteTextView {
    let v = PasteTextView(usingTextLayoutManager: false)
    v.backgroundColor = .clear
    v.textContainerInset = .zero
    v.textContainer.lineFragmentPadding = 0
    v.isScrollEnabled = false
    v.showsVerticalScrollIndicator = false
    v.smartQuotesType = .no
    v.smartDashesType = .no
    v.writingToolsBehavior = .none
    v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    v.accessibilityIdentifier = Mark.composer.rawValue
    v.delegate = context.coordinator
    v.owner = context.coordinator
    v.watchKeyboards()
    v.listensForHold()
    v.text = text
    context.coordinator.wrote = text
    context.coordinator.view = v
    context.coordinator.dress(v)
    focus.view = v
    return v
  }
  func updateUIView(_ v: PasteTextView, context: Context) {
    let c = context.coordinator
    let sized = c.parent.size != size || c.parent.color != color
    c.parent = self
    if focus.view !== v { focus.view = v }
    if v.accessibilityLabel != name { v.accessibilityLabel = name }
    if v.text != text, v.markedTextRange == nil || text != c.wrote { c.replace(v, text) } else if sized { c.dress(v) }
  }
  func sizeThatFits(_ p: ProposedViewSize, uiView v: PasteTextView, context: Context) -> CGSize? {
    guard let w = p.width, w > 0, w.isFinite else { return nil }
    let one = ComposerField.line(size), all = ceil(v.sizeThatFits(CGSize(width: w, height: .greatestFiniteMagnitude)).height)
    let scrolls = all > maxHeight
    if v.isScrollEnabled != scrolls { Task { @MainActor in v.isScrollEnabled = scrolls } }
    return CGSize(width: w, height: min(max(one, all), maxHeight))
  }

  @MainActor final class Coordinator: NSObject, UITextViewDelegate {
    var parent: Field
    weak var view: PasteTextView?
    init(_ p: Field) { parent = p }
    func dress(_ v: UITextView) {
      let p = NSMutableParagraphStyle()
      p.minimumLineHeight = ComposerField.line(parent.size)
      p.maximumLineHeight = p.minimumLineHeight
      let font = UIFont.systemFont(ofSize: parent.size)
      // the letters sit in the middle of the line, not at its foot
      let up = (p.minimumLineHeight - font.lineHeight) / 2
      let look: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: parent.color, .paragraphStyle: p, .baselineOffset: up]
      let at = v.selectedRange
      if !v.text.isEmpty { v.textStorage.setAttributes(look, range: NSRange(location: 0, length: (v.text as NSString).length)) }
      v.typingAttributes = look
      v.tintColor = parent.color
      v.selectedRange = at
      v.invalidateIntrinsicContentSize()
    }
    /// What the field said last. Anything else in the draft comes from outside: it was sent, or another chat was opened. That
    /// counts also in the middle of a word on a Japanese or Chinese keyboard, which would go on with the old words.
    var wrote = ""
    private var isReplacing = false
    func replace(_ v: UITextView, _ text: String) {
      isReplacing = true
      if v.markedTextRange != nil { v.unmarkText() }
      v.text = text
      isReplacing = false
      wrote = text
      dress(v)
    }
    func textViewDidChange(_ v: UITextView) { if !isReplacing { wrote = v.text; parent.text = v.text; mention(v) } }
    func textViewDidChangeSelection(_ v: UITextView) { mention(v) }
    func textView(_ v: UITextView, editMenuForTextIn range: NSRange, suggestedActions: [UIMenuElement]) -> UIMenu? { (v as? PasteTextView)?.isHeld == true ? UIMenu(children: []) : nil }
    func textViewDidBeginEditing(_ v: UITextView) { parent.focus.isOn = true }
    func textViewDidEndEditing(_ v: UITextView) { parent.focus.isOn = false }
    private func mention(_ v: UITextView) {
      let at = v.selectedRange
      var found: String?
      if at.length == 0, let r = Range(NSRange(location: 0, length: at.location), in: v.text), let m = v.text[r].firstMatch(of: /(?:^|\s)@([^\s@]{0,24})$/) { found = String(m.1) }
      if parent.focus.mention != found { let f = parent.focus; Task { @MainActor in f.mention = found } }
    }
    /// a key of a real keyboard; true = used up
    func key(_ k: UIKey) -> Bool {
      guard let v = view, v.markedTextRange == nil else { return false }
      let keys = parent.keys, listed = parent.focus.mention != nil || keys.lists()
      let plain = k.modifierFlags.intersection([.command, .alternate, .control]).isEmpty
      switch k.keyCode {
      case .keyboardReturnOrEnter, .keypadEnter:
        guard plain else { return false }
        if listed, keys.pick(.take) { return true }
        if k.modifierFlags.contains(.shift) { return false }
        keys.send()
        return true
      case .keyboardTab: return listed && keys.pick(.take)
      case .keyboardUpArrow: return plain && (listed && keys.pick(.up) || (v.text.isEmpty && keys.up()))
      case .keyboardDownArrow: return plain && listed && keys.pick(.down)
      case .keyboardEscape: return keys.escape()
      default:
        guard v.text.isEmpty, plain, let n = Int(k.characters), (1...9).contains(n) else { return false }
        return keys.digit(n)
      }
    }
    func paste() -> Bool {
      let then = parent.onFiles
      return Attacher.take(UIPasteboard.general.itemProviders) { then($0) }
    }
  }
}

private final class PasteTextView: UITextView, UIGestureRecognizerDelegate {
  weak var owner: Field.Coordinator?
  private var hold: UILongPressGestureRecognizer?
  /// (what iPadOS brings for the same hold, a loupe or a line with AutoFill, stays away that once)
  private(set) var isHeld = false
  func listensForHold() {
    let g = UILongPressGestureRecognizer(target: self, action: #selector(holds(_:)))
    g.minimumPressDuration = 0.32; g.delegate = self; hold = g
    addGestureRecognizer(g)
  }
  override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
    if g === hold { return text.isEmpty && markedTextRange == nil && owner?.parent.focus.held != nil }
    return super.gestureRecognizerShouldBegin(g)
  }
  @objc private func holds(_ g: UILongPressGestureRecognizer) {
    if g.state == .began { isHeld = true; for o in gestureRecognizers ?? [] where o !== g && o.isEnabled { o.isEnabled = false; o.isEnabled = true } }
    owner?.parent.focus.held?(g.state, g.location(in: window))
    if g.state == .ended || g.state == .cancelled || g.state == .failed { Task { @MainActor [weak self] in try? await Task.sleep(for: .seconds(0.6)); self?.isHeld = false } }
  }
  override func didMoveToWindow() { super.didMoveToWindow(); if window != nil { Task { @MainActor [weak self] in self?.owner?.parent.focus.settle() } } }
  func watchKeyboards() {
    NotificationCenter.default.addObserver(self, selector: #selector(keyboardComes(_:)), name: UIResponder.keyboardWillShowNotification, object: nil)
    NotificationCenter.default.addObserver(self, selector: #selector(keysConnected), name: .GCKeyboardDidConnect, object: nil)
  }
  @objc private func keyboardComes(_ n: Notification) {
    guard let h = (n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect)?.height, h > 0 else { return }
    owner?.parent.focus.keyboardComes(whole: h > 140)
  }
  @objc private func keysConnected() { Task { @MainActor in ComposerFocus.showsOwn = false } }
  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { owner?.parent.focus.touched(); super.touchesBegan(touches, with: event) }
  override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
    if let k = presses.first?.key, owner?.key(k) == true { return }
    super.pressesBegan(presses, with: event)
  }
  override func canPerformAction(_ a: Selector, withSender s: Any?) -> Bool { (a == #selector(paste(_:)) && Attacher.file(UIPasteboard.general.types, named: false) != nil) || super.canPerformAction(a, withSender: s) }
  override func paste(_ sender: Any?) { if owner?.paste() != true { super.paste(sender) } }
}

/// a one-line search field without a look: on a real keyboard ↑ ↓ Return and Esc go to the list under it
public struct KeyField: View {
  public enum Key: Equatable { case up, down, take, escape, backspaceOnEmpty }
  let placeholder: String
  @Binding var text: String
  let size: CGFloat, color: Color, hint: Color, takesFocus: Bool, keys: (Key) -> Bool
  @FocusState private var on: Bool
  @Environment(\.dynamicTypeSize) private var reader
  public init(_ placeholder: String, text: Binding<String>, size: CGFloat = 17, color: Color = .primary, hint: Color = .secondary, takesFocus: Bool = true, keys: @escaping (Key) -> Bool = { _ in false }) {
    self.placeholder = placeholder; _text = text; self.size = size; self.color = color; self.hint = hint; self.takesFocus = takesFocus; self.keys = keys
  }
  public var body: some View {
    TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(hint)).focused($on)
      .font(.system(size: Role.scaled(size, reader))).foregroundStyle(color).textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.done)
      .onSubmit { _ = keys(.take) }
      // with ⌘ or ⌥ held an arrow is the menu's: the next chat, not the next hit
      .onKeyPress(keys: [.upArrow, .downArrow]) { p in
        p.modifiers.isDisjoint(with: [.command, .option, .control, .shift]) && keys(p.key == .upArrow ? .up : .down) ? .handled : .ignored
      }
      .onKeyPress(.escape) { keys(.escape) ? .handled : .ignored }
      .accessibilityLabel(placeholder)
      .onAppear { if takesFocus { on = true } }
  }
}
#endif
