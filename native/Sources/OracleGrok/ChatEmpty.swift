import OracleCore
import OracleKit
import SwiftUI

/// nothing said yet: who this is, what it does, and three things to start with
struct ChatEmpty: View {
  let nav: Nav, chat: Chat
  var body: some View {
    VStack(spacing: 0) {
      if chat.kind == .group, chat.members.count > 1 { PairFace(members: chat.members, size: 72, ground: T.page) } else { FaceView(chat.face, size: 62) }
      Txt(Say.name(chat), .empty, T.text).multilineTextAlignment(.center).padding(.top, 14)
      if let about { Txt(about, .preview, T.text2).multilineTextAlignment(.center).frame(maxWidth: 340).padding(.top, 4) }
      VStack(spacing: 8) { ForEach(Say.starters(chat), id: \.self) { s in Starter(words: s) { nav.store.say(s, to: chat.id) } } }.padding(.top, 24)
    }.padding(22).frame(maxWidth: .infinity, maxHeight: .infinity)
  }
  private var about: String? {
    switch chat.kind {
    case .group: chat.members.map(\.name).joined(separator: ", ")
    case .topic: chat.parent.flatMap { nav.store.chat($0)?.name }.map { L("เรื่องแยกกับ \($0) ข้อความแรกจะเป็นชื่อเรื่อง", "A separate topic with \($0). Your first message names it.") }
    default: chat.about
    }
  }
}
private struct Starter: View {
  let words: String, run: () -> Void
  @State private var over = false
  var body: some View {
    Button(action: run) {
      Txt(words, .preview, T.text).padding(.horizontal, 16).frame(minHeight: 38).background(over ? T.hover : T.raised, in: .capsule).overlay(Capsule().strokeBorder(T.line, lineWidth: 1)).contentShape(Capsule())
    }.buttonStyle(.plain).hand().onHover { over = $0 }.help(L("ส่งข้อความนี้", "Send this"))
  }
}

/// only after a moment: a chat that opens at once must not flicker
struct ChatLoading: View {
  @State private var shows = false
  var body: some View {
    HStack(spacing: 8) { SpinArc(T.text2).frame(width: 16, height: 16); Txt(L("กำลังเปิดแชท", "Opening the chat"), .row, T.text2) }
      .opacity(shows ? 1 : 0).task { try? await Task.sleep(for: .seconds(0.35)); shows = true }
  }
}

struct ChatLost: View {
  let why: String, again: () -> Void
  var body: some View {
    VStack(spacing: 6) {
      Image(systemName: "exclamationmark.bubble").font(.system(size: 26)).foregroundStyle(T.text2)
      Txt(L("เปิดแชทนี้ไม่ได้", "This chat did not open"), .name, T.text).padding(.top, 6)
      if !why.isEmpty { Txt(why, .row, T.text2).multilineTextAlignment(.center).frame(maxWidth: 360) }
      Button(L("ลองอีกครั้ง", "Try again"), action: again).buttonStyle(Capsuled(kind: .accent)).padding(.top, 10)
    }.padding(22)
  }
}

/// no chat is open: the first start, or the open one is gone
struct NoChat: View {
  let nav: Nav
  @Environment(\.lightsRoom) private var lights
  var body: some View {
    let none = nav.store.recent.isEmpty
    // nobody knows yet whether there are any
    let waits = none && !nav.store.isListed && !nav.store.connection.isOff
    VStack(spacing: 0) {
      HStack { if lights > 0 { Color.clear.frame(width: lights, height: 1); ShowList(nav: nav) }; Spacer() }.padding(.horizontal, 10).frame(height: 52).background { Color.clear.dragsWindow() }
      if waits { HStack(spacing: 8) { SpinArc(T.text2).frame(width: 16, height: 16); Txt(L("กำลังต่อ purrbot", "Connecting to purrbot"), .row, T.text2) }.frame(maxWidth: .infinity, maxHeight: .infinity) }
      else { VStack(spacing: 6) {
        Image(systemName: "bubble.left.and.bubble.right").font(.system(size: 30)).foregroundStyle(T.text2)
        Txt(none ? L("ยังไม่มี oracle", "No oracles yet") : L("เลือกแชทจากรายชื่อ", "Pick a chat from the list"), .empty, T.text).padding(.top, 8)
        Txt(none ? L("โฟลเดอร์ที่คุณใช้ Claude Code จะขึ้นในรายชื่อเอง เมื่อ purrbot เปิดอยู่", "Folders you use Claude Code in show up in the list by themselves while purrbot runs") : L("หรือกด ⌘K เพื่อค้นหา", "Or press ⌘K to search"), .preview, T.text2).multilineTextAlignment(.center).frame(maxWidth: 340)
        if case .offline = nav.store.connection { Button(L("ต่อเซิร์ฟเวอร์อีกครั้ง", "Connect again")) { nav.store.reconnect() }.buttonStyle(Capsuled(kind: .accent)).padding(.top, 12) }
        else if none { Button(L("ดูอีกครั้ง", "Look again")) { Task { await nav.store.refresh() } }.buttonStyle(Capsuled()).padding(.top, 12) }
        else { Button(L("แชทใหม่", "New chat")) { nav.page = .new }.buttonStyle(Capsuled(kind: .accent)).padding(.top, 12) }
      }.padding(22).frame(maxWidth: .infinity, maxHeight: .infinity) }
    }
  }
}
