import OracleCore
import OracleKit
import SwiftUI

/// a topic, under its oracle
struct TopicRow: View {
  let chat: Chat, nav: Nav
  var body: some View {
    let here = nav.chat == chat.id && nav.page == .chat
    Hover(chat.id) { over in
      Button { nav.go(chat.id) } label: {
        HStack(spacing: 10) {
          ZStack {
            if case .working = chat.state { PulseDots(T.working, size: 8, count: 1) }
            else if chat.state == .failed { Circle().fill(T.danger).frame(width: 7, height: 7) }
            else { Image(systemName: "bubble.left").font(.system(size: 11)).foregroundStyle(T.text2) }
          }.frame(width: 42)
          Txt(Say.name(chat), .preview.weight(chat.unread ? .semibold : .regular), chat.unread || here ? T.text : T.text2).lineLimit(1)
          if chat.muted { Image(systemName: "bell.slash").font(.system(size: 10)).foregroundStyle(T.text2) }
          Spacer(minLength: 2)
          if chat.draft != nil { Image(systemName: "pencil").font(.system(size: 11)).foregroundStyle(T.text2).help(L("มีร่าง", "Has a draft")) }
          if case .working(_, let since) = chat.state, !over { RunningClock(since: since).font(Role.small.font).foregroundStyle(T.text2) }
          else if chat.unread, !over { Badge(count: chat.news) }
          else { Txt(Say.time(chat.at), .small, T.text2).monospacedDigit().fixedSize().opacity(over ? 0 : 1) }
        }
        .padding(.leading, 16).padding(.trailing, 12).frame(minHeight: 34)
        .background(here ? T.selected : over ? T.hover : .clear, in: .rect(cornerRadius: 10, style: .continuous)).contentShape(Rectangle())
      }
      .buttonStyle(.plain).hand().accessibilityLabel(L("เรื่อง \(Say.name(chat))", "Topic \(Say.name(chat))") + (chat.unread ? L(", ใหม่ \(chat.news)", ", \(chat.news) new") : "")).accessibilityAddTraits(here ? .isSelected : [])
      .overlay(alignment: .trailing) { if over { IconMenu(symbol: "ellipsis", words: L("เมนู", "Menu"), size: 24) { RowMenu(chat: chat, nav: nav) }.padding(.trailing, 9) } }
      .contextMenu { RowMenu(chat: chat, nav: nav) }
    }
  }
}

/// a session that runs on this Mac and is nobody's chat
struct SessionRow: View {
  let chat: Chat, nav: Nav, picked: Bool
  var body: some View {
    let here = nav.chat == chat.id && nav.page == .chat
    Hover(chat.id) { over in
      let ground = here ? T.selected : over || picked ? T.hover : T.side
      Button { nav.words = ""; nav.go(chat.id) } label: {
        HStack(spacing: 10) {
          RowFace(chat: chat, ground: ground, size: 24).frame(width: 42)
          VStack(alignment: .leading, spacing: 0) {
            Txt(Say.name(chat), .preview, T.text).lineLimit(1)
            if let p = chat.place { Txt(p.folder, .small, T.text2).lineLimit(1).truncationMode(.middle) }
          }
          Spacer(minLength: 2)
          if case .working(_, let since) = chat.state { RunningClock(since: since).font(Role.small.font).foregroundStyle(T.text2) }
        }
        .padding(.leading, 16).padding(.trailing, 12).padding(.vertical, 3).frame(minHeight: 44).background(ground, in: .rect(cornerRadius: 10, style: .continuous)).contentShape(Rectangle())
      }
      .buttonStyle(.plain).hand().accessibilityLabel("\(Say.name(chat)), \(Say.state(chat))").accessibilityAddTraits(here ? .isSelected : [])
      .contextMenu { RowMenu(chat: chat, nav: nav) }
    }
  }
}
