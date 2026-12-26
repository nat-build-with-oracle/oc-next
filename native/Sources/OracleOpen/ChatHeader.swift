import OracleCore
import OracleKit
import SwiftUI

/// who this is and how it is, and what one can do with the chat. The empty part drags the window
struct ChatHeader: View {
  let nav: Nav, chat: Chat, c: Conversation, lead: CGFloat, alone: Bool
  @State private var over = false
  var body: some View {
    HStack(spacing: 2) {
      if nav.listHidden, !alone { IconButton(symbol: "sidebar.left", words: L("แสดงรายชื่อ  ⌃⌘S", "Show the list  ⌃⌘S")) { nav.listHidden = false } }
      Button { nav.toggle(.details) } label: {
        HStack(spacing: 8) {
          ChatFace(chat: chat, size: 26)
          VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
              Txt(Say.name(chat), .header, T.text).lineLimit(1)
              if chat.muted { Image(systemName: "bell.slash").font(.system(size: 10)).foregroundStyle(T.text3) }
            }
            state
          }
        }.padding(.leading, 5).padding(.trailing, 12).frame(height: 34).background(over ? T.hover : .clear, in: .rect(cornerRadius: 12, style: .continuous)).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().onHover { over = $0 }.help(L("รายละเอียด  ⌘I", "Details  ⌘I")).accessibilityLabel(L("รายละเอียดของ ", "Details of ") + Say.name(chat))
      Spacer(minLength: 0)
      IconButton(symbol: "magnifyingglass", words: L("ค้นในแชทนี้  ⌘F", "Find in this chat  ⌘F"), on: nav.find != nil) { nav.find = nav.find == nil ? "" : nil }
      if chat.kind == .oracle || chat.kind == .topic { IconButton(symbol: "plus.bubble", words: L("เรื่องใหม่  ⌘T", "New topic  ⌘T")) { nav.newTopic() } }
      IconButton(symbol: "sidebar.right", words: L("รายละเอียด  ⌘I", "Details  ⌘I"), on: nav.panel == .details) { nav.toggle(.details) }
      RowMore(nav: nav, chat: chat, size: 28)
    }
    .padding(.leading, max(8, lead)).padding(.trailing, 8).frame(height: 38).background(Color.clear.dragsWindow())
  }
  /// one line: what it does now, else whose topic it is and whether it sleeps
  @ViewBuilder private var state: some View {
    if case .working(let d, let since) = chat.state {
      HStack(spacing: 4) { Txt(c.turn?.name.map { L("\($0) กำลังตอบ", "\($0) is answering") } ?? Say.doing(d), .headerSub, T.text3).lineLimit(1); if RunningClock.knows(since) { HStack(spacing: 4) { Text("·"); RunningClock(since: since) }.font(Role.headerSub.font).foregroundStyle(T.text3).fixedSize() } }
    } else {
      let who = chat.kind == .topic || chat.kind == .group || chat.kind == .session ? RowWords.about(chat, nav.store) : ""
      let how = (chat.kind == .group || chat.kind == .topic && chat.session == nil) && !chat.needsYou && chat.state != .failed ? "" : Say.state(chat)
      Txt([who, how].filter { !$0.isEmpty }.joined(separator: " · "), .headerSub, chat.needsYou ? T.needsText : chat.state == .failed ? T.dangerText : T.text3).lineLimit(1)
    }
  }
}

/// the oracle's main chat and its topics, side by side. They keep their places while the chat is open
struct ChatTabs: View {
  let nav: Nav, chat: Chat
  @State private var steady = Steady()
  var body: some View {
    let home = chat.parent ?? chat.id
    let topics = steady.order(nav.store.topics(of: home), still: true)
    if !topics.isEmpty, let oracle = nav.store.chat(home) {
      HStack(spacing: 2) {
        ScrollViewReader { reader in
          ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
              Tab(nav: nav, chat: oracle, name: L("หลัก", "Main")).id(home)
              ForEach(topics) { Tab(nav: nav, chat: $0, name: Say.name($0)).id($0.id) }
            }.padding(.horizontal, 12)
          }
          .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
          .onChange(of: nav.chat, initial: true) { if let c = nav.chat { reader.scrollTo(c) } }
        }.fixedSize(horizontal: false, vertical: true)
        IconButton(symbol: "plus", words: L("เรื่องใหม่  ⌘T", "New topic  ⌘T"), size: 26) { nav.newTopic() }.padding(.trailing, 10)
      }.frame(height: 32)
    }
  }
}
private struct Tab: View {
  let nav: Nav, chat: Chat, name: String
  var body: some View {
    let on = nav.chat == chat.id, topic = chat.kind == .topic
    Hover { over in
      Button { nav.go(chat.id) } label: {
        HStack(spacing: 6) {
          Txt(name, .about.weight(.medium), on || over ? T.text : T.text3).lineLimit(1).frame(maxWidth: 180)
          if !on { TopicMark(chat: chat) }
          if topic, on { Color.clear.frame(width: 14, height: 1) }
        }.fixedSize(horizontal: true, vertical: false).padding(.horizontal, 12).frame(height: 26).background(on ? T.selected : over ? T.hover : .clear, in: .capsule).contentShape(Capsule())
      }.buttonStyle(.plain).hand()
      .overlay(alignment: .trailing) { if topic, on { TabClose { hideChat(nav, chat) } } }
    }
    .contextMenu { RowMenu(nav: nav, chat: chat) }.help(name).accessibilityAddTraits(on ? .isSelected : [])
  }
}
/// takes the open topic off the list; the chat itself stays in purrbot
private struct TabClose: View {
  let action: () -> Void
  @State private var over = false
  var body: some View {
    Button(action: action) { Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(over ? T.text : T.text3).frame(width: 18, height: 18).background(Circle().fill(T.ink(over ? 0.12 : 0))).frame(width: 26, height: 26).contentShape(Rectangle()) }
      .buttonStyle(.plain).hand().onHover { over = $0 }.help(L("ซ่อนเรื่องนี้ แชทยังอยู่", "Hide this topic, the chat is kept")).accessibilityLabel(L("ซ่อนเรื่องนี้", "Hide this topic"))
  }
}
