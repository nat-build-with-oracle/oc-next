import OracleCore
import OracleKit
import SwiftUI

/// nothing said yet: a big face and a question; three things to start with lie just above the text field, under the thumb.
/// Where the keyboard or a low screen leaves little room the face goes first
struct ChatEmpty: View {
  let nav: Nav, chat: Chat
  var body: some View {
    ViewThatFits(in: .vertical) {
      page(face: true)
      page(face: false)
      ScrollView { page(face: false) }.defaultScrollAnchor(.bottom)
    }.contentShape(Rectangle()).onTapGesture { nav.focus.drop() }
  }
  private func page(face: Bool) -> some View {
    VStack(spacing: 0) {
      Spacer(minLength: 16)
      if face { Group { if chat.kind == .group, chat.members.count > 1 { PairFace(members: chat.members, size: 96) } else { FaceView(chat.face, size: 88) } }.padding(.bottom, 20) }
      Txt(question, .big, T.text).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
      if let about { Txt(about, .preview, T.text2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 340).padding(.top, 8) }
      Spacer(minLength: 24)
      VStack(spacing: 0) {
        ForEach(Say.starters(chat), id: \.self) { s in
          Hair()
          Button { nav.store.say(s, to: chat.id) } label: {
            HStack(spacing: 12) { Txt(s, .row, T.text).multilineTextAlignment(.leading); Spacer(minLength: 8); Sign("arrow.up", 14, T.text3, weight: .medium) }.padding(.horizontal, 4).padding(.vertical, 8).frame(minHeight: 54)
          }.buttonStyle(RowPress(radius: 12)).accessibilityHint(L("ส่งข้อความนี้", "Sends this"))
        }
      }.padding(.bottom, 8)
    }.lane()
  }
  private var question: String { chat.kind == .group ? L("ให้กลุ่มนี้ช่วยอะไรดี", "What should this group do?") : chat.kind == .topic ? L("เรื่องใหม่เรื่องอะไรดี", "What is this topic about?") : L("ให้ \(Say.name(chat)) ทำอะไรดี", "What should \(Say.name(chat)) do?") }
  private var about: String? {
    switch chat.kind {
    case .group: chat.members.map(\.name).joined(separator: ", ")
    case .topic: chat.parent.flatMap { nav.store.chat($0)?.name }.map { L("คุยกับ \($0) แยกจากแชทหลัก ข้อความแรกจะเป็นชื่อเรื่อง", "With \($0), apart from the main chat. Your first message names it.") }
    default: chat.about
    }
  }
}

/// only after a moment: a chat that opens at once must not flicker
struct ChatLoading: View {
  @State private var shows = false
  var body: some View {
    VStack(spacing: 12) { SpinArc(T.text2, width: 2).frame(width: 22, height: 22); Txt(L("กำลังเปิดแชท", "Opening the chat"), .preview, T.text2) }
      .opacity(shows ? 1 : 0).task { try? await Task.sleep(for: .seconds(0.35)); shows = true }
  }
}

struct ChatLost: View {
  let why: String, again: () -> Void
  var body: some View {
    Blank(L("เปิดแชทนี้ไม่ได้", "This chat did not open"), why.isEmpty ? "" : Say.problem(why)) { Button(L("ลองอีกครั้ง", "Try again"), action: again).buttonStyle(Capsuled(kind: .main, large: true)) }
  }
}

/// no chat is open: the first start, or the open one is gone
struct NoChat: View {
  let nav: Nav
  var body: some View {
    Group {
      if ListPlan.isEmpty(nav.store) { Nobody(store: nav.store) } else {
        Blank(L("อยากคุยกับใครดี", "Who do you want to write to?"), L("เลือกจากรายชื่อ หรือเริ่มแชทใหม่", "Pick one from the list, or start something new")) {
          Button(L("แชทใหม่", "New chat")) { nav.page = .new }.buttonStyle(Capsuled(kind: .main, large: true))
        }
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity).background(T.page.ignoresSafeArea())
  }
}
