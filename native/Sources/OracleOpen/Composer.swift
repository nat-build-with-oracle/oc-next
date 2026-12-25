import OracleCore
import OracleKit
import SwiftUI

/// where one writes: a card with the text field, and above it what belongs to the next message or stands in its way
struct Composer: View {
  let nav: Nav
  @Bindable var c: Conversation
  let chat: Chat
  /// one line became two at this many letters; it goes back below that, so the card cannot flip to and fro
  @State private var tallAt: Int?
  /// Return while a file was still uploading: it goes out when the file is there
  @State private var waitsForFiles = false
  @State private var cursor = false

  private var uploading: Bool { c.files.contains { $0.path.isEmpty } }
  private var tall: Bool { !c.files.isEmpty || c.quote != nil || c.draft.contains("\n") || tallAt != nil }
  private var offline: Bool { if case .offline = nav.store.connection { true } else { false } }
  /// one writes to the oracle, whatever the topic is called; and a topic nobody has written in has not begun
  private var words: String { chat.kind == .topic && chat.session == nil && !c.isBusy ? L("พิมพ์ข้อความแรก", "Write the first message") : Say.placeholder(chat.asks.isEmpty && chat.kind == .topic ? asOracle : chat, busy: c.isBusy) }
  private var asOracle: Chat { var o = chat; o.kind = .oracle; o.name = nav.store.chat(chat.parent ?? "")?.name ?? chat.name; return o }
  private var plan: [Todo] {
    if let t = c.turn { return t.plan.contains { $0.state != .done } ? t.plan : [] }
    // a turn that ended with something left open
    guard let m = c.messages.last, m.author == .oracle, m.plan.contains(where: { $0.state != .done }) else { return [] }
    return m.plan
  }

  var body: some View {
    VStack(spacing: 6) {
      if nav.mentions.isEmpty == false { MentionList(nav: nav) }
      if !plan.isEmpty { PlanCard(plan: plan, busy: c.isBusy) }
      if let p = c.problem, !offline { ProblemLine(words: Say.problem(p)) { c.problem = nil } }
      if offline { ComposerOffline(store: nav.store) }
      if !c.queue.isEmpty { QueueCard(nav: nav, c: c, chat: chat, offline: offline) }
      card
    }
    // each chat has its own field, and it is in the window a moment later: ask for the cursor until it can come
    .task {
      for wait in [0, 60, 250] {
        try? await Task.sleep(for: .milliseconds(wait))
        if !Task.isCancelled, nav.find == nil, nav.words.isEmpty, !nav.palette, nav.sheet == nil { nav.focus.take() }
      }
    }
    .onChange(of: c.draft) { if let n = tallAt, c.draft.count < n { tallAt = nil } }
    // what failed for want of a connection says so at the message itself
    .onChange(of: offline) { if !offline { c.problem = nil } }
    .onChange(of: uploading) { if !uploading, waitsForFiles { waitsForFiles = false; nav.send() } }
  }

  private var card: some View {
    VStack(alignment: .leading, spacing: 0) {
      if let q = c.quote { QuoteStrip(quote: q) { c.quote = nil }.padding([.horizontal, .top], 10) }
      if !c.files.isEmpty { FileStrip(c: c).padding(.top, 10) }
      ComposerField(text: $c.draft, focus: nav.focus, placeholder: words, size: Role.chat.size, color: T.text, hint: T.text3, maxHeight: 180, keys: keys, onFiles: { nav.store.attach($0, to: c.id) })
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { if $0 > ComposerField.line(Role.chat.size) * 1.5, tallAt == nil { tallAt = max(1, c.draft.count) } }
        // one field in both layouts: only its margins change, so it keeps the cursor
        .padding(.leading, tall ? 14 : 46).padding(.trailing, tall ? 14 : buttonsWidth).padding(.top, tall ? 10 : 11).padding(.bottom, tall ? 46 : 11)
    }
    .frame(minHeight: 48)
    .overlay(alignment: .bottomLeading) {
      HStack(spacing: 6) {
        IconButton(symbol: "plus", words: L("แนบไฟล์หรือรูป", "Attach files or pictures")) { Mac.pickFiles { nav.store.attach($0, to: c.id); nav.focus.take() } }
        if tall, chat.kind != .group { ModelMenu(store: nav.store, chat: chat) }
      }.padding(10)
    }
    .overlay(alignment: .bottomTrailing) { buttons.padding(10) }
    .background(T.raised, in: .rect(cornerRadius: 14, style: .continuous)).background(CursorWatch(on: $cursor))
    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(cursor ? T.focusLine : T.strongLine))
  }

  private var keys: ComposerKeys { var k = nav.keys; k.send = send; return k }
  private func send() { if uploading { waitsForFiles = c.canSend || !c.files.isEmpty } else { nav.send() } }
  private var buttonsWidth: CGFloat { c.canStop && c.canSend ? 80 : 46 }

  /// send; or stop, while it works and nothing is typed; both when there is something to put in line
  @ViewBuilder private var buttons: some View {
    HStack(spacing: 6) {
      if c.canStop, c.canSend { round("stop.fill", L("หยุดคำตอบ  ⌘.", "Stop the answer  ⌘."), size: 11, filled: false) { nav.store.stopTurn(c.id) } }
      if c.canStop, !c.canSend { round("stop.fill", L("หยุดคำตอบ  ⌘.", "Stop the answer  ⌘."), size: 11) { nav.store.stopTurn(c.id) } }
      else if waitsForFiles { SpinArc(T.text3, width: 2).frame(width: 16, height: 16).frame(width: 28, height: 28).help(L("ส่งเมื่ออัปโหลดเสร็จ", "Goes out when the upload is done")) }
      else {
        let line = c.isBusy || offline || !chat.asks.isEmpty
        round("arrow.up", line ? L("เข้าคิวไว้ ส่งให้เองเมื่อว่าง  ↩", "Put in line, goes out by itself  ↩") : L("ส่ง  ↩", "Send  ↩"), size: 14, action: send).disabled(!c.canSend && !uploading).opacity(c.canSend || uploading ? 1 : 0.35)
      }
    }
  }
  private func round(_ symbol: String, _ words: String, size: CGFloat, filled: Bool = true, action: @escaping () -> Void) -> some View {
    Button(action: action) { Image(systemName: symbol).font(.system(size: size, weight: .bold)).foregroundStyle(filled ? T.onPrimary : T.text).frame(width: 28, height: 28).background(filled ? T.primary : T.ink(0.1), in: .circle).contentShape(Circle()) }
      .buttonStyle(.plain).hand().help(words).accessibilityLabel(words)
  }
}
