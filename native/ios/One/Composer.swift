import OracleCore
import OracleKit
import SwiftUI

/// The text field that floats over the chat. Everything that belongs to the next message is in the same shape, over the words: to whom it goes
/// when that is more than this chat, trouble, what waits in line, the message one answers
struct Composer: View {
  let nav: Nav
  @Bindable var c: Conversation
  let chat: Chat
  /// how tall the words may get before they scroll
  let most: CGFloat
  @State private var to = SendTo()
  @Environment(\.dynamicTypeSize) private var reader
  /// the place always stands in the field: the same oracle somewhere else would not hear it
  private var hint: String {
    guard let b = Here.board.body(chat.id), let s = Here.board.soul(of: chat.id) else { return L("แชทนี้ไม่อยู่แล้ว", "This chat is not there any more") }
    if to.scope == .all { let n = to.targets(nav).count, all = SendTo.all(.all, nav).count; return n == all ? L("ถึง \(s.name) ทั้ง \(n) ที่", "To all \(n) of \(s.name)") : L("ถึง \(s.name) \(n) ที่", "To \(n) of \(s.name)") }
    if to.isWide { let n = to.targets(nav).count; return L("ถึง \(n) แชท", n == 1 ? "To 1 chat" : "To \(n) chats") }
    if reader.isAccessibilitySize { return L("ข้อความ", "Message") }
    let at = Here.spot(b, s)
    return b.pane.isEmpty ? L("ปลุก \(s.name) ที่ \(at)", "Wake \(s.name) at \(at)") : L("ถึง \(s.name) ที่ \(at)", "To \(s.name) at \(at)")
  }
  var body: some View {
    let trouble = LineTrouble.now(nav.store), cast = Casts.shared.isShut || (to.scope != nil && (to.scope != .all || Casts.shared.last?.failed.isEmpty != false)) ? nil : Casts.shared.last
    VStack(spacing: 8) {
      if let cast { CastNote(nav: nav, cast: cast).transition(.opacity.combined(with: .offset(y: 8))) }
      // (words for several say nothing of this one's model)
      if nav.page != .all, !to.isWide, let b = Here.board.body(chat.id), MindLine.shows(b) { MindLine(b: b, c: c).padding(.trailing, 6).transition(.opacity) }
      VStack(spacing: 0) {
        SharedNotes(nav: nav, chat: chat.id)
        if to.scope != nil { SendBar(nav: nav, to: to); Hair() }
        // one reason at a time: without a connection every other trouble is only its echo
        if let trouble { LineNote(symbol: trouble.symbol, words: trouble.words, color: T.needs, button: trouble.button, run: trouble.run); Hair() }
        else if let b = Here.board.body(chat.id), RestNote<Pill>.shows(b), to.scope == nil, c.problem == nil { RestNote(b, Here.reach, size: 15, text: T.text, soft: T.text2, alarm: T.needs, style: Pill()).padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 8); Hair() }
        else if let p = c.problem { LineNote(symbol: "exclamationmark.triangle", words: Say.problem(p), color: T.danger, button: nil) { c.problem = nil }; Hair() }
        else if Here.board.body(chat.id)?.isTwin == true { twin; Hair() }
        if !c.queue.isEmpty { QueueView(nav: nav, c: c, offline: trouble != nil); Hair() }
        if let q = c.quote { QuoteLine(quote: q) { c.quote = nil } }
        if !c.files.isEmpty { FilesLine(c: c, offline: trouble != nil) }
        row
      }.fieldShape()
    }
    .animation(.snappy(duration: 0.22), value: Parts(scope: to.scope, asked: to.isAsked, trouble: trouble?.words, problem: c.problem, queue: c.queue.count, quote: c.quote, files: c.files.count, cast: cast?.id))
    // at the start, and back from a page, the cursor stands here and not in the list's search
    .onAppear {
      if nav.words.isEmpty, nav.layer == nil { nav.focus.take() }
      // (never taken back: of two text fields that change places the old one goes last)
      nav.wide = { [to] family in if to.scope != .all { to.press(family) }; nav.focus.take() }
    }
    // the page of all its places writes to all of them
    .onChange(of: "\(nav.page == .all) \(c.id)", initial: true) { to.set(nav.page == .all ? .all : nil) }
    .onChange(of: c.draft) { to.changed() }
  }
  private struct Parts: Equatable { var scope: SendTo.Scope?, asked: Bool, trouble: String?, problem: String?, queue: Int, quote: Quote?, files: Int, cast: UUID? }
  private var twin: some View {
    HStack(spacing: 10) {
      Image(systemName: "rectangle.on.rectangle").font(.system(size: 15, weight: .medium)).foregroundStyle(T.needs).frame(width: 20).accessibilityHidden(true)
      Txt(L("แชทเดียวกันนี้เปิดอยู่สองที่ พิมพ์ที่เดียวพอ", "This same chat is open in two places. Write in one only."), .preview, T.text).whole().frame(maxWidth: .infinity, alignment: .leading)
    }.padding(.horizontal, 16).padding(.vertical, 10)
  }
  /// Return sends to whom the bar says, Esc closes the bar first
  private var keys: ComposerKeys {
    var k = nav.keys
    let usual = k.escape
    k.send = { send() }
    k.escape = { if to.scope != nil, to.scope != .all { to.close(); return true }; return usual() }
    return k
  }
  /// a finger begins with the smallest circle that reaches somebody else; the keys go through all of them, as in the terminal
  private var first: SendTo.Scope { [.everywhere, .family, .session].first { SendTo.all($0, nav).count > 1 } ?? .chat }
  private func send() { if to.scope == nil { nav.send() } else { to.send(nav) }; Touch.sent() }

  private var row: some View {
    let hasMany = Here.board.body(chat.id)?.takesFiles == true
    return HStack(alignment: .bottom, spacing: 0) {
      // (one that a purrbot wakes hears words alone)
      if hasMany {
        AttachMenu(nav) { Image(systemName: "plus").font(.system(size: 19, weight: .medium)).foregroundStyle(T.text).touchable() }.tint(T.text)
        if to.scope != .all { Button { to.scope == nil ? to.set(first) : to.close() } label: {
          Image(systemName: to.scope == nil ? "megaphone" : "megaphone.fill").font(.system(size: 17, weight: .medium)).foregroundStyle(to.scope == nil ? T.text : T.accentText).touchable()
        }.buttonStyle(Press(shape: Circle())).accessibilityLabel(L("ส่งถึงหลายแชท", "Send to several chats")).accessibilityAddTraits(to.scope == nil ? [] : .isSelected) }
      }
      ComposerField(text: $c.draft, focus: nav.focus, placeholder: hint, size: Role.chat.size, color: T.text, hint: T.text2, maxHeight: min(ComposerField.line(Role.chat.size) * 8, max(most, 90)), keys: keys, onFiles: { hasMany ? nav.store.attach($0, to: c.id) : (c.problem = PurrError.sleeps) })
        .padding(.vertical, max(0, (44 - ComposerField.line(Role.chat.size)) / 2)).padding(.leading, hasMany ? 4 : 14).padding(.trailing, 4)
      if c.canSend, c.canStop { stop(main: false) }
      if to.isWide { sendWide } else if !c.canSend, c.canStop { stop(main: true) } else { sendOne }
    }.padding(4)
    // the room beside the words is the field too
    .background { Color.clear.contentShape(Rectangle()).onTapGesture { nav.focus.call() }.accessibilityHidden(true) }
  }
  private var sendOne: some View {
    let t = Tint.of(chat), on = c.canSend, waits = c.sendsWhenUp
    return Button { send() } label: {
      Image(systemName: "arrow.up").font(.system(size: 17, weight: .semibold)).foregroundStyle(on ? t.onFill : T.text2).opacity(waits ? 0 : 1).frame(width: 36, height: 36)
        .background(on ? t.fill : T.ink(0.07), in: .circle).overlay { if waits { SpinArc(t.onFill, width: 2).padding(9) } }.touchable()
    }.buttonStyle(Press(shape: Circle(), fades: false)).disabled(!on).mark(.send)
      .accessibilityLabel(waits ? L("จะส่งเมื่อรูปพร้อม", "Goes out when the picture is ready") : on && (c.isBusy || !chat.asks.isEmpty) ? L("ต่อคิวไว้ ส่งเองเมื่อว่าง", "Wait in line, goes out by itself") : L("ส่ง", "Send"))
  }
  private var sendWide: some View {
    let n = to.targets(nav).count
    return Button(to.isAsked ? L("รันใน \(n) แชท", "Run in \(n)") : L("ส่ง \(n)", "Send \(n)")) { send() }.buttonStyle(Pill(kind: to.isAsked ? .danger : .ink)).fixedSize().disabled(!c.canSend || c.isUploading || n == 0).mark(.send).accessibilityLabel(L("ส่งถึง \(n) แชท", "Send to \(n) chats"))
  }
  private func stop(main: Bool) -> some View {
    let t = Tint.of(chat)
    return Button { nav.store.stopTurn(c.id); Touch.sent() } label: {
      Image(systemName: "stop.fill").font(.system(size: 14)).foregroundStyle(main ? t.onFill : T.text).frame(width: 36, height: 36).background(main ? t.fill : T.ink(0.09), in: .circle).touchable()
    }.buttonStyle(Press(shape: Circle())).mark(.stop).accessibilityLabel(L("หยุดคำตอบ", "Stop the answer"))
  }
}
