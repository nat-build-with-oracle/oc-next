import OracleCore
import OracleKit
import SwiftUI

/// one conversation: header, messages in a lane of at most 720, and one text field. Nothing else.
struct ChatView: View {
  let nav: Nav
  @State private var dropping = false
  var body: some View {
    if let c = nav.conversation, let chat = nav.current {
      VStack(spacing: 0) {
        ChatHeader(nav: nav, chat: chat)
        if nav.find != nil { FindBar(nav: nav) }
        middle(c, chat).frame(maxWidth: .infinity, maxHeight: .infinity)
          .overlay(alignment: .bottom) { ChatJump(nav: nav, c: c, chat: chat).padding(.bottom, 8) }
        Composer(nav: nav, c: c, chat: chat).lane().padding(.top, 8).padding(.bottom, 20)
      }
      .overlay {
        if dropping {
          RoundedRectangle(cornerRadius: 16, style: .continuous).fill(T.page.opacity(0.85)).overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(T.accent, style: StrokeStyle(lineWidth: 2, dash: [7, 5])))
            .overlay { Label(L("วางเพื่อแนบ", "Drop to attach"), systemImage: "paperclip").font(Role.name.font).foregroundStyle(T.text) }
            .padding(10).allowsHitTesting(false)
        }
      }
      .takesFiles(over: $dropping) { nav.store.attach($0, to: c.id); nav.focus.take() }
      // the store marks an answer read a moment before the list knows it, so the open chat would keep its badge
      .onChange(of: chat.last?.id, initial: true) { if nav.store.isFront, nav.store.open == c.id { nav.store.markRead(c.id) } }
      // the core draws the list before it knows that a group's round is over, so the group would seem to answer for ever
      .onChange(of: c.turn == nil) { _, ended in if ended, chat.kind == .group { Task { await nav.store.refresh() } } }
      .id(c.id)
    } else { NoChat(nav: nav) }
  }

  @ViewBuilder private func middle(_ c: Conversation, _ chat: Chat) -> some View {
    switch c.phase {
    case .loading: ChatLoading()
    case .failed(let why): ChatLost(why: why) { Task { await nav.store.sync(c.id) } }
    case .ready:
      if c.isEmpty && chat.asks.isEmpty { ChatEmpty(nav: nav, chat: chat) } else { ChatLane(nav: nav, c: c, chat: chat) }
    }
  }
}

extension View {
  /// the chat's column: at most 720 wide, in the middle, 22 from the edges
  func lane(_ side: Alignment = .center) -> some View { frame(maxWidth: 720, alignment: side).padding(.horizontal, 22).frame(maxWidth: .infinity) }
}

/// everything that scrolls
struct ChatLane: View {
  let nav: Nav, c: Conversation, chat: Chat
  /// counts up when the end has to be brought back
  @State private var toEnd = 0
  var body: some View {
    ChatScroll(nav.scroller, hasOlder: c.hasOlder, loadOlder: { nav.store.loadOlder(c.id) }) {
      if c.hasOlder { SpinArc(T.text2).frame(width: 16, height: 16).frame(height: 44).accessibilityLabel(L("กำลังโหลดข้อความเก่า", "Loading older messages")) } else { Color.clear.frame(height: 8) }
      Color.clear.frame(height: 0).background(KeepsThin(toEnd: toEnd).frame(width: 0, height: 0))
      ChatDone(nav: nav, c: c, chat: chat)
      ChatLive(nav: nav, c: c, chat: chat)
      ForEach(chat.asks) { AskCard(ask: $0, chat: chat, nav: nav).frame(maxWidth: 560, alignment: .leading).lane(.leading).padding(.top, 14).id($0.id) }
      Color.clear.frame(height: 8)
    }
    // files, a quote or waiting messages make the text field taller at once: whoever read the end still reads the end
    .onChange(of: [c.files.count, c.quote == nil ? 0 : 1, c.queue.count, c.problem == nil ? 0 : 1, nav.store.connection.isOnline ? 0 : 1]) {
      guard nav.scroller.atBottom || nav.scroller.below < 50 else { return }
      toEnd += 1
    }
    // the same when the window or a pane changes its size
    .onGeometryChange(for: CGSize.self) { $0.size } action: { _, _ in if nav.scroller.atBottom || nav.scroller.below < 50 { toEnd += 1 } }
  }
}

/// the finished messages. Apart from the live answer, so they are not looked at again with every word of it.
private struct ChatDone: View {
  let nav: Nav, c: Conversation, chat: Chat
  var body: some View {
    let find = nav.find?.trimmingCharacters(in: .whitespaces) ?? "", hits = find.isEmpty ? [] : nav.hits
    let hit = hits.isEmpty ? nil : hits[hits.count - 1 - min(nav.hit, hits.count - 1)]
    ForEach(c.rows) { r in ChatMessage(row: r, chat: chat, nav: nav, find: find, isHit: hit == r.id).message(r.id) }
      // the steps one opened while it worked stay open when the answer is done
      .onChange(of: c.turn?.id) { old, new in if new == nil, let old, nav.openSteps.contains(old), let last = c.messages.last?.id { nav.openSteps.insert(last) } }
  }
}
