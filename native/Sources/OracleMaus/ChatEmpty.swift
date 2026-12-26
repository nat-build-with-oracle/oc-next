import OracleCore
import OracleKit
import SwiftUI

/// a chat without a word yet: who this is, what it does, and three ways to begin
struct ChatEmpty: View {
  let nav: Nav, c: Conversation, chat: Chat, foot: CGFloat
  var body: some View {
    let home = chat.kind == .topic ? chat.parent.flatMap { nav.store.chat($0) } : nil
    VStack(spacing: 6) {
      Spacer(minLength: 70)
      if chat.kind == .group { HStack(spacing: -12) { ForEach(chat.members.prefix(5)) { FaceView($0.face, size: 52).padding(2).background(T.page, in: .circle) } } } else { FaceView(chat.face, size: 64) }
      Txt(home.map { L("เรื่องใหม่กับ \($0.name)", "New topic with \($0.name)") } ?? Say.name(chat), .section, T.text).multilineTextAlignment(.center).padding(.top, 8)
      if let about { Txt(about, .body, T.text2).multilineTextAlignment(.center) }
      if chat.kind != .group, chat.state == .asleep, home == nil { Txt(L("หลับอยู่ พิมพ์เมื่อไหร่ก็ตื่น", "Asleep. It wakes when you write."), .small, T.text3) }
      if home != nil { Txt(L("แยกจากแชทหลัก ข้อความแรกจะเป็นชื่อเรื่อง", "Apart from the main chat. The first message names it."), .small, T.text3).multilineTextAlignment(.center) }
      Spacer(minLength: 20)
      VStack(spacing: 8) {
        ForEach(Say.starters(chat), id: \.self) { s in
          Button(s) { c.draft = s; nav.send() }.buttonStyle(Pill(kind: .floating, height: 36)).help(L("ส่งข้อความนี้", "Send this"))
        }
      }.padding(.bottom, foot + 16)
    }.padding(.horizontal, 24).frame(maxWidth: .infinity, maxHeight: .infinity)
  }
  private var about: String? {
    if chat.kind == .group { return chat.members.map(\.name).joined(separator: " · ") }
    return (chat.kind == .topic ? chat.parent.flatMap { nav.store.chat($0)?.about } : chat.about).flatMap { $0.isEmpty ? nil : $0 }
  }
}

/// the messages are on their way; the dots come late so a quick chat never blinks
struct ChatWaits: View {
  @State private var late = false
  var body: some View {
    ZStack { if late { VStack(spacing: 10) { PulseDots(T.text3); Txt(L("กำลังเปิดแชท", "Opening the chat"), .small, T.text3) } } }
      .frame(maxWidth: .infinity, maxHeight: .infinity).task { try? await Task.sleep(for: .seconds(0.4)); late = true }
  }
}

/// the messages could not be fetched. Offline it says so and waits: they come by themselves with the connection.
struct ChatLost: View {
  let nav: Nav, c: Conversation, why: String
  @State private var trying = false
  private var offline: Bool { if case .offline = nav.store.connection { return true }; return false }
  var body: some View {
    Group {
      if offline {
        DetailsEmpty("wifi.slash", L("ยังโหลดแชทนี้ไม่ได้", "This chat is not here yet"), L("ต่อ purrbot ได้เมื่อไหร่ ข้อความจะขึ้นเอง", "The messages come as soon as purrbot answers.")) { EmptyView() }
      } else {
        DetailsEmpty("exclamationmark.bubble", L("เปิดแชทนี้ไม่ได้", "This chat could not be opened"), why) {
          Button(trying ? L("กำลังลอง…", "Trying…") : L("ลองอีกครั้ง", "Try again")) { trying = true; Task { await nav.store.sync(c.id); trying = false } }.buttonStyle(Pill(kind: .primary, height: 32)).disabled(trying)
        }
      }
    }.frame(maxWidth: 420).frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

/// no chat is open; without a single oracle there is nothing to start, so it says where they come from
struct ChatNone: View {
  let nav: Nav
  private var offline: Bool { if case .offline = nav.store.connection { return true }; return false }
  var body: some View {
    Group {
      if !nav.store.chats.isEmpty {
        DetailsEmpty("bubble.left.and.bubble.right", L("เลือกแชทจากรายชื่อ", "Pick a chat from the list"), L("หรือเริ่มแชทใหม่", "Or start a new one")) { Button(L("แชทใหม่", "New chat")) { nav.page = .new }.buttonStyle(Pill(kind: .primary, height: 36)).help("⌘N") }
      } else if offline {
        DetailsEmpty("wifi.slash", L("ต่อ purrbot ไม่ได้", "Not connected to purrbot"), L("กำลังลองใหม่ให้เอง พอต่อติดรายชื่อจะขึ้น", "It keeps trying. The list appears once it is connected.")) { Button(L("ลองเลย", "Try now")) { nav.store.reconnect() }.buttonStyle(Pill(kind: .primary, height: 36)) }
      } else if !nav.store.isListed {
        HStack(spacing: 8) { SpinArc(T.text2).frame(width: 16, height: 16); Txt(L("กำลังต่อ purrbot", "Connecting to purrbot"), .body, T.text2) }
      } else {
        DetailsEmpty("bubble.left.and.bubble.right", L("ยังไม่มี oracle", "No oracles yet"), L("โฟลเดอร์ที่คุณใช้ Claude Code จะขึ้นในรายชื่อเอง เมื่อ purrbot เปิดอยู่", "Folders you use Claude Code in show up in the list by themselves while purrbot runs"))
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}
