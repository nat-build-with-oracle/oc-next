import OracleCore
import OracleKit
import SwiftUI

/// nothing said yet: who this is, what it does, and something to start with
struct ChatEmpty: View {
  let nav: Nav, chat: Chat
  /// low: a keyboard is up, or the phone lies on its side; with a smaller face all of it still fits. Both at once leave a strip
  /// in which nothing can be read
  private enum Room { case whole, low, none }
  @State private var room = Room.whole
  var body: some View {
    let isLow = room != .whole
    let isNew = chat.kind == .topic && chat.name.isEmpty, oracle = nav.store.chat(chat.parent ?? "")?.name ?? ""
    ScrollView {
      VStack(spacing: 0) {
        ChatFace(chat: chat, size: isLow ? 48 : 88).padding(.bottom, isLow ? 8 : 16)
        Txt(isNew ? L("เรื่องใหม่กับ \(oracle)", "New topic with \(oracle)") : Say.name(chat), .empty, T.text).multilineTextAlignment(.center)
        Txt(chat.kind == .topic ? L("แยกจากแชทหลัก ชื่อจะมาจากข้อความแรก", "Separate from the main chat. The first message names it") : RowWords.about(chat, nav.store), .preview, T.text3).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        VStack(spacing: 8) { ForEach(Say.starters(chat), id: \.self) { s in Button(s) { nav.store.say(s, to: chat.id); nav.focus.take() }.buttonStyle(StarterStyle()) } }.padding(.top, isLow ? 14 : 24)
      }.padding(.horizontal, 24).padding(.vertical, isLow ? 8 : 24).frame(maxWidth: 460).frame(maxWidth: .infinity).opacity(room == .none ? 0 : 1)
    }.defaultScrollAnchor(.center, for: .alignment).scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively)
      .onGeometryChange(for: Room.self) { $0.size.height < 120 ? .none : $0.size.height < 372 ? .low : .whole } action: { room = $0 }.moves(.easeOut(duration: 0.2), room)
  }
}
/// a first sentence to send with one tap
private struct StarterStyle: ButtonStyle {
  func makeBody(configuration c: Configuration) -> some View { Drawn(label: c.label, pressed: c.isPressed) }
  private struct Drawn<L: View>: View {
    let label: L, pressed: Bool
    @Environment(\.dynamicTypeSize) private var reader
    var body: some View {
      label.font(Role.preview.weight(.medium).scaled(reader).font).foregroundStyle(T.text).multilineTextAlignment(.center).padding(.horizontal, 18).padding(.vertical, 8).frame(minHeight: 44).card(R.field).opacity(pressed ? 0.6 : 1).contentShape(.hoverEffect, .capsule).hoverEffect(.highlight)
    }
  }
}

/// shown only when it takes a while, so a quick chat opens without a flash
struct ChatLoading: View {
  @State private var slow = false
  var body: some View {
    VStack(spacing: 12) { if slow { PulseDots(T.text3, size: 7, gap: 5); Txt(L("กำลังเปิดแชท", "Opening the chat"), .preview, T.text3) } }
      .task { try? await Task.sleep(for: .seconds(0.4)); slow = true }
  }
}

struct ChatFailed: View {
  let nav: Nav, chat: Chat, why: String
  @State private var trying = false
  var body: some View {
    VStack(spacing: 6) {
      ChatFace(chat: chat, size: 72).padding(.bottom, 10)
      Txt(L("เปิดแชทนี้ไม่ได้", "Could not open this chat"), .title, T.text).multilineTextAlignment(.center)
      Txt(why.isEmpty ? L("purrbot ไม่ตอบ", "purrbot did not answer") : why, .preview, T.text3).multilineTextAlignment(.center).lineLimit(4)
      Button(trying ? L("กำลังลอง", "Trying") : L("ลองใหม่", "Try again")) {
        trying = true
        Task { await nav.store.sync(chat.id); trying = false }
      }.buttonStyle(SoftButton(kind: .primary)).disabled(trying).padding(.top, 12)
    }.frame(maxWidth: 420).padding(24)
  }
}

/// no chat is open: only where the list stands beside it
struct NoChat: View {
  let nav: Nav
  var body: some View {
    let none = nav.store.chats.isEmpty
    VStack(spacing: 6) {
      Icon("bubble.left.and.bubble.right", 38, T.text3, .light).padding(.bottom, 10)
      Txt(none ? L("ยังไม่มีแชท", "No chats yet") : L("คุยกับใครดี", "Who do you want to talk to?"), .empty, T.text)
      if !none { Txt(L("เลือกจากรายชื่อทางซ้าย", "Pick one from the list"), .preview, T.text3) }
    }.multilineTextAlignment(.center).padding(24).frame(maxWidth: .infinity, maxHeight: .infinity).background(T.page.ignoresSafeArea())
  }
}
