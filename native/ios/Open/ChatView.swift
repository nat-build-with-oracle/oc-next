import OracleCore
import OracleKit
import SwiftUI

/// the open chat: who it is and its topics on top, the messages, and the text field where the thumb is
struct ChatView: View {
  let nav: Nav, id: ChatID
  @State private var dropping = false
  /// the message one picks words from
  @State private var picking: Message?
  @State private var width: CGFloat = 400
  /// what others take of the bar: the clock of an open iPhone Duo held upright, the buttons of a small window on an iPad
  @State private var taken: CGFloat = 0
  var body: some View {
    let c = nav.store.conversation(id)
    if let chat = nav.store.chat(id) {
      ZStack {
        switch c.phase {
        case .loading: ChatLoading()
        case .failed(let why): ChatFailed(nav: nav, chat: chat, why: why)
        case .ready: if c.isEmpty, chat.asks.isEmpty { ChatEmpty(nav: nav, chat: chat) } else { Lane(nav: nav, c: c, chat: chat, lane: min(720, width - 24)) { picking = $0 } }
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity).accessibilityElement(children: .contain).mark(.chat)
      .safeAreaInset(edge: .top, spacing: 0) { ChatTop(nav: nav, chat: chat, c: c).onPage(.top) }
      .safeAreaInset(edge: .bottom, spacing: 0) { Composer(nav: nav, c: c, chat: chat).readingWidth(744).onPage(.bottom) }
      .scrollEdgeEffectHidden(true, for: .vertical)
      .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
      .onGeometryChange(for: CGFloat.self) { g in
        let corner = g.containerCornerInsets, safe = g.safeAreaInsets
        return max(0, corner.topLeading.width - safe.leading) + max(0, corner.topTrailing.width - safe.trailing)
      } action: { taken = $0 }
      .background(T.page.ignoresSafeArea())
      .overlay { if dropping { DropCover(tint: chat.tint) } }
      .takesFiles(over: $dropping) { nav.store.attach($0, to: id); nav.focus.take() }
      .chatBar(nav, chat, c, room: width - taken)
      .task(id: Condition.Moment(chat)) { if chat.kind != .group { await Condition.shared.ask(id, nav.store) } }
      .sheet(item: $picking) { PickWords(message: $0) }
      .readsRequests(nav.store)
    } else { NoChat(nav: nav) }
  }
}

/// the messages. It does not read the running turn, so words that stream in do not draw a long chat anew
private struct Lane: View {
  let nav: Nav, c: Conversation, chat: Chat, lane: CGFloat, pick: (Message) -> Void
  /// the newest message there was while the end was on the screen: what comes later is news
  @State private var seen: String?
  @State private var kept = Kept()
  var body: some View {
    let rows = kept.join(c.rows, reading: !nav.scroller.atBottom), last = rows.last?.id, hits = nav.hits, hit = hits.indices.contains(nav.hit) ? hits[hits.count - 1 - nav.hit] : nil
    ChatScroll(nav.scroller, hasOlder: c.hasOlder, loadOlder: { nav.store.loadOlder(c.id) }) {
      VStack(spacing: 0) {
        if c.hasOlder { Button(L("ดูข้อความก่อนหน้า", "Older messages")) { nav.store.loadOlder(c.id) }.buttonStyle(SoftButton(kind: .plain, height: 36)).padding(.vertical, 4) }
        ForEach(rows) { MessageRow(nav: nav, chat: chat, row: $0, lane: lane, isHit: $0.id == hit, pick: pick).message($0.id) }
        LiveRow(nav: nav, c: c, chat: chat, lane: lane)
        ForEach(chat.asks) { AskCard(ask: $0, chat: chat, nav: nav).frame(maxWidth: 520, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 14).id($0.id) }
        WorkingLine(nav: nav, c: c, chat: chat)
      }.scrollTargetLayout().frame(width: lane).frame(maxWidth: .infinity).padding(.top, 8).padding(.bottom, 14)
    }
    .overlay(alignment: .bottomTrailing) { if !nav.scroller.atBottom, nav.scroller.below > 120 { ToNewest(count: news(rows)) { nav.scroller.jump() }.accessibilitySortPriority(-1).padding(12).transition(.opacity) } }
    .moves(.easeOut(duration: 0.16), nav.scroller.atBottom)
    .onChange(of: last, initial: true) { if nav.scroller.atBottom { seen = last } }
    .onChange(of: nav.scroller.atBottom) { if nav.scroller.atBottom { seen = last } }
  }
  private func news(_ rows: [LaneRow]) -> Int {
    guard let seen, let i = rows.lastIndex(where: { $0.id == seen }) else { return 0 }
    return rows[(i + 1)...].filter { $0.message.author == .oracle }.count
  }
}

/// The core holds the newest 60 messages: each new one drops the oldest, and all the others would move up under the eyes of
/// a person who reads further up. The dropped ones stay until the end of the chat is on the screen again
@MainActor private final class Kept {
  private var rows: [LaneRow] = []
  func join(_ new: [LaneRow], reading: Bool) -> [LaneRow] {
    var out = new
    if reading, let first = new.first, let i = rows.firstIndex(where: { $0.id == first.id }), i > 0 { out = rows[..<i] + new }
    rows = out
    return out
  }
}

private struct ToNewest: View {
  let count: Int, action: () -> Void
  var body: some View {
    Button(action: action) { Icon("arrow.down", 17, T.text, .semibold).frame(width: 44, height: 44) }
      .buttonStyle(.plain).glassEffect(.regular.interactive(), in: .circle)
      .overlay(alignment: .topTrailing) { if count > 0 { CountChip(count: count).offset(x: 4, y: -6).allowsHitTesting(false) } }
      .mark(.newest).accessibilityLabel(count > 0 ? L("ข้อความใหม่ \(count) ไปล่าสุด", "\(count) new, go to the newest") : L("ไปข้อความล่าสุด", "Go to the newest message"))
  }
}

/// files over the chat: the whole of it takes them
private struct DropCover: View {
  let tint: RGB
  var body: some View {
    ZStack {
      T.page.opacity(0.7)
      tint.color.opacity(0.14)
      RoundedRectangle(cornerRadius: R.card, style: .continuous).strokeBorder(tint.color, style: StrokeStyle(lineWidth: 2, dash: [7, 5])).padding(8)
      Label { Txt(L("วางไฟล์ที่นี่", "Drop files here"), .title, T.text) } icon: { Icon("paperclip", 17, T.text) }.padding(.horizontal, 18).padding(.vertical, 12).card()
    }.allowsHitTesting(false)
  }
}

/// a message as text, to copy only a part of it
private struct PickWords: View {
  let message: Message
  @Environment(\.dismiss) private var dismiss
  /// as it reads in its bubble: without the marks of an answer's markdown, and code as it was written
  private var words: String {
    guard message.author != .me else { return message.text }
    return message.text.components(separatedBy: "```").enumerated().map { i, part in
      // the first word of a block of code is its language
      if i % 2 == 1 { return String(part.drop { $0 != "\n" }.dropFirst()) }
      return part.replacing(#/(?m)^#{1,6} |\*\*|`/#, with: "").replacing(#/\[([^\]]+)\]\((https?:[^)]+)\)/#) { "\($0.1) (\($0.2))" }
    }.joined()
  }
  var body: some View {
    NavigationStack {
      SelectText(words, size: Role.chat.size).background(T.page).ignoresSafeArea(edges: .bottom)
        .navigationTitle(L("เลือกข้อความ", "Select text")).navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Button(L("ปิด", "Close"), systemImage: "xmark") { dismiss() }.mark(.close) }
          ToolbarItem(placement: .primaryAction) { Button(L("คัดลอกทั้งหมด", "Copy all"), systemImage: "doc.on.doc") { Clip.copy(words); dismiss() } }
        }
    }.presentationDetents([.medium, .large])
  }
}
