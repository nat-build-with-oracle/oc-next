import OracleCore
import OracleKit
import SwiftUI

/// nothing said yet: who this is, what it does, and something to start with
struct ChatEmpty: View {
  let nav: Nav, chat: Chat
  var body: some View {
    VStack(spacing: 0) {
      ChatFace(chat: chat, size: 72).padding(.bottom, 14)
      Txt(chat.kind == .topic && chat.name.isEmpty ? L("เรื่องใหม่กับ \(nav.store.chat(chat.parent ?? "")?.name ?? "")", "New topic with \(nav.store.chat(chat.parent ?? "")?.name ?? "")") : Say.name(chat), .empty, T.text).multilineTextAlignment(.center)
      Txt(chat.kind == .topic ? L("แยกจากแชทหลัก ชื่อจะมาจากข้อความแรก", "Separate from the main chat. The first message names it") : RowWords.about(chat, nav.store), .preview, T.text3).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
      VStack(spacing: 6) { ForEach(Say.starters(chat), id: \.self) { s in Button(s) { nav.store.say(s, to: chat.id); nav.focus.take() }.buttonStyle(StarterStyle()) } }.padding(.top, 20)
    }.padding(.horizontal, 24)
  }
}
private struct StarterStyle: ButtonStyle {
  func makeBody(configuration c: Configuration) -> some View { Drawn(label: c.label, pressed: c.isPressed) }
  private struct Drawn<L: View>: View {
    let label: L, pressed: Bool
    @State private var over = false
    var body: some View {
      label.font(Role.button.font).foregroundStyle(T.text).lineLimit(1).padding(.horizontal, 16).frame(height: 34).background(over ? T.hover : T.raised, in: .capsule).overlay(Capsule().strokeBorder(T.strongLine)).scaleEffect(pressed ? 0.98 : 1).contentShape(Capsule()).hand().onHover { over = $0 }
    }
  }
}

/// shown only when it takes a while, so a quick chat opens without a flash
struct ChatLoading: View {
  let chat: Chat
  @State private var slow = false
  var body: some View {
    VStack(spacing: 10) {
      if slow { PulseDots(T.text3, size: 6); Txt(L("กำลังเปิดแชท", "Opening the chat"), .preview, T.text3) }
    }.task { try? await Task.sleep(for: .seconds(0.4)); slow = true }
  }
}

struct ChatFailed: View {
  let nav: Nav, chat: Chat, why: String
  @State private var trying = false
  var body: some View {
    VStack(spacing: 6) {
      ChatFace(chat: chat, size: 56).padding(.bottom, 8)
      Txt(L("เปิดแชทนี้ไม่ได้", "Could not open this chat"), .cardTitle, T.text)
      Txt(why.isEmpty ? L("purrbot ไม่ตอบ", "purrbot did not answer") : why, .preview, T.text3).multilineTextAlignment(.center).lineLimit(3)
      Button(trying ? L("กำลังลอง", "Trying") : L("ลองใหม่", "Try again")) {
        trying = true
        Task { await nav.store.sync(chat.id); trying = false }
      }.buttonStyle(SoftButton(kind: .primary)).disabled(trying).padding(.top, 10)
    }.frame(maxWidth: 420).padding(24)
  }
}

/// no chat is open
struct NoChat: View {
  let nav: Nav, lead: CGFloat
  var body: some View {
    let none = nav.store.chats.isEmpty, offline: Bool = if case .offline = nav.store.connection { true } else { false }
    VStack(spacing: 0) {
      HStack { if nav.listHidden { IconButton(symbol: "sidebar.left", words: L("แสดงรายชื่อ  ⌃⌘S", "Show the list  ⌃⌘S")) { nav.listHidden = false } }; Spacer() }.padding(.leading, max(8, lead)).frame(height: 38).background(Color.clear.dragsWindow())
      Spacer()
      if nav.store.connection == .connecting || none && !offline && !nav.store.isListed { PulseDots(T.text3, size: 6) }
      else {
        VStack(spacing: 6) {
          Image(systemName: offline ? "wifi.slash" : none ? "person.crop.circle.badge.plus" : "bubble.left.and.bubble.right").font(.system(size: 34, weight: .light)).foregroundStyle(T.text3).padding(.bottom, 10)
          Txt(offline ? L("ต่อ purrbot ไม่ได้", "Cannot reach purrbot") : none ? L("ยังไม่มี oracle", "No oracles yet") : L("คุยกับใครดี", "Who do you want to talk to?"), .empty, T.text)
          Txt(offline ? L("กำลังต่อใหม่ให้เอง", "Reconnecting by itself") : none ? L("โฟลเดอร์ที่คุณใช้ Claude Code จะขึ้นในรายชื่อเอง เมื่อ purrbot เปิดอยู่", "Folders you use Claude Code in show up in the list by themselves while purrbot runs") : L("เลือกจากรายชื่อทางซ้าย หรือกด ⌘K", "Pick one on the left, or press ⌘K"), .preview, T.text3).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
          if offline { Button(L("ลองตอนนี้", "Try now")) { nav.store.reconnect() }.buttonStyle(SoftButton(kind: .primary)).padding(.top, 12) }
          else if !none { Button(L("ค้นหาและสั่งงาน  ⌘K", "Search and commands  ⌘K")) { nav.palette = true }.buttonStyle(SoftButton()).padding(.top, 12) }
        }.frame(maxWidth: 360).padding(24)
      }
      Spacer()
    }.frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}
