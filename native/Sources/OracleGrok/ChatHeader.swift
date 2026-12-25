import OracleCore
import OracleKit
import SwiftUI

/// who one talks to and how they are; the empty part moves the window
struct ChatHeader: View {
  let nav: Nav, chat: Chat
  @Environment(\.lightsRoom) private var lights
  @Environment(\.isOwnWindow) private var own
  @State private var over = false
  var body: some View {
    HStack(spacing: 4) {
      if lights > 0 { Color.clear.frame(width: lights, height: 1); if !own { ShowList(nav: nav) } }
      Button { nav.toggle(.details) } label: {
        HStack(spacing: 10) {
          faces
          HStack(spacing: 8) {
            title.layoutPriority(1)
            HeaderState(chat: chat)
          }
        }.padding(.horizontal, 8).frame(minHeight: 38).background(over ? T.hover : .clear, in: .rect(cornerRadius: 10, style: .continuous)).contentShape(Rectangle())
      }.buttonStyle(.plain).hand().onHover { over = $0 }.help(L("รายละเอียด ⌘I", "Details ⌘I"))
      Spacer(minLength: 8)
      IconButton(symbol: "magnifyingglass", words: L("ค้นในแชทนี้ ⌘F", "Find in this chat ⌘F"), on: nav.find != nil) { nav.find = nav.find == nil ? "" : nil }
      IconMenu(symbol: "ellipsis", words: L("เรื่องและคำสั่ง", "Topics and more")) { RowMenu(chat: chat, nav: nav, header: true) }
      IconButton(symbol: "sidebar.right", words: L("รายละเอียด ⌘I", "Details ⌘I"), on: nav.panel == .details) { nav.toggle(.details) }
    }
    .padding(.horizontal, 10).frame(height: 52).background { Color.clear.dragsWindow() }
    .overlay(alignment: .bottom) { Rectangle().fill(T.line).frame(height: 1) }
  }
  @ViewBuilder private var faces: some View {
    if chat.kind == .group {
      HStack(spacing: -7) { ForEach(chat.members.prefix(4)) { FaceView($0.face, size: 22).padding(2).background(T.page, in: .circle) } }
    } else { FaceView(chat.face, size: 26) }
  }
  @ViewBuilder private var title: some View {
    if chat.kind == .topic, let home = chat.parent.flatMap({ nav.store.chat($0) }) {
      HStack(spacing: 5) { Txt(home.name, .name, T.text2).lineLimit(1); Txt("/", .name, T.text3); Txt(Say.name(chat), .name, T.text).lineLimit(1) }
    } else { Txt(Say.name(chat), .name, T.text).lineLimit(1) }
  }
}

private struct HeaderState: View {
  let chat: Chat
  var body: some View {
    HStack(spacing: 5) {
      switch chat.state {
      case .working(_, let since):
        Txt(L("กำลังทำงาน", "Working"), .small, T.text2)
        RunningClock(since: since).font(Role.small.font).foregroundStyle(T.text2)
      case .needsYou: Txt(Say.state(chat), .small, T.needs)
      case .failed: Txt(Say.state(chat), .small, T.danger)
      default: Txt(chat.name.isEmpty ? "" : chat.kind == .group ? L("\(chat.members.count) oracle", "\(chat.members.count) oracles") : Say.state(chat), .small, T.text2)
      }
    }.lineLimit(1)
  }
}
