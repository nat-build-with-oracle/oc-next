import OracleCore
import OracleKit
import SwiftUI

/// a chat without a word yet: who this is, what it does, and ways to begin, close to the thumb
struct ChatEmpty: View {
  let nav: Nav, c: Conversation, chat: Chat
  @State private var height: CGFloat = 600
  var body: some View {
    let home = chat.kind == .topic ? chat.parent.flatMap { nav.store.chat($0) } : nil
    ScrollView {
      VStack(spacing: 4) {
        Spacer(minLength: 24)
        if chat.kind == .group { HStack(spacing: -14) { ForEach(chat.members.prefix(5)) { FaceView($0.face, size: 64).padding(3).background(T.page, in: .circle) } }.accessibilityHidden(true) } else { FaceView(chat.face, size: 88) }
        Txt(home.map { L("เรื่องใหม่กับ \($0.name)", "New topic with \($0.name)") } ?? Say.name(chat), .heading, T.text).whole().padding(.top, 14).accessibilityAddTraits(.isHeader)
        if let about { Txt(about, .body, T.text2).whole() }
        if let note = note(home != nil) { Txt(note, .small, T.text2).whole().padding(.top, 6) }
        Spacer(minLength: 24)
        // whoever writes has begun already
        if c.draft.isEmpty {
          VStack(spacing: 8) { ForEach(Say.starters(chat), id: \.self) { s in Button(s) { c.draft = s; nav.send(); Touch.sent() }.buttonStyle(Pill()) } }.padding(.bottom, 12).transition(.opacity)
        }
      }.multilineTextAlignment(.center).padding(.horizontal, 24).frame(maxWidth: .infinity, minHeight: height)
    }.scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively).onScrollGeometryChange(for: CGFloat.self) { $0.visibleRect.height - $0.contentInsets.top - $0.contentInsets.bottom } action: { height = $1 }
      .moves(.easeOut(duration: 0.18), c.draft.isEmpty)
  }
  private var about: String? {
    if chat.kind == .group { return nav.about(group: chat) }
    return (chat.kind == .topic ? chat.parent.flatMap { nav.store.chat($0)?.about } : chat.about).flatMap { $0.isEmpty ? nil : $0 }
  }
  private func note(_ topic: Bool) -> String? {
    if topic { return L("แยกจากแชทหลัก ข้อความแรกจะเป็นชื่อเรื่อง", "Apart from the main chat. The first message names it.") }
    return chat.kind != .group && chat.state == .asleep ? L("หลับอยู่ พิมพ์เมื่อไหร่ก็ตื่น", "Asleep. It wakes when you write.") : nil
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

/// the messages could not be fetched. Offline it says so and waits: they come by themselves with the connection.
struct ChatLost: View {
  let nav: Nav, c: Conversation, why: String
  @State private var trying = false
  var body: some View {
    ScrollView {
      if nav.store.isOff { Nothing("wifi.slash", L("ยังโหลดแชทนี้ไม่ได้", "This chat is not here yet"), L("ต่อคอมได้เมื่อไหร่ ข้อความจะขึ้นเอง", "The messages come as soon as your computer answers.")) }
      else {
        Nothing("exclamationmark.bubble", L("เปิดแชทนี้ไม่ได้", "This chat could not be opened"), why) {
          Button(trying ? L("กำลังลอง…", "Trying…") : L("ลองอีกครั้ง", "Try again")) { trying = true; Task { await nav.store.sync(c.id); trying = false } }.buttonStyle(Pill(kind: .ink)).disabled(trying)
        }
      }
    }.defaultScrollAnchor(.center).scrollBounceBehavior(.basedOnSize)
  }
}

/// beside the list, and no chat is open yet; or the open one is gone: a window of its own outlives its chat, and the app may be on another computer by now
struct ChatNone: View {
  let nav: Nav
  var body: some View {
    ZStack {
      if nav.chat != nil {
        Nothing("questionmark.bubble", L("ไม่มีแชทนี้ในคอมเครื่องนี้", "This chat is not on this computer"), L("อาจถูกลบไปแล้ว หรืออยู่ในคอมอีกเครื่อง", "It may have been removed, or it is on another one.")) {
          if nav.isSplit, !nav.listHidden { new } else { Button(L("ดูแชททั้งหมด", "Show all chats")) { if nav.isSplit { nav.listHidden = false } else { nav.isInChat = false } }.buttonStyle(Pill(kind: .ink)) }
        }
      } else if !nav.store.chats.isEmpty {
        Nothing("bubble.left.and.bubble.right", L("เลือกแชทจากรายชื่อ", "Pick a chat from the list"), L("หรือเริ่มแชทใหม่", "Or start a new one")) { new }
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity).background(T.page)
  }
  private var new: some View { Button(L("แชทใหม่", "New chat")) { nav.page = .new }.buttonStyle(Pill(kind: .ink)) }
}
