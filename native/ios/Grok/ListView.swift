import OracleCore
import OracleKit
import SwiftUI

/// every chat, who waits first. Search and a new chat stand at the bottom, where a thumb is.
struct ListView: View {
  @Bindable var nav: Nav
  @State private var searches = false
  /// rows go past the title: a large one, which belongs to the page, is gone by then
  @State private var isUnder = false
  /// rows move to their new places before one's eyes. Not in the first moments after one opens the app or comes back to it:
  /// there everything that happened meanwhile arrives at once, and the whole list would fly about
  @State private var isSettled = false
  @Environment(\.scenePhase) private var phase
  @Environment(\.dynamicTypeSize) private var reader
  private var store: OracleStore { nav.store }
  var body: some View {
    let ground = nav.isSplit ? T.side : T.page
    Group {
      if !nav.words.trimmingCharacters(in: .whitespaces).isEmpty { ListFound(nav: nav) { searches = false; nav.words = "" } }
      else if !ListPlan.isEmpty(store) { rows }
      // beside the chat it is said there, and only once
      else if nav.isSplit { Color.clear }
      else { ScrollView { Nobody(store: store).containerRelativeFrame([.horizontal, .vertical]) }.refreshable { await store.refresh() } }
    }
    // rows fade out before the title and before the bar, as the words of a chat do: nothing lies half under a button
    .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 1 } action: { isUnder = $1 }
    .head(shown: isUnder).foot()
    .mark(.list).background(ground.ignoresSafeArea()).environment(\.ground, ground)
    .overlay(alignment: .bottom) { if let c = Hidden.shared.chat { undo(c) } }
    .navigationTitle(L("Oracle", "Oracles")).background(BackWord(nav: nav))
    // under the title, also on an open iPhone Duo, which would hide it until one pulls; in one column the bar at the bottom takes it
    .searchable(text: $nav.words, isPresented: $searches, placement: .navigationBarDrawer(displayMode: .always), prompt: nav.isSplit || reader.isAccessibilitySize ? L("ค้นหา", "Search") : L("ค้นหาแชท หรือสั่งงาน", "Search chats or commands"))
    .toolbar {
      ToolbarItemGroup(placement: .primaryAction) {
        // amber when something waits, as everywhere
        Button(L("รอคุณตอบ", "Waiting for you"), systemImage: store.needsYou.isEmpty ? "bell" : "bell.badge") { nav.toggle(.needs) }.tint(store.needsYou.isEmpty ? T.text : T.needsSign).mark(.needs).accessibilityValue(store.needsYou.isEmpty ? "" : "\(store.needsYou.count)")
        // beside the chat one writes while the list is there, and the keyboard lies over its foot: a new chat is begun from the top
        if nav.isSplit { newChat } else { tasks; settings }
      }
      if nav.isSplit { ToolbarItem(placement: .bottomBar) { settings } } else { DefaultToolbarItem(kind: .search, placement: .bottomBar) }
      ToolbarSpacer(.flexible, placement: .bottomBar)
      ToolbarItem(placement: .bottomBar) { if nav.isSplit { tasks } else { newChat } }
    }
    .tint(T.text)
  }

  private var newChat: some View { Button(L("แชทใหม่", "New chat"), systemImage: "square.and.pencil") { nav.page = .new }.mark(.newChat) }
  private var tasks: some View { Button(L("งาน", "Tasks"), systemImage: "checklist") { nav.page = .tasks }.mark(.tasks) }
  private var settings: some View { Button(L("ตั้งค่า", "Settings"), systemImage: "gearshape") { nav.page = .settings }.mark(.settings) }

  private var rows: some View {
    let lines = ListPlan.lines(nav)
    return List {
      // beside an open chat it is said there, over the text field, and only once
      if let t = LineTrouble.now(store), !nav.isSplit || nav.chat == nil { TroubleRow(trouble: t).padding(.vertical, 8).padding(.horizontal, T.rowEdge).asRow() }
      ForEach(lines) { l in
        switch l {
        case .word(let p, let folded): PartWord(part: p, folded: folded, nav: nav).asRow()
        case .chat(let c, let kind): RowView(chat: c, place: kind, nav: nav).asRow().rowSwipes(c, nav)
        case .topic(let c): TopicRow(chat: c, nav: nav).asRow().rowSwipes(c, nav)
        case .topics(let oracle, let n, let open): MoreTopics(count: n, open: open) { withAnimation { nav.fold("topics:\(oracle)", count: .max) } }.asRow()
        case .session(let c): SessionRow(chat: c, nav: nav).asRow()
        }
      }
    }
    .listStyle(.plain).scrollContentBackground(.hidden).environment(\.defaultMinListRowHeight, 1)
    .refreshable { await store.refresh() }
    // a row moves as a whole; its words are simply the new ones
    .contentTransition(.identity).animation(isSettled && !Motion.isLess ? .default : nil, value: lines.map(\.id))
    .task(id: phase) { isSettled = false; try? await Task.sleep(for: .seconds(2)); isSettled = phase == .active && !Task.isCancelled }
  }

  private func undo(_ c: Chat) -> some View {
    HStack(spacing: 8) {
      Txt(L("ซ่อน “\(Say.name(c))” แล้ว", "“\(Say.name(c))” is hidden"), .preview, T.text).few()
      Spacer(minLength: 4)
      Button(L("เลิกทำ", "Undo")) { Hidden.shared.undo(nav) }.buttonStyle(Capsuled())
    }
    .padding(.leading, 18).padding(.trailing, 8).padding(.vertical, 4).background(T.raised, in: .rect(cornerRadius: 27, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 27, style: .continuous).strokeBorder(T.line)).padding(.horizontal, 16).padding(.bottom, 8)
    .transition(.move(edge: .bottom).combined(with: .opacity))
  }
}

