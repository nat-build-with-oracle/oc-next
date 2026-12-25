import OracleCore
import OracleKit
import SwiftUI

/// the pinned ones: big faces, always in the same place
struct TileGrid: View {
  let nav: Nav, chats: [Chat]
  var body: some View {
    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 4) { ForEach(chats) { Tile(nav: nav, chat: $0) } }
  }
}

private struct Tile: View {
  let nav: Nav, chat: Chat
  /// its topics have no row while it is closed, so the tile speaks for them
  private var news: Int { (chat.unread ? max(1, chat.news) : 0) + (nav.chat == chat.id ? 0 : nav.store.topics(of: chat.id).filter { $0.unread && !$0.pinned && nav.chat != $0.id }.count) }
  var body: some View {
    let on = nav.page == .chat && nav.chat == chat.id, line = nav.line(chat)
    let words = [Say.name(chat), line.text].filter { !$0.isEmpty }.joined(separator: "\n")
    Hover(chat.id) { over in
      Button { nav.go(chat.id) } label: {
        VStack(spacing: 0) {
          RowFace(chat: chat, size: 44, ground: on ? T.raised : T.side).padding(.bottom, 5)
            .overlay(alignment: .topTrailing) { if news > 0 { CountBadge(news, ground: chat.muted ? T.ink(0.14) : T.accentText, ink: chat.muted ? T.text : T.onPrimary).offset(x: 6, y: -4) } }
          Txt(Say.name(chat), .small.weight(news > 0 ? .semibold : .medium), T.text).lineLimit(1)
          state(on).frame(minHeight: 16)
        }.padding(.horizontal, 5).padding(.top, 8).padding(.bottom, 4).frame(maxWidth: .infinity, minHeight: 92)
      }.buttonStyle(RowStyle(on: on, over: over)).help(words).accessibilityLabel(words.replacingOccurrences(of: "\n", with: ", ")).accessibilityAddTraits(on ? .isSelected : [])
      .contextMenu { RowMenu(nav: nav, chat: chat) }
    }
  }
  /// one short word or time: enough to know whether to click
  @ViewBuilder private func state(_ on: Bool) -> some View {
    if chat.needsYou { Txt(L("รอคุณตอบ", "Waiting"), .tiny.weight(.medium), RowInk.needs).lineLimit(1) }
    else if case .working(_, let since) = chat.state { RunningClock(since: since).font(Role.tiny.font).foregroundStyle(T.text2) }
    else if chat.state == .failed { Txt(L("ตอบไม่ได้", "No answer"), .tiny.weight(.medium), RowInk.danger).lineLimit(1) }
    else if chat.draft != nil { Txt(L("ร่างไว้", "Draft"), .tiny, T.accentText).lineLimit(1) }
    else { Txt(Say.time(chat.at), .tiny, on ? T.text2 : T.text3).lineLimit(1) }
  }
}
