import AppKit
import OracleCore
import OracleKit
import SwiftUI

// Small parts that the cards, the panels and the dialogs share.

extension View {
  /// something above the window: solid, so small words stay readable, with the shadow under the whole shape only
  func floats(_ radius: CGFloat) -> some View {
    clipShape(.rect(cornerRadius: radius, style: .continuous))
      .background { RoundedRectangle(cornerRadius: radius, style: .continuous).fill(T.raised).shadow(color: .black.opacity(0.24), radius: 28, y: 12) }
      .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(T.ink(0.1), lineWidth: 1))
  }
}

/// a list that is as tall as what is in it, up to `max`, and scrolls after that. For floating things only.
struct HugScroll<Content: View>: View {
  let max: CGFloat
  @ViewBuilder var content: Content
  @State private var height: CGFloat = 0
  var body: some View {
    ScrollView { content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 } }
      .scrollIndicators(.never) // a mouse's wide scroller would push the content aside
      .scrollBounceBehavior(.basedOnSize).frame(maxHeight: height == 0 ? max : min(height, max))
  }
}

/// words one can read to the end: more than `most` lines fold behind "show all" and open in place, never a box that scrolls.
/// `whole` is the caller's, because a card asks for the click before it lets one allow something half read.
struct Foldable: View {
  let text: String, role: Role
  var color = T.text
  /// how many letters fit into a line here, to know whether it has to fold before it is drawn
  var perLine = 46
  var most = 9
  @Binding var whole: Bool
  static func lines(_ s: String, _ perLine: Int) -> Int { s.split(separator: "\n", omittingEmptySubsequences: false).reduce(0) { $0 + max(1, ($1.count + perLine - 1) / perLine) } }
  static func isLong(_ s: String, _ perLine: Int, _ most: Int = 9) -> Bool { lines(s, perLine) > most + 2 }
  var body: some View {
    let long = Self.isLong(text, perLine, most)
    VStack(alignment: .leading, spacing: 6) {
      Txt(text, role, color).lineLimit(long && !whole ? most : nil).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
      if long {
        Button(whole ? L("ย่อ", "Show less") : L("แสดงทั้งหมด", "Show all")) { whole.toggle() }.buttonStyle(SoftButton(kind: .soft, height: 24))
      }
    }
  }
}

/// exactly what was asked, in mono, on its own ground
struct CodeBox: View {
  let text: String
  var title: String?
  var ground = T.codeBlock
  var perLine = 46
  @Binding var whole: Bool
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      if let title { Txt(title, .small, T.text2) }
      Foldable(text: text, role: .code, perLine: perLine, whole: $whole)
    }.padding(10).frame(maxWidth: .infinity, alignment: .leading).background(ground, in: .rect(cornerRadius: 12, style: .continuous))
  }
}

/// the ground of a text field, with a ring that says where the cursor is
struct FieldBox<Content: View>: View {
  var on = false
  @ViewBuilder var content: Content
  var body: some View {
    content.padding(.horizontal, 12).padding(.vertical, 7).frame(minHeight: 36).background(T.page, in: .rect(cornerRadius: 10, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(on ? T.focusLine : T.strongLine, lineWidth: 1))
  }
}

/// a small text field inside a card or a dialog: grows to a few lines, Return does the main thing, Esc goes back
struct GrowField: View {
  @Binding var text: String
  let focus: ComposerFocus, placeholder: String
  var lines: CGFloat = 3
  var takesFocus = true
  let send: () -> Void, back: () -> Void
  @State private var on = false
  var body: some View {
    var keys = ComposerKeys(send: send)
    keys.escape = { back(); return true }
    return FieldBox(on: on) {
      ComposerField(text: $text, focus: focus, placeholder: placeholder, size: 14, color: T.text, hint: T.text3, maxHeight: ComposerField.line(14) * lines, keys: keys, onFiles: { _ in })
    }.background(CursorWatch(on: $on))
    // the field is in the window only a moment after it is drawn. Asked once, the cursor stayed in the chat's own field,
    // and the reason for a "no" went out as a message
    .task { for wait in [0, 40, 120, 250] where takesFocus && !on { try? await Task.sleep(for: .milliseconds(wait)); if !Task.isCancelled, !on { focus.take() } } }
  }
}

/// says when the cursor comes into a text field inside this view and when it leaves. The kit's own sign (`focus.isOn`)
/// waits for the first letter, so the ring would jump on while one types
struct CursorWatch: NSViewRepresentable {
  @Binding var on: Bool
  final class Eye: NSView {
    var tell: (Bool) -> Void = { _ in }
    private var watch: NSKeyValueObservation?
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      watch = window?.observe(\.firstResponder, options: [.initial, .new]) { [weak self] _, _ in Task { @MainActor in self?.look() } }
    }
    private func look() {
      guard let v = window?.firstResponder as? NSTextView, !v.isFieldEditor else { return tell(false) }
      let at = convert(NSPoint(x: v.bounds.midX, y: v.bounds.midY), from: v)
      tell(bounds.insetBy(dx: 0, dy: -2000).contains(at) && abs(at.y - bounds.midY) < bounds.height / 2 + v.bounds.height / 2)
    }
  }
  func makeNSView(context: Context) -> Eye { Eye() }
  func updateNSView(_ v: Eye, context: Context) { v.tell = { now in if on != now { on = now } } }
}

/// a symbol on a soft tint of its colour: what kind of card this is
struct Sign: View {
  let symbol: String, tint: Color, ink: Color
  var size: CGFloat = 30
  var body: some View { Image(systemName: symbol).font(.system(size: size * 0.47, weight: .semibold)).foregroundStyle(ink).frame(width: size, height: size).background(tint.opacity(0.16), in: .rect(cornerRadius: size * Face.soft, style: .continuous)).accessibilityHidden(true) }
}

/// "⇧⌘K"
struct KeyCap: View {
  let keys: String
  init(_ keys: String) { self.keys = keys }
  var body: some View { Text(keys).font(.system(size: 12)).foregroundStyle(T.text2).padding(.horizontal, 6).frame(minWidth: 22, minHeight: 20).background(T.ink(0.07), in: .rect(cornerRadius: 5)).fixedSize() }
}

@MainActor enum Who {
  /// who speaks: a topic speaks as its oracle, a running session as the oracle whose folder it runs in
  static func name(_ c: Chat, _ store: OracleStore) -> String {
    switch c.kind {
    case .topic: c.parent.flatMap { store.chat($0)?.name } ?? Say.name(c)
    case .session: c.about ?? Say.name(c)
    default: Say.name(c)
    }
  }
  /// "solis-oracle": the folder without its owner, for narrow places
  static func folder(_ p: Place) -> String { p.folder.split(separator: "/").last.map(String.init) ?? p.folder }
  /// for a list where the place is not clear: "Solis · ค่าไฟเดือนธันวา"
  static func title(_ c: Chat, _ store: OracleStore) -> String { c.kind == .topic ? name(c, store) + " · " + Say.name(c) : Say.name(c) }
}
