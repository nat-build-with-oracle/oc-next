import OracleCore
import OracleKit
import SwiftUI

/// The text field that floats over the chat. Everything that belongs to the next message is in the same shape, over the
/// words: names for "@", trouble, what waits in line, the message one answers, files.
struct Composer: View {
  let nav: Nav
  @Bindable var c: Conversation
  let chat: Chat
  /// how tall the words may get before they scroll
  let most: CGFloat
  @Environment(\.dynamicTypeSize) private var reader
  /// What one would write here, in one short line: a field cuts what does not fit. The name on top says to whom.
  private var hint: String {
    let big = reader.isAccessibilitySize
    if !chat.asks.isEmpty { return big ? L("ตอบก่อน", "Answer above") : L("ตอบด้านบนก่อน", "Answer above first") }
    if c.isBusy { return big ? L("ข้อความต่อไป", "Next message") : L("พิมพ์ข้อความต่อไป", "Write the next message") }
    if big { return L("ข้อความ", "Message") }
    guard chat.kind == .topic else { return Say.placeholder(chat, busy: false) }
    if chat.name.isEmpty { return L("พิมพ์ข้อความแรก", "Write the first message") }
    // one writes to the oracle, not to the topic's name
    var home = chat
    if let p = chat.parent.flatMap({ nav.store.chat($0) }) { home.name = p.name }
    return Say.placeholder(home, busy: false)
  }
  var body: some View {
    let names = nav.focus.mention == nil ? [] : nav.mentions, trouble = LineTrouble.now(nav.store)
    VStack(spacing: 0) {
      if !names.isEmpty { MentionList(nav: nav, names: names); Hair() }
      // one reason at a time: without a connection every other trouble is only its echo
      if let trouble { LineNote(symbol: trouble.symbol, words: trouble.words, color: T.needs, button: trouble.button, run: trouble.run); Hair() }
      else if let p = c.problem { LineNote(symbol: "exclamationmark.triangle", words: Say.problem(p), color: T.danger, button: nil) { c.problem = nil }; Hair() }
      if !c.queue.isEmpty { QueueView(nav: nav, c: c, offline: trouble != nil); Hair() }
      if let q = c.quote { QuoteLine(quote: q) { c.quote = nil } }
      if !c.files.isEmpty { FilesLine(c: c, offline: trouble != nil) }
      row
    }
    .fieldShape()
    .animation(.snappy(duration: 0.22), value: Parts(names: names.count, trouble: trouble?.words, problem: c.problem, queue: c.queue.count, quote: c.quote, files: c.files.count))
    // at the start, and back from a page, the cursor stands here and not in the list's search
    .onAppear { if nav.words.isEmpty, nav.layer == nil { nav.focus.take() } }
  }
  private struct Parts: Equatable { var names: Int, trouble: String?, problem: String?, queue: Int, quote: Quote?, files: Int }

  private var row: some View {
    HStack(alignment: .bottom, spacing: 0) {
      AttachMenu(nav) { Image(systemName: "plus").font(.system(size: 19, weight: .medium)).foregroundStyle(T.text).touchable() }.tint(T.text)
      if chat.kind == .group {
        Button { nav.focus.insert("@") } label: { Image(systemName: "at").font(.system(size: 18, weight: .medium)).foregroundStyle(T.text).touchable() }.buttonStyle(Press(shape: Circle())).accessibilityLabel(L("เรียกชื่อ oracle", "Call one by name"))
      }
      ComposerField(text: $c.draft, focus: nav.focus, placeholder: hint, size: Role.chat.size, color: T.text, hint: T.text2, maxHeight: min(ComposerField.line(Role.chat.size) * 8, max(most, 90)), keys: nav.keys, onFiles: { nav.store.attach($0, to: c.id) })
        .padding(.vertical, max(0, (44 - ComposerField.line(Role.chat.size)) / 2)).padding(.horizontal, 4)
      if c.canSend, c.canStop { stop(main: false) }
      if !c.canSend, c.canStop { stop(main: true) } else { send }
    }.padding(4)
    // the room beside the words is the field too
    .background { Color.clear.contentShape(Rectangle()).onTapGesture { nav.focus.call() }.accessibilityHidden(true) }
  }
  private var send: some View {
    let t = Tint.of(chat), on = c.canSend, waits = c.sendsWhenUp
    return Button { nav.send(); Touch.sent() } label: {
      Image(systemName: "arrow.up").font(.system(size: 17, weight: .semibold)).foregroundStyle(on ? t.onFill : T.text2).opacity(waits ? 0 : 1).frame(width: 36, height: 36)
        .background(on ? t.fill : T.ink(0.07), in: .circle).overlay { if waits { SpinArc(t.onFill, width: 2).padding(9) } }.touchable()
    }.buttonStyle(Press(shape: Circle(), fades: false)).disabled(!on).mark(.send)
      .accessibilityLabel(waits ? L("จะส่งเมื่อไฟล์พร้อม", "Goes out when the file is ready") : on && (c.isBusy || !chat.asks.isEmpty) ? L("ต่อคิวไว้ ส่งเองเมื่อว่าง", "Wait in line, goes out by itself") : L("ส่ง", "Send"))
  }
  private func stop(main: Bool) -> some View {
    let t = Tint.of(chat)
    return Button { nav.store.stopTurn(c.id); Touch.sent() } label: {
      Image(systemName: "stop.fill").font(.system(size: 14)).foregroundStyle(main ? t.onFill : T.text).frame(width: 36, height: 36).background(main ? t.fill : T.ink(0.09), in: .circle).touchable()
    }.buttonStyle(Press(shape: Circle())).mark(.stop).accessibilityLabel(L("หยุดคำตอบ", "Stop the answer"))
  }
}
