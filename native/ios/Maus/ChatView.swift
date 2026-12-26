import OracleCore
import OracleKit
import SwiftUI

/// One conversation. The messages run the full height; the name on top and the text field at the bottom float over them.
struct ChatView: View {
  let nav: Nav, id: ChatID
  @State private var size = CGSize(width: 390, height: 800)
  @State private var dropping = false
  @State private var picks: Message?
  @Environment(\.supportsMultipleWindows) private var windows
  private var isNarrow: Bool { Room.of(size.width) == .narrow }
  private var tools: ChatTools.Room {
    if !isNarrow { return .all }
    // beside the list, and in a small window of an iPad, whose own buttons stand in the bar as well, once the hand is there too
    let isTight = nav.isSplit ? size.width < 400 : windows && size.width < 430 && OthersWait.count(nav, besides: id) > 0
    return isTight ? .none : .one
  }
  var body: some View {
    let c = nav.store.conversation(id), chat = nav.store.chat(id)
    Group {
      if let chat { talk(c, chat) }
      // the list is here and this chat is not in it
      else if nav.store.isListed { ChatNone(nav: nav) }
      else { ZStack { if nav.store.isOff { ChatLost(nav: nav, c: c, why: "") } else { ChatWaits() } }.background(T.page) }
    }
    .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
    .overlay { if dropping { DropHere() } }
    .takesFiles(over: $dropping) { nav.store.attach($0, to: id); nav.focus.take() }
    .sheet(item: $picks) { m in SelectSheet(message: m) { picks = nil } }
    .navigationTitle(chat.map(Say.name) ?? "").navigationBarTitleDisplayMode(.inline)
    .toolbar { if let chat { ChatTools(nav: nav, chat: chat, c: c, room: tools) } }
    // a chat opened before its last line was known is read once the line is there
    .onChange(of: chat?.last?.id) { if nav.store.open == id, nav.store.isFront { nav.store.markRead(id) } }
  }

  @ViewBuilder private func talk(_ c: Conversation, _ chat: Chat) -> some View {
    let side: CGFloat = isNarrow ? 12 : 24, column = max(200, min(720, size.width - 2 * side))
    Group {
      if c.phase == .loading, c.messages.isEmpty, c.turn == nil { ChatWaits() }
      else if case .failed(let why) = c.phase, c.messages.isEmpty { ChatLost(nav: nav, c: c, why: why) }
      else if c.isEmpty, chat.asks.isEmpty { ChatEmpty(nav: nav, c: c, chat: chat) }
      // (VoiceOver comes to the button after the messages: read first, it lies over them and cannot be pressed)
      else { lane(c, chat, column).overlay(alignment: .bottom) { Newest(nav: nav, c: c).frame(maxWidth: column, alignment: .trailing).padding(.bottom, 12).accessibilitySortPriority(-1) } }
    }
    .mark(.chat).background(T.page)
    .scrollEdgeEffectStyle(.soft, for: .bottom).scrollEdgeEffectStyle(.softTop, for: .top)
    .safeAreaBar(edge: .bottom, spacing: 0) {
      Group { if nav.find != nil { FindBar(nav: nav, c: c) } else { Composer(nav: nav, c: c, chat: chat, most: size.height * 0.3) } }
        .frame(maxWidth: column + 8).padding(.horizontal, side - 4).padding(.vertical, 8)
    }
  }

  private func lane(_ c: Conversation, _ chat: Chat, _ column: CGFloat) -> some View {
    let rows = c.rows, hits = nav.hits, now = hits.isEmpty ? nil : hits[hits.count - 1 - min(nav.hit, hits.count - 1)], who = LaneChat(chat)
    // what was said before could not be fetched: then this is not the start of the chat, only what was typed since
    var isWhole: Bool { if case .failed = c.phase { return false }; return !c.hasOlder }
    return ChatScroll(nav.scroller, hasOlder: c.hasOlder, loadOlder: { nav.store.loadOlder(id) }) {
      if isWhole { Txt(L("จุดเริ่มต้นของแชท", "The start of this chat"), .small, T.text2).padding(.top, 20) }
      else if c.hasOlder { ProgressView().padding(.vertical, 20).accessibilityLabel(L("กำลังเปิดข้อความเก่า", "Loading older messages")) }
      ForEach(rows) { r in
        MessageRow(nav: nav, row: r, chat: who, width: column, find: nav.find ?? "", isHit: r.id == now) { picks = $0 }.equatable().lane(column).message(r.id)
      }
      if let m = rows.last?.message, let f = m.failure, chat.asks.isEmpty, c.turn == nil { FailureCard(failure: f, at: m.at, chat: chat, nav: nav).padding(.top, 16).lane(column) }
      if let t = c.turn { LiveRow(nav: nav, turn: t, chat: chat, width: column).lane(column) }
      ForEach(chat.asks) { AskCard(ask: $0, chat: chat, nav: nav).padding(.top, 16).lane(column).transition(.opacity.combined(with: .offset(y: 8))) }
      Color.clear.frame(height: 16)
    }
  }
}

extension View {
  /// in the chat's column
  fileprivate func lane(_ column: CGFloat) -> some View { frame(maxWidth: .infinity, alignment: .leading).frame(width: column).frame(maxWidth: .infinity) }
}

/// back to the newest message; says so when something came meanwhile. Not while one searches: that has its own way up and down
private struct Newest: View {
  let nav: Nav, c: Conversation
  @State private var seen: String?
  var body: some View {
    let s = nav.scroller, last = c.messages.last?.id, news = seen != nil && last != seen, away = s.below >= 200 && nav.find == nil
    ZStack {
      if away {
        Button { s.jump() } label: {
          HStack(spacing: 8) { Image(systemName: "arrow.down").font(.system(size: 16, weight: .semibold)); if news { Text(L("ข้อความใหม่", "New message")).font(.subheadline.weight(.semibold)) } }
            .foregroundStyle(news ? T.accentText : T.text).padding(.horizontal, news ? 16 : 0).frame(minWidth: 44, minHeight: 44).contentShape(Capsule())
        }.buttonStyle(.plain).glassEffect(.regular.interactive(), in: .capsule).mark(.newest).accessibilityLabel(news ? L("มีข้อความใหม่ ไปข้อความล่าสุด", "New message, go to the newest") : L("ไปข้อความล่าสุด", "To the newest message"))
          .transition(.opacity.combined(with: .scale(scale: 0.8)))
      }
    }
    .moves(.easeOut(duration: 0.18), away).moves(.easeOut(duration: 0.18), news)
    .onChange(of: s.atBottom, initial: true) { _, now in seen = now ? nil : last }
  }
}

private struct DropHere: View {
  var body: some View {
    RoundedRectangle(cornerRadius: T.corner, style: .continuous).fill(T.page.opacity(0.9)).overlay { RoundedRectangle(cornerRadius: T.corner, style: .continuous).strokeBorder(T.accent, style: StrokeStyle(lineWidth: 2, dash: [8, 6])) }
      .overlay { VStack(spacing: 8) { Image(systemName: "paperclip").font(.system(size: 28, weight: .medium)).foregroundStyle(T.accentText); Txt(L("วางเพื่อแนบ", "Drop to attach"), .name, T.text) } }
      .padding(12).allowsHitTesting(false)
  }
}
