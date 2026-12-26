import OracleCore
import OracleKit
import SwiftUI

/// the living sidebar: who there is, what each one does now, and what waits for you
struct ChatList: View {
  let nav: Nav
  var width: CGFloat = 280
  /// a column of faces
  var compact = false
  /// the rail had no room: choose the team here
  var teamMenu = false
  /// the search result that Return opens
  @State private var picked = 0
  var body: some View {
    let _ = ListKeeper.shared.compact = compact
    let content = ListOrder.make(nav)
    VStack(spacing: 0) {
      ListTop(nav: nav, compact: compact, teamMenu: teamMenu)
      if !compact { ListSearch(nav: nav, found: content.found ?? [], picked: $picked).padding(.horizontal, 12).padding(.bottom, 8) }
      ScrollView {
        // two stacks: in one, a lazy stack may show a chat's old kind of row again for the same id
        Group {
          if let found = content.found, !compact { LazyVStack(alignment: .leading, spacing: 2) { results(found) }.id("found") }
          else { LazyVStack(alignment: .leading, spacing: 2) { everyone(content) }.id("all") }
        }.padding(.horizontal, 8).padding(.bottom, 14)
      }
      .onHover { ListKeeper.shared.over = $0 }
      .overlay(alignment: .bottom) { LinearGradient(colors: [T.side.opacity(0), T.side], startPoint: .top, endPoint: .bottom).frame(height: 14).allowsHitTesting(false) }
      ListFoot(nav: nav, compact: compact)
    }
  }
  @ViewBuilder private func results(_ found: [Chat]) -> some View {
    if found.isEmpty { Txt(L("ไม่พบ “\(nav.words)”", "Nothing for “\(nav.words)”"), .body, T.text2).padding(.horizontal, 12).padding(.top, 8) }
    ForEach(Array(found.enumerated()), id: \.element.id) { i, c in RowView(nav: nav, chat: c, width: width, found: true, on: i == min(picked, found.count - 1)) }
  }
  @ViewBuilder private func everyone(_ content: ListContent) -> some View {
    ListNeeds(nav: nav, compact: compact)
    if compact {
      ForEach(content.pinned) { RowIcon(nav: nav, chat: $0) }
    } else if !content.pinned.isEmpty {
      // a tile has no room for a question: while one asks, it also stands here with its button
      ForEach(content.pinned.filter(\.needsYou)) { RowView(nav: nav, chat: $0, width: width) }
      TileGrid(nav: nav, chats: content.pinned).padding(.top, 6)
      ForEach(content.pinnedTopics) { TopicRow(nav: nav, chat: $0, face: true) }
    }
    ForEach(content.sections) { s in
      ListHeading(nav: nav, section: s, compact: compact)
      if !s.folded {
        ForEach(s.entries) { e in
          if compact { RowIcon(nav: nav, chat: e.chat) }
          else if s.kind == .fleet { FleetRow(nav: nav, chat: e.chat) }
          else {
            RowView(nav: nav, chat: e.chat, width: width, topics: e.topics.count, open: e.open, on: nav.page == .chat && nav.chat == e.id)
            if e.open { ForEach(e.topics) { TopicRow(nav: nav, chat: $0) } }
          }
        }
      }
    }
    if content.isEmpty, nav.store.connection.isOnline, nav.store.isListed {
      Txt(L("ยังไม่มี oracle", "No oracles yet"), .body, T.text2).padding(12)
    }
  }
}

/// a section's name. A click closes or opens it; closed, it still says how many are inside and whether one waits.
private struct ListHeading: View {
  let nav: Nav, section: ListSection, compact: Bool
  var body: some View {
    let needs = section.folded ? section.entries.filter { $0.chat.needsYou || $0.topics.contains(where: \.needsYou) }.count : 0
    let words = "\(section.title) (\(section.entries.count))"
    Button { if !section.fixed { nav.fold(section.id, count: section.kind == .oracles ? 0 : section.entries.count) } } label: {
      HStack(spacing: 6) {
        if compact { Chevron(open: !section.folded).frame(maxWidth: .infinity) }
        else {
          Txt(section.title, .body, T.text2).lineLimit(1)
          if !section.fixed { Chevron(open: !section.folded) }
          Spacer(minLength: 4)
          if needs > 0 { Txt(L("รอคุณ \(needs)", "\(needs) waiting"), .time, T.needs) }
          else if section.folded || section.fixed { Text("\(section.entries.count)").font(Role.small.font).monospacedDigit().foregroundStyle(T.text3) }
        }
      }.padding(.leading, compact ? 0 : 12).padding(.trailing, compact ? 0 : 10).frame(minHeight: 30).contentShape(Rectangle())
    }
    .buttonStyle(.plain).hand().allowsHitTesting(!section.fixed).help(words).accessibilityLabel(words).padding(.top, 8)
    .contextMenu {
      if section.kind == .team, !section.fixed { Button(L("ดูเฉพาะทีมนี้", "Show only this team")) { nav.team = String(section.id.dropFirst(5)) } }
      if section.fixed { Button(L("ดูทุกทีม", "Show all teams")) { nav.team = nil } }
      if section.kind == .groups { Button(L("กลุ่มใหม่…", "New group…")) { nav.sheet = .newGroup } }
    }
  }
}
