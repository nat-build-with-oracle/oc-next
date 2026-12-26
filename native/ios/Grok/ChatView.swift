import OracleCore
import OracleKit
import SwiftUI

/// one conversation, set like a page: who it is on top, the words, and one place to type
struct ChatView: View {
  let nav: Nav, id: ChatID
  @State private var dropping = false
  var body: some View {
    if let chat = nav.store.chat(id) {
      let c = nav.store.conversation(id)
      middle(c, chat).frame(maxWidth: .infinity, maxHeight: .infinity).background(T.page.ignoresSafeArea()).mark(.chat)
        .head { ChatNotice(nav: nav, chat: chat) }
        .foot {
          Group { if nav.find != nil { FindBar(nav: nav) } else { Composer(nav: nav, c: c, chat: chat) } }
            // over Send, where the thumb is and the lines of an answer end
            .overlay(alignment: .top) { NewestButton(nav: nav, c: c, chat: chat).padding(.trailing, 17).frame(maxWidth: .infinity, alignment: .trailing).readingWidth(720 + 24).alignmentGuide(.top) { $0[.bottom] + 12 } }
        }
        .overlay { if dropping { DropHere() } }
        .takesFiles(over: $dropping) { nav.store.attach($0, to: id); nav.focus.take() }
        .chatBar(nav, chat)
        // the store marks an answer read a moment before the list knows it, so the open chat would keep its badge
        .onChange(of: chat.last?.id, initial: true) { if nav.store.isFront, nav.store.open == id { nav.store.markRead(id) } }
        // the core draws the list before it knows that a group's round is over, so the group would seem to answer for ever
        .onChange(of: c.turn == nil) { _, ended in if ended, chat.kind == .group { Task { await nav.store.refresh() } } }
    } else { NoChat(nav: nav) }
  }

  @ViewBuilder private func middle(_ c: Conversation, _ chat: Chat) -> some View {
    switch c.phase {
    case .loading: ChatLoading()
    case .failed(let why): ChatLost(why: why) { Task { await nav.store.sync(id) } }
    // over the page and not in its place: when the scroll view only comes with the first message, iOS takes the keyboard away
    case .ready: ChatPage(nav: nav, c: c, chat: chat).overlay { if c.isEmpty && chat.asks.isEmpty { ChatEmpty(nav: nav, chat: chat) } }
    }
  }
}

extension View {
  /// the lane of words: as wide as one likes to read, in the middle of whatever is there
  func lane() -> some View { padding(.horizontal, T.edge).readingWidth(720 + 2 * T.edge) }
}

/// everything that scrolls
private struct ChatPage: View {
  let nav: Nav, c: Conversation, chat: Chat
  var body: some View {
    ChatScroll(nav.scroller, hasOlder: c.hasOlder, loadOlder: { nav.store.loadOlder(c.id) }) {
      if c.hasOlder { SpinArc(T.text2).frame(width: 18, height: 18).frame(height: 56).accessibilityLabel(L("กำลังโหลดข้อความเก่า", "Loading older messages")) }
      ChatDone(nav: nav, c: c, chat: chat)
      LiveRow(nav: nav, c: c, chat: chat)
      ForEach(chat.asks) { AskCard(ask: $0, chat: chat, nav: nav).frame(maxWidth: 560, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading).lane().padding(.top, 28).id($0.id) }
      Color.clear.frame(height: 4)
    }.environment(\.scroller, nav.scroller)
  }
}

/// the finished messages. Apart from the live answer, so they are not looked at again with every word of it
private struct ChatDone: View {
  let nav: Nav, c: Conversation, chat: Chat
  var body: some View {
    let find = nav.find?.trimmingCharacters(in: .whitespaces) ?? "", hits = find.isEmpty ? [] : nav.hits
    let hit = hits.isEmpty ? nil : hits[hits.count - 1 - min(nav.hit, hits.count - 1)]
    // what one can do with an answer goes away with the next message, in the same step
    let last = c.turn == nil && chat.asks.isEmpty ? c.messages.last { $0.author != .note }.flatMap { $0.author == .oracle ? $0.id : nil } : nil
    ForEach(c.rows) { r in MessageRow(row: r, chat: chat, nav: nav, find: find, isHit: hit == r.id, isLast: last == r.id).message(r.id) }
      // the steps one opened while it worked stay open when the answer is done
      .onChange(of: c.turn?.id) { old, new in if new == nil, let old, nav.openSteps.contains(old), let last = c.messages.last?.id { nav.openSteps.insert(last) } }
  }
}

/// files over the chat: where they will go
private struct DropHere: View {
  var body: some View {
    RoundedRectangle(cornerRadius: 27, style: .continuous).fill(T.page.opacity(0.9)).overlay(RoundedRectangle(cornerRadius: 27, style: .continuous).strokeBorder(T.accent, style: StrokeStyle(lineWidth: 2, dash: [8, 6])))
      .overlay { HStack(spacing: 8) { Sign("paperclip", 17, T.text); Txt(L("วางเพื่อแนบ", "Drop to attach"), .name, T.text) } }.padding(12).allowsHitTesting(false)
  }
}
