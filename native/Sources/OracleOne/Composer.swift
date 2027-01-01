import OracleCore
import OracleKit
import SwiftUI

/// the text field that floats over the chat, and what stands on it: names for "@", trouble, messages that wait
struct Composer: View {
  let nav: Nav
  @Bindable var c: Conversation
  let chat: Chat
  @State private var tall = false
  @State private var to = SendTo()
  private var offline: Bool { if case .offline = nav.store.connection { return true }; return false }
  /// the place always stands in the field: the same oracle somewhere else would not hear it
  private var placeholder: String {
    guard let b = Here.board.body(chat.id), let s = Here.board.soul(of: chat.id) else { return L("แชทนี้ไม่อยู่แล้ว", "This chat is not there any more") }
    let at = Here.spot(b, s)
    if to.scope == .all { let n = to.targets(nav).count, all = SendTo.all(.all, nav).count; return n == all ? L("ถึง \(s.name) ทั้ง \(n) ที่", "To all \(n) of \(s.name)") : L("ถึง \(s.name) \(n) ที่", "To \(n) of \(s.name)") }
    if to.isWide, let scope = to.scope { let n = to.targets(nav).count; return L("ถึง \(n) แชท: \(SendTo.words(scope, nav))", "To \(n) chats: \(SendTo.words(scope, nav))") }
    return b.pane.isEmpty ? L("ปลุก \(s.name) ที่ \(at)", "Wake \(s.name) at \(at)") : L("ถึง \(s.name) ที่ \(at)", "To \(s.name) at \(at)")
  }
  /// Return was pressed while a file was still on its way: it goes out as soon as the file is there
  private var goes: Bool { c.sendsWhenUp }
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      if nav.focus.mention != nil, !nav.mentions.isEmpty { MentionList(nav: nav) }
      SharedNotes(nav: nav, chat: chat.id)
      if offline { notice("wifi.slash", L("ออฟไลน์อยู่ พิมพ์ไว้ได้ ข้อความไม่หาย", "Offline. Keep typing, nothing is lost."), T.needs) }
      // one reason at a time: without a connection every other trouble is only its echo
      if Here.board.body(chat.id)?.isTwin == true { notice("rectangle.on.rectangle", L("แชทเดียวกันนี้เปิดอยู่สองที่ พิมพ์ที่เดียวพอ อีกที่จะไม่รู้เรื่อง", "This same chat is open in two places. Write in one only: the other does not hear of it."), T.needs) }
      if let b = Here.board.body(chat.id), RestNote<Pill>.shows(b), to.scope == nil {
        RestNote(b, Here.reach, size: 12.5, text: T.text, soft: T.text2, alarm: T.needs, style: Pill(height: 28)).padding(.leading, 12).padding(.trailing, 6).padding(.vertical, 5).background { let s = RoundedRectangle(cornerRadius: 12, style: .continuous); s.fill(T.sheet); s.strokeBorder(T.ink(0.14), lineWidth: 0.5) }.padding(.leading, 12)
      }
      if !offline, let p = c.problem { notice("exclamationmark.triangle", Say.problem(p), T.danger) { c.problem = nil } }
      if let cast = Casts.shared.last, !Casts.shared.isShut, to.scope == nil || to.scope == .all && !cast.failed.isEmpty { CastNote(nav: nav, cast: cast) }
      if to.scope != nil { SendBar(nav: nav, to: to) }
      // (words for several say nothing of this one's model)
      if nav.page != .all, !to.isWide, let b = Here.board.body(chat.id), MindLine.shows(b) { MindLine(b: b, c: c) }
      VStack(spacing: -14) {
        if !c.queue.isEmpty { WaitingTray(nav: nav, c: c).padding(.horizontal, 12) }
        shell
      }
    }
    // at the start, and back from a page, the cursor stands here and not in the list's search
    .onAppear {
      if nav.words.isEmpty, !nav.palette, nav.sheet == nil { nav.focus.take() }
      nav.wide = { [to] family in if to.scope != .all { to.press(family) }; nav.focus.take() }
    }
    // the page of all its places writes to all of them
    .onChange(of: "\(nav.page == .all) \(c.id)", initial: true) { to.set(nav.page == .all ? .all : nil) }
    .onDisappear { nav.wide = nil }
    .onChange(of: c.draft) { to.changed() }
  }

  /// Return sends to whom the bar says, Esc closes the bar first
  private var keys: ComposerKeys {
    var k = nav.keys
    let usual = k.escape
    k.send = { if to.scope == nil { nav.send() } else { to.send(nav) } }
    k.escape = { if to.scope != nil, to.scope != .all { to.close(); return true }; return usual() }
    return k
  }

  private var shell: some View {
    let shape = RoundedRectangle(cornerRadius: tall ? 18 : 22, style: tall ? .continuous : .circular)
    return VStack(alignment: .leading, spacing: 8) {
      if let q = c.quote { ComposerQuote(q: q) { c.quote = nil } }
      if !c.files.isEmpty { ComposerFiles(c: c) }
      HStack(alignment: .bottom, spacing: 8) {
        if Here.board.body(chat.id)?.takesFiles == true { plus }
        ComposerField(text: $c.draft, focus: nav.focus, placeholder: placeholder, size: Role.chat.size, color: T.text, hint: T.text2, maxHeight: ComposerField.line(Role.chat.size) * 8, keys: keys, onFiles: { if Here.board.body(chat.id)?.takesFiles == true { nav.store.attach($0, to: c.id) } else { c.problem = PurrError.sleeps } })
          .padding(.vertical, max(0, (28 - ComposerField.line(Role.chat.size)) / 2))
        if c.canSend, c.canStop { stop(filled: false) }
        if to.isWide { sendWide } else if !c.canSend, c.canStop { stop(filled: true) } else { send }
      }
    }
    .padding(8).padding(.leading, Here.board.body(chat.id)?.takesFiles == true ? 0 : 8)
    // the whole pill is the field, also its rim and the room beside the words. A button and not a tap: it hears the click
    // that brings the app to the front, too.
    .background { Button { nav.focus.take() } label: { shape.fill(T.sheet) }.buttonStyle(StillPress()).accessibilityHidden(true) }
    .overlay(shape.strokeBorder(T.ink(nav.focus.isOn ? 0.24 : 0.14), lineWidth: nav.focus.isOn ? 1 : 0.5).allowsHitTesting(false))
    .shadow(color: Floating.shadow, radius: 8, y: 2)
    .onGeometryChange(for: Bool.self) { $0.size.height > 56 } action: { tall = $0 }
  }

  /// pictures and files; pasted and dropped ones come here, too
  private var plus: some View {
    let words = L("แนบรูปหรือไฟล์", "Attach a picture or a file")
    return Button { Mac.pickFiles { nav.store.attach($0, to: c.id) } } label: { Image(systemName: "plus").font(.system(size: 15, weight: .medium)).foregroundStyle(T.text2).frame(width: 28, height: 28).contentShape(Circle()) }
      .buttonStyle(.plain).hand().help(L("แนบรูปหรือไฟล์ วางหรือลากมาก็ได้", "Attach a picture or a file. Paste or drop one, too")).accessibilityLabel(words)
  }
  private var sendWide: some View {
    let n = to.targets(nav).count
    return Button(to.isAsked ? L("รันใน \(n) แชท", "Run in \(n)") : L("ส่ง \(n)", "Send \(n)")) { to.send(nav) }.buttonStyle(Pill(kind: to.isAsked ? .danger : .primary, height: 28)).disabled(!c.canSend || c.isUploading || n == 0).help(L("ส่งถึง \(n) แชท ↩", "Send to \(n) chats ↩"))
  }
  private var send: some View {
    let t = Tint.of(Here.face(chat)), on = c.canSend, words = !on ? L("ส่ง ↩", "Send ↩") : goes ? L("จะส่งเมื่อไฟล์พร้อม", "Goes out when the file is ready") : c.isBusy || !chat.asks.isEmpty ? L("ต่อคิวไว้ ส่งเองเมื่อว่าง ↩", "Wait in line, goes out by itself ↩") : L("ส่ง ↩", "Send ↩")
    return Button { nav.send() } label: {
      Image(systemName: "arrow.up").font(.system(size: 14, weight: .semibold)).foregroundStyle(on ? t.onFill : T.text3).opacity(goes ? 0 : 1).frame(width: 28, height: 28)
        .background(on ? t.fill : T.ink(0.07), in: .circle).overlay { if goes { SpinArc(t.onFill, width: 2).padding(7) } }.contentShape(Circle())
    }.buttonStyle(.plain).hand().disabled(!on).help(words).accessibilityLabel(words)
  }
  private func stop(filled: Bool) -> some View {
    let t = Tint.of(Here.face(chat)), words = L("หยุดคำตอบ ⌘.", "Stop the answer ⌘.")
    return Button { nav.store.stopTurn(c.id) } label: {
      Image(systemName: "stop.fill").font(.system(size: 11)).foregroundStyle(filled ? t.onFill : T.text2).frame(width: 28, height: 28).background(filled ? t.fill : T.ink(0.07), in: .circle).contentShape(Circle())
    }.buttonStyle(.plain).hand().help(words).accessibilityLabel(words)
  }
  private func notice(_ symbol: String, _ words: String, _ color: Color, close: (() -> Void)? = nil) -> some View {
    HStack(spacing: 8) {
      Image(systemName: symbol).font(.system(size: 12, weight: .medium)).foregroundStyle(color).accessibilityHidden(true)
      Txt(words, .small, T.text).lineLimit(3).textSelection(.enabled)
      if let close { RoundButton(symbol: "xmark", words: L("ปิด", "Close"), size: 24, action: close) }
    }.padding(.leading, 12).padding(.trailing, close == nil ? 14 : 4).padding(.vertical, 3).frame(minHeight: 30)
      .background { let s = RoundedRectangle(cornerRadius: 12, style: .continuous); s.fill(T.sheet); s.fill(color.opacity(0.1)); s.strokeBorder(color.opacity(0.35), lineWidth: 0.5) }
      .padding(.leading, 12)
  }
}
