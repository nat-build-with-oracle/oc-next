import OracleCore
import OracleKit
import SwiftUI

/// the text field that floats over the chat, and what stands on it: names for "@", trouble, messages that wait
struct Composer: View {
  let nav: Nav
  @Bindable var c: Conversation
  let chat: Chat
  @State private var tall = false
  /// Return was pressed while a file was still on its way: it goes out as soon as the file is there
  @State private var goes = false
  private var offline: Bool { if case .offline = nav.store.connection { return true }; return false }
  private var uploading: Bool { c.files.contains { $0.path.isEmpty } }
  /// one writes to the oracle, not to the topic's name
  private var placeholder: String { var to = chat; if chat.kind == .topic, let p = chat.parent.flatMap({ nav.store.chat($0) }) { to.name = p.name }; return Say.placeholder(to, busy: c.isBusy) }
  private var typed: Bool { c.canSend || uploading }
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      if nav.focus.mention != nil, !nav.mentions.isEmpty { MentionList(nav: nav) }
      if offline { notice("wifi.slash", L("ออฟไลน์อยู่ พิมพ์ไว้ได้ ข้อความไม่หาย", "Offline. Keep typing, nothing is lost."), T.needs) }
      // one reason at a time: without a connection every other trouble is only its echo
      if !offline, let p = c.problem { notice("exclamationmark.triangle", Say.problem(p), T.danger) { c.problem = nil } }
      VStack(spacing: -14) {
        if !c.queue.isEmpty { WaitingTray(nav: nav, c: c).padding(.horizontal, 12) }
        shell
      }
    }
    .onChange(of: c.files) { if goes, !uploading { goes = false; nav.send() } }
    .onChange(of: c.id) { goes = false }
    // at the start, and back from a page, the cursor stands here and not in the list's search
    .onAppear { if nav.words.isEmpty, !nav.palette, nav.sheet == nil { nav.focus.take() } }
  }

  private var shell: some View {
    let radius: CGFloat = tall ? 18 : 22
    return VStack(alignment: .leading, spacing: 8) {
      if let q = c.quote { ComposerQuote(q: q) { c.quote = nil } }
      if !c.files.isEmpty { ComposerFiles(c: c) }
      HStack(alignment: .bottom, spacing: 8) {
        plus
        ComposerField(text: $c.draft, focus: nav.focus, placeholder: placeholder, size: Role.chat.size, color: T.text, hint: T.text2, maxHeight: ComposerField.line(Role.chat.size) * 8, keys: keys, onFiles: { nav.store.attach($0, to: c.id) })
          .padding(.vertical, max(0, (28 - ComposerField.line(Role.chat.size)) / 2))
        if typed, c.canStop { stop(filled: false) }
        if !typed, c.canStop { stop(filled: true) } else { send }
      }
    }
    .padding(8)
    // the whole pill is the field, also its rim and the room beside the words. A button and not a tap: it hears the click
    // that brings the app to the front, too.
    .background { Button { nav.focus.take() } label: { RoundedRectangle(cornerRadius: radius, style: .continuous).fill(T.sheet) }.buttonStyle(StillPress()).accessibilityHidden(true) }
    .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(T.ink(nav.focus.isOn ? 0.24 : 0.14), lineWidth: nav.focus.isOn ? 1 : 0.5).allowsHitTesting(false))
    .shadow(color: Floating.shadow, radius: 8, y: 2)
    .onGeometryChange(for: Bool.self) { $0.size.height > 56 } action: { tall = $0 }
  }
  private var keys: ComposerKeys { var k = nav.keys; k.send = submit; return k }
  private func submit() { if uploading { goes = true } else { nav.send() } }

  /// one click to the files; pictures are files too. In a group the button also knows whom one can call.
  @ViewBuilder private var plus: some View {
    let words = L("แนบไฟล์หรือรูป", "Attach files or pictures"), tip = L("แนบไฟล์หรือรูป หรือลากมาวางในแชท", "Attach files or pictures, or drop them on the chat")
    let mark = Image(systemName: "plus").font(.system(size: 14, weight: .medium)).foregroundStyle(T.text2).frame(width: 28, height: 28).background(T.ink(0.06), in: .circle).contentShape(Circle())
    if chat.kind == .group {
      mark.fixedSize().opensMenu(L("แนบไฟล์ หรือเรียกชื่อ", "Attach, or mention"), tip) {
        Button { pick() } label: { Label(L("แนบไฟล์หรือรูป…", "Attach files or pictures…"), systemImage: "paperclip") }
        Button { nav.focus.insert("@") } label: { Label(L("เรียกชื่อ oracle", "Mention an oracle"), systemImage: "at") }
      }
    } else {
      Button { pick() } label: { mark }.buttonStyle(.plain).hand().help(tip).accessibilityLabel(words)
    }
  }
  private func pick() { Mac.pickFiles { nav.store.attach($0, to: c.id) } }
  private var send: some View {
    let t = Tint.of(chat.face), words = !typed ? L("ส่ง ↩", "Send ↩") : goes ? L("จะส่งเมื่อไฟล์พร้อม", "Goes out when the file is ready") : c.isBusy || !chat.asks.isEmpty ? L("ต่อคิวไว้ ส่งเองเมื่อว่าง ↩", "Wait in line, goes out by itself ↩") : L("ส่ง ↩", "Send ↩")
    return Button(action: submit) {
      Image(systemName: "arrow.up").font(.system(size: 14, weight: .semibold)).foregroundStyle(typed ? t.onFill : T.text3).opacity(goes ? 0 : 1).frame(width: 28, height: 28)
        .background(typed ? t.fill : T.ink(0.07), in: .circle).overlay { if goes { SpinArc(t.onFill, width: 2).padding(7) } }.contentShape(Circle())
    }.buttonStyle(.plain).hand().disabled(!typed).help(words).accessibilityLabel(words)
  }
  private func stop(filled: Bool) -> some View {
    let t = Tint.of(chat.face), words = L("หยุดคำตอบ ⌘.", "Stop the answer ⌘.")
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
      .background { let s = RoundedRectangle(cornerRadius: 15, style: .continuous); s.fill(T.sheet); s.fill(color.opacity(0.1)); s.strokeBorder(color.opacity(0.35), lineWidth: 0.5) }
      .padding(.leading, 12)
  }
}
