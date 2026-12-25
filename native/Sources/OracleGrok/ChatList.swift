import OracleCore
import OracleKit
import SwiftUI

/// the chats as the list shows them, top to bottom (⌘1…⌘9 and ⌥⌘↑↓ follow it)
@MainActor enum ListOrder { static func ids(_ nav: Nav) -> [ChatID] { ListModel.shared.lines(nav).compactMap { $0.chat?.id } } }

/// the left pane: search, every chat with its state on its face, then tasks and the connection
struct ChatList: View {
  let nav: Nav
  private var model: ListModel { .shared }
  var body: some View {
    VStack(spacing: 0) {
      ListHeader(nav: nav)
      let lines = model.lines(nav)
      if lines.isEmpty { ListEmpty(nav: nav).frame(maxWidth: .infinity, maxHeight: .infinity) } else { rows(lines) }
      if model.hidden != nil { HiddenUndo(nav: nav).padding(.horizontal, 10).padding(.bottom, 8) }
      ListFooter(nav: nav)
    }
    .onChange(of: nav.words) { model.picked = 0 }
  }

  private func rows(_ lines: [ListLine]) -> some View {
    let found = nav.words.isEmpty ? nil : lines.compactMap { $0.chat?.id }
    let picked = found.flatMap { f in f.isEmpty ? nil : f[min(model.picked, f.count - 1)] }
    return ScrollViewReader { reader in
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 4) {
          ForEach(lines) { line in
            switch line {
            case .head(let s, let rows, let folded): ListHead(section: s, rows: rows, folded: folded, nav: nav)
            case .chat(let c, let kind, let topics, let open): ChatRow(chat: c, nav: nav, place: kind, topics: topics, open: open, picked: picked == c.id)
            case .topic(let c): TopicRow(chat: c, nav: nav)
            case .session(let c): SessionRow(chat: c, nav: nav, picked: picked == c.id)
            }
          }
        }
        .padding(.horizontal, 10).padding(.top, 2).padding(.bottom, 12).background(alignment: .top) { KeepsThin().frame(width: 0, height: 0) }
      }
      .onScrollGeometryChange(for: Bool.self) { [n = waiting] g in n > 0 && g.contentOffset.y > CGFloat(n) * 108 - 20 } action: { _, now in model.past = now }
      .onChange(of: model.top) { withAnimation(.easeOut(duration: 0.25)) { reader.scrollTo("head needs", anchor: .top) } }
      // a shortcut can open a chat that is further down
      .onChange(of: nav.chat) { _, id in if let id, !model.over { reader.scrollTo(id) } }
      // answered, it goes to another section: the row of the open chat does not slip out of sight
      .onChange(of: section(of: nav.chat, lines)) { _, now in if now != nil, let id = nav.chat, !model.over { Task { reader.scrollTo(id) } } }
      .onChange(of: picked) { _, id in if let id { reader.scrollTo(id) } }
    }
    .onHover { model.over = $0 }
  }

  /// the title over the open chat's row
  private func section(of id: ChatID?, _ lines: [ListLine]) -> String? {
    var title: String?
    for l in lines { if case .head = l { title = l.id } else if l.chat?.id == id { return title } }
    return nil
  }
  private var waiting: Int { nav.store.needsYou.count }
}

/// a section's title. Teams and the running sessions open and close with it.
struct ListHead: View {
  let section: ListSection, rows: [Chat], folded: Bool, nav: Nav
  @State private var over = false
  var body: some View {
    HStack(spacing: 0) {
      if section.folds {
        Button { nav.fold(section.id, count: rows.count) } label: { words }.buttonStyle(.plain).hand().onHover { over = $0 }
          .help(folded ? L("เปิด \(section.title)", "Open \(section.title)") : L("ปิด \(section.title)", "Close \(section.title)"))
          .accessibilityLabel("\(section.title) \(rows.count)").accessibilityValue(folded ? L("ปิดอยู่", "closed") : L("เปิดอยู่", "open"))
      } else { words }
      if section.kind == .needs { IconButton(symbol: "sidebar.right", words: L("ดูทุกอย่างที่รอคุณ ⇧⌘I", "See all that waits ⇧⌘I"), size: 24, on: nav.panel == .needs) { nav.toggle(.needs) }.padding(.trailing, 6) }
    }.padding(.top, section.kind == .needs ? 2 : 10)
  }
  private var words: some View {
    let news = folded ? rows.filter { !$0.muted }.reduce(0) { $0 + $1.news } : 0, busy = folded ? rows.filter(\.state.isWorking).count : 0
    return HStack(spacing: 6) {
      Txt(section.title, .section, over ? T.text : T.text3).lineLimit(1)
      if section.folds { Txt("\(rows.count)", .section, T.text3).monospacedDigit().layoutPriority(1) }
      Spacer(minLength: 4)
      if busy > 0 { Txt(L("\(busy) กำลังทำ", "\(busy) working"), .small, T.text2).lineLimit(1).layoutPriority(1) }
      if news > 0 { Badge(count: news) }
    }
    .padding(.leading, 16).padding(.trailing, 12).frame(minHeight: 26).contentShape(Rectangle())
    .overlay(alignment: .leading) { if section.folds { Chevron(open: !folded).frame(width: 14) } }
    .accessibilityElement(children: section.folds ? .ignore : .combine)
  }
}