extension View {
  /// a line of the list draws its own ground and its own margins
  func asRow() -> some View { listRowInsets(EdgeInsets()).listRowSeparator(.hidden).listRowBackground(Color.clear) }
}

/// the word over a part. Teams and the running sessions open and close with it
struct PartWord: View {
  let part: ListPart, folded: Bool, nav: Nav
  var body: some View {
    Group {
      if part.folds {
        Button { withAnimation { nav.fold(part.id, count: part.chats.count) } } label: { words.frame(minHeight: 44) }.buttonStyle(RowPress())
          .accessibilityLabel("\(part.title), \(part.chats.count)").accessibilityValue(folded ? L("ปิดอยู่", "closed") : L("เปิดอยู่", "open"))
      } else { words.padding(.bottom, 2) }
    }.padding(.top, part.kind == .needs ? 4 : 14)
  }
  private var words: some View {
    let busy = folded ? part.chats.filter(\.state.isWorking).count : 0, news = folded ? part.chats.filter { !$0.muted }.reduce(0) { $0 + $1.news } : 0
    return HStack(spacing: 8) {
      SectionWord(part.title, count: part.folds ? part.chats.count : 0)
      if part.folds { Chevron(open: !folded) }
      Spacer(minLength: 8)
      if busy > 0 { Txt(L("\(busy) กำลังทำ", "\(busy) working"), .small, T.text2).lineLimit(1) }
      if news > 0 { Badge(count: news) }
    }.padding(.horizontal, T.rowEdge)
  }
}

/// something is broken, and one button helps: the line to purrbot, on top of the list and over the text field, where it is seen
/// before anything is written; or iOS lets no notices through, in the settings
struct TroubleRow: View {
  let trouble: LineTrouble
  var body: some View { Told(symbol: trouble.symbol, words: trouble.words, color: T.text) { Button(trouble.button, action: trouble.run).buttonStyle(Capsuled()) } }
}

/// nobody to write to, and why: no way to purrbot, still connecting, or a computer without oracles
struct Nobody: View {
  let store: OracleStore
  var body: some View {
    if let t = LineTrouble.now(store) {
      VStack(spacing: 4) { Sign(t.symbol, 30, T.text2, weight: .light); Blank(t.words, "") { Button(t.button, action: t.run).buttonStyle(Capsuled(kind: .main, large: true)) } }
    } else if !store.isListed {
      VStack(spacing: 12) { SpinArc(T.text2, width: 2).frame(width: 22, height: 22); Txt(L("กำลังเชื่อมต่อ", "Connecting"), .preview, T.text2) }
    } else {
      Blank(L("ยังไม่มี oracle", "No oracles yet"), L("โฟลเดอร์ที่คุณใช้ Claude Code จะขึ้นที่นี่เอง เมื่อ purrbot บนคอมเปิดอยู่", "Folders you use Claude Code in show up here by themselves while purrbot runs on your computer")) {
        Button(L("ดูอีกครั้ง", "Look again")) { Task { await store.refresh() } }.buttonStyle(Capsuled(large: true))
      }
    }
  }
}
