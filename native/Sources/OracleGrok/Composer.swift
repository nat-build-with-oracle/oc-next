import OracleCore
import OracleKit
import SwiftUI

/// the one place to type. Above it, only while there is something to say: trouble, no connection, waiting messages, a quote.
struct Composer: View {
  let nav: Nav
  @Bindable var c: Conversation
  let chat: Chat
  var body: some View {
    VStack(spacing: 8) {
      if let p = c.problem, !p.isEmpty, nav.store.connection.isOnline { ComposerNote(symbol: "exclamationmark.triangle", color: T.danger, words: Say.problem(p)) { IconButton(symbol: "xmark", words: L("ปิด", "Close"), size: 24) { c.problem = nil } } }
      if case .offline = nav.store.connection {
        ComposerNote(symbol: "wifi.slash", color: T.text2, words: L("ต่อเซิร์ฟเวอร์ไม่ได้ กำลังลองใหม่ให้เอง", "No connection. Trying again by itself.")) { Button(L("ลองเลย", "Try now")) { nav.store.reconnect() }.buttonStyle(Capsuled(kind: .bordered, height: 24)) }
      }
      if !c.queue.isEmpty { ComposerQueue(nav: nav, c: c, chat: chat) }
      if let q = c.quote { ComposerQuote(quote: q) { c.quote = nil; nav.focus.take() } }
      capsule
    }
    // it stands on the upper edge and grows upwards
    .overlay(alignment: .topLeading) { Color.clear.frame(width: 1, height: 0).overlay(alignment: .bottomLeading) { if !nav.mentions.isEmpty { MentionList(nav: nav).fixedSize().padding(.bottom, 8) } } }
    // the cursor belongs here when a chat opens. Once more after a moment: a new window gives it to its first text field
    .task {
      // an open dialog keeps the cursor: what is typed there must not land here
      if !nav.palette, nav.sheet == nil { nav.focus.take() }
      try? await Task.sleep(for: .milliseconds(180))
      if !nav.focus.isOn, !nav.palette, nav.sheet == nil, nav.find == nil, nav.words.isEmpty { nav.focus.take() }
    }
  }

  private var hint: String { chat.name.isEmpty && !c.isBusy ? L("พิมพ์ข้อความแรก", "Write the first message") : Say.placeholder(chat, busy: c.isBusy) }
  private var capsule: some View {
    let size = Role.chat.size, line = ComposerField.line(size), box = max(36, line + 8)
    return VStack(alignment: .leading, spacing: 8) {
      if !c.files.isEmpty { ComposerFiles(c: c).padding(.horizontal, 5).padding(.top, 5) }
      HStack(alignment: .bottom, spacing: 10) {
        RoundKey(symbol: "plus", words: L("แนบไฟล์หรือรูป", "Attach files or pictures"), kind: .quiet) { Mac.pickFiles { nav.store.attach($0, to: c.id); nav.focus.take() } }.frame(height: box)
        ComposerField(text: $c.draft, focus: nav.focus, placeholder: hint, size: size, color: T.text, hint: T.text2, maxHeight: line * 6, keys: nav.keys, onFiles: { nav.store.attach($0, to: c.id) })
          .background(FieldName(name: hint)).padding(.vertical, (box - line) / 2)
        if c.canStop, !c.canSend { RoundKey(symbol: "stop.fill", words: L("หยุดคำตอบนี้ ⌘.", "Stop this answer ⌘."), kind: .solid) { nav.store.stopTurn(c.id) }.frame(height: box) }
        else { RoundKey(symbol: "arrow.up", words: c.isBusy ? L("ส่ง จะไปต่อคิวให้ ↩", "Send, it waits its turn ↩") : L("ส่ง ↩", "Send ↩"), kind: .solid) { nav.send() }.frame(height: box).disabled(!c.canSend) }
      }
    }
    .padding(.horizontal, 9).padding(.vertical, 7)
    .background(T.composer, in: shape).overlay(shape.strokeBorder(T.strongLine, lineWidth: 1))
    .contentShape(shape).onTapGesture { nav.focus.take() }
  }
  private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: c.files.isEmpty ? 25 : 22, style: .continuous) }
}

/// the round buttons in the text field
struct RoundKey: View {
  enum Kind { case quiet, solid }
  let symbol: String, words: String, kind: Kind, run: () -> Void
  @State private var over = false
  @Environment(\.isEnabled) private var on
  var body: some View {
    Button(action: run) {
      Image(systemName: symbol).font(.system(size: symbol == "stop.fill" ? 13 : 16, weight: .semibold)).foregroundStyle(kind == .solid ? (on ? T.onBadge : T.text2) : T.text)
        .frame(width: 33, height: 33).background(kind == .solid && on ? T.badge : T.ink(over && on ? 0.16 : 0.08), in: .circle).contentShape(Circle())
    }.buttonStyle(.plain).hand().opacity(on && over && kind == .solid ? 0.85 : 1).onHover { over = $0 }.help(words).accessibilityLabel(words)
  }
}
