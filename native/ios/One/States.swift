import OracleCore
import OracleKit
import SwiftUI

/// a chat without a word yet
struct ChatEmpty: View {
  let nav: Nav, chat: Chat
  var body: some View {
    ScrollView {
      VStack(spacing: 4) {
        FaceView(chat.face, size: 88).padding(.bottom, 10)
        Txt(chat.name, .heading, T.text).whole().accessibilityAddTraits(.isHeader)
        if let p = Here.spot(chat.id) { Txt(L("อยู่ที่ \(p)", "At \(p)"), .body, T.text2).whole() }
        Txt(L("ยังไม่ได้คุยกันในแชทนี้", "Nothing was said in this chat yet"), .small, T.text2).whole().padding(.top, 6)
      }.multilineTextAlignment(.center).padding(28).frame(maxWidth: .infinity)
    }.defaultScrollAnchor(.center).scrollBounceBehavior(.basedOnSize)
  }
}

/// the messages are on their way; the dots come late so a quick chat never blinks
struct ChatWaits: View {
  @State private var late = false
  var body: some View {
    ZStack { if late { VStack(spacing: 12) { PulseDots(T.text2, size: 7); Txt(L("กำลังเปิดแชท", "Opening the chat"), .preview, T.text2) }.accessibilityElement(children: .combine) } }
      .frame(maxWidth: .infinity, maxHeight: .infinity).task { try? await Task.sleep(for: .seconds(0.4)); late = true }
  }
}

/// the messages could not be fetched. Offline it says so and waits: they come by themselves with the connection
struct ChatLost: View {
  let nav: Nav, c: Conversation, why: String
  @State private var trying = false
  var body: some View {
    ScrollView {
      if nav.store.isOff { Nothing("wifi.slash", L("ยังโหลดแชทนี้ไม่ได้", "This chat is not here yet"), L("ต่อ Mac ได้เมื่อไหร่ ข้อความจะขึ้นเอง", "The messages come as soon as your Mac answers.")) }
      else {
        Nothing("exclamationmark.bubble", L("เปิดแชทนี้ไม่ได้", "This chat could not be opened"), Say.problem(why)) {
          Button(trying ? L("กำลังลอง…", "Trying…") : L("ลองอีกครั้ง", "Try again")) { trying = true; Task { await nav.store.sync(c.id); trying = false } }.buttonStyle(Pill(kind: .ink)).disabled(trying)
        }
      }
    }.defaultScrollAnchor(.center).scrollBounceBehavior(.basedOnSize)
  }
}

/// beside the list, and no chat is open yet; or the open one is gone: its pane was closed
struct ChatNone: View {
  let nav: Nav
  var body: some View {
    ZStack {
      if nav.chat != nil, nav.store.isListed {
        Nothing("questionmark.bubble", L("แชทนี้ไม่อยู่แล้ว", "This chat is not there any more"), L("pane ของมันปิดไปแล้ว หรือเริ่มเซสชันใหม่", "Its pane was closed, or another session goes on in it")) {
          if !nav.isSplit || nav.listHidden { Button(L("ดูแชททั้งหมด", "Show all chats")) { if nav.isSplit { nav.listHidden = false } else { nav.isInChat = false } }.buttonStyle(Pill(kind: .ink)) }
        }
      } else if nav.store.isListed { Nothing("bubble.left.and.bubble.right", L("เลือกแชทจากรายชื่อ", "Pick a chat from the list"), L("แตะชื่อ oracle หรือเครื่องที่มันอยู่", "Tap an oracle, or a computer it is on")) }
    }.frame(maxWidth: .infinity, maxHeight: .infinity).background(T.page)
  }
}
