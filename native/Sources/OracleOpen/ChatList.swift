import OracleCore
import OracleKit
import SwiftUI

/// everyone one can talk to: who waits, the pinned faces, teams, oracles, groups, and what runs on this Mac.
/// Under 88 pt it shows faces only.
struct ChatList: View {
  let nav: Nav, width: CGFloat, hasRail: Bool
  @State private var chosen = 0
  private var model: ListModel { .shared }
  private var compact: Bool { width < 120 }

  var body: some View {
    let sections = model.sections(nav)
    VStack(spacing: 0) {
      ListHeader(nav: nav, compact: compact, hasRail: hasRail)
      ScrollViewReader { reader in
        ScrollView {
          LazyVStack(spacing: 2, pinnedViews: .sectionHeaders) {
            if nav.store.chats.isEmpty { ListEmpty(nav: nav, compact: compact) }
            ForEach(sections) { s in
              Section {
                if s.kind == .pins { pins(s) } else { ForEach(s.rows) { row($0, s) } }
                if s.kind == .needs { Rectangle().fill(T.strongLine).frame(height: 1).padding(.horizontal, 8).padding(.vertical, 6) }
              } header: { if s.kind != .plain, s.kind != .pins { ListSectionHeader(nav: nav, section: s, compact: compact) } }
            }
            if !sections.isEmpty, sections.allSatisfy({ $0.rows.isEmpty && $0.kind != .folder }), !nav.store.chats.isEmpty { ListNothing(nav: nav) }
          }
          .padding(.horizontal, 6).padding(.bottom, 4).thinScrollers()
        }
        // a row scrolled into view by a key stops above the fade
        .safeAreaPadding(.bottom, 20)
        // not on the first one: at the start the requests at the top matter more
        .onChange(of: nav.chat) { old, now in if old != nil, let now { reader.scrollTo(now) } }
        .onChange(of: chosen) { let r = found(sections); if r.indices.contains(chosen) { reader.scrollTo(r[chosen].id) } }
      }
      .overlay(alignment: .bottom) { LinearGradient(colors: [T.side.opacity(0), T.side], startPoint: .top, endPoint: .bottom).frame(height: 18).allowsHitTesting(false) }
      ListFooter(nav: nav, compact: compact) { key($0, sections) }
    }
    .onContinuousHover { if case .active = $0 { model.pointer(true) } else { model.pointer(false) } }
    .onChange(of: compact, initial: true) { model.compact = compact }
    .onChange(of: nav.words) { chosen = 0 }
  }

  @ViewBuilder private func pins(_ s: ListSection) -> some View {
    let tiles = s.rows.filter { $0.shape == .tile }, across = min(tiles.count, width >= 336 ? 4 : 3)
    let topics = s.rows.filter { $0.shape != .tile }
    if compact {
      // one face per line: each oracle's topics can stand right under it
      ForEach(tiles) { t in
        PinTile(nav: nav, chat: t.chat, small: true).id(t.id)
        ForEach(topics.filter { $0.chat.parent == t.chat.id || $0.chat.id == t.chat.id }) { row($0, s) }
      }
    } else {
      LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 60, maximum: 92), spacing: 4), count: max(1, across)), spacing: 4) { ForEach(tiles) { PinTile(nav: nav, chat: $0.chat).id($0.id) } }.padding(.vertical, 4)
      ForEach(topics) { row($0, s) }
    }
  }

  @ViewBuilder private func row(_ r: ListRow, _ s: ListSection) -> some View {
    Group {
      switch r.shape {
      case .topic(let marker): TopicRow(nav: nav, chat: r.chat, marker: marker, compact: compact)
      case .more(let n, let open): MoreTopics(open: open, count: n, compact: compact) { nav.fold("topics:" + r.chat.id, count: 9) }
      case .chat, .needs, .fleet, .tile:
        if compact { PinTile(nav: nav, chat: r.chat, small: true) }
        else if r.shape == .fleet { FleetRow(nav: nav, chat: r.chat) }
        else if r.shape == .needs { ChatRow(nav: nav, chat: r.chat, answers: true) }
        else { ChatRow(nav: nav, chat: r.chat, tap: s.kind == .found ? { open(r.chat) } : nil) }
      }
    }
    // the row that Return would open while searching
    .overlay { if s.kind == .found, nav.words.isEmpty == false, found([s]).firstIndex(where: { $0.id == r.id }) == chosen { RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(T.accent, lineWidth: 1.5).allowsHitTesting(false) } }
    .id(r.id)
  }

  // ── searching with the keys ──
  private func found(_ s: [ListSection]) -> [ListRow] { s.first { $0.kind == .found }?.rows ?? [] }
  private func open(_ c: Chat) {
    let topic = ListModel.isNewTopic(nav.words)
    nav.words = ""
    if topic { nav.newTopic(with: c.id) } else { nav.go(c.id) }
  }
  private func key(_ k: KeyField.Key, _ sections: [ListSection]) -> Bool {
    let r = found(sections)
    switch k {
    case .up: if !r.isEmpty { chosen = (chosen + r.count - 1) % r.count } 
    case .down: if !r.isEmpty { chosen = (chosen + 1) % r.count } 
    case .take: if r.indices.contains(chosen) { open(r[chosen].chat) } else if nav.words.isEmpty { nav.focus.take() }
    case .escape: if nav.words.isEmpty { nav.escape(); nav.focus.take() } else { nav.words = "" }
    case .backspaceOnEmpty: return false
    }
    return true
  }
}
