import OracleCore
import OracleKit
import SwiftUI

/// The bar of a chat: who this is and how it is (a tap opens the details), its topics, and find. The name has to stay
/// readable, so a narrow chat has one button, with find as a line of the topics' menu, and a very narrow one none: the
/// details have both.
struct ChatTools: ToolbarContent {
  enum Room { case none, one, all }
  let nav: Nav, chat: Chat, c: Conversation, room: Room
  var body: some ToolbarContent {
    let home = chat.kind == .topic ? chat.parent.flatMap { nav.store.chat($0) } : chat, topics = home?.kind == .oracle ? home : nil
    ToolbarItem(placement: .principal) { ChatTitle(nav: nav, chat: chat, c: c) }
    if room != .none {
      ToolbarItemGroup(placement: .topBarTrailing) {
        if let topics { TopicMenu(nav: nav, home: topics, finds: room == .one) }
        if topics == nil || room == .all { FindButton(nav: nav) }
      }
    }
  }
}

/// Where the list is not in sight its hand is here, beside the way back: how many others wait, and the same page to answer them on,
/// so that one never leaves the chat for it. Nothing while nobody waits.
struct OthersWait: ToolbarContent {
  let nav: Nav, id: ChatID
  static func count(_ nav: Nav, besides id: ChatID) -> Int { nav.isSplit && !nav.listHidden ? 0 : nav.store.needsYou.count { $0.id != id } }
  var body: some ToolbarContent {
    let n = Self.count(nav, besides: id)
    if n > 0 { ToolbarItem(placement: .topBarLeading) { BarButton(L("แชทอื่นรอคุณตอบ", "Others wait for you"), "hand.raised.fill", count: n, ink: T.needs) { nav.toggle(.needs) }.mark(.needs) } }
  }
}

private struct FindButton: View {
  let nav: Nav
  var body: some View { Button(L("ค้นในแชทนี้", "Find in this chat"), systemImage: "magnifyingglass") { nav.find = nav.find == nil ? "" : nil }.tint(T.text) }
}

/// The name pill: face, name, and how it is; at rest that is the folder and the model. In a narrow bar the name stays whole as long as
/// it can: first the folder is cut in its middle, then it goes, and the face goes last. The model stays: it is the one that changes.
private struct ChatTitle: View {
  private enum Folder { case whole, cut, none }
  let nav: Nav, chat: Chat, c: Conversation
  @State private var health: Health?
  private struct Key: Equatable { var id: ChatID, busy: Bool }
  private var home: Chat? { chat.kind == .topic ? chat.parent.flatMap { nav.store.chat($0) } : nil }
  var body: some View {
    Button { nav.toggle(.details) } label: {
      ViewThatFits(in: .horizontal) { pill(.whole); pill(.cut); pill(.none); pill(.none, face: false) }.frame(minHeight: 44).contentShape(Capsule())
    }
    .buttonStyle(.plain).glassEffect(.regular.interactive(), in: .capsule).dynamicTypeSize(...DynamicTypeSize.xxLarge)
    .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).mark(.details)
    .accessibilityLabel([Say.name(chat), home.map { L("เรื่องกับ \($0.name)", "topic with \($0.name)") } ?? "", Say.state(chat), chat.place?.folder ?? "", model].filter { !$0.isEmpty }.joined(separator: ", ")).accessibilityHint(L("เปิดรายละเอียด", "Opens the details"))
    .task(id: Key(id: chat.id, busy: c.isBusy)) { if !c.isBusy, chat.kind != .group { let h = await nav.store.health(chat.id); if !Task.isCancelled { health = h } } }
  }
  private func pill(_ folder: Folder, face: Bool = true) -> some View {
    HStack(spacing: 9) {
      if face { StateFace(chat: chat, size: 30, ground: T.page, tellsNews: false) }
      VStack(alignment: .leading, spacing: 0) { Txt(Say.name(chat), Role(16, .semibold, line: 20, thai: 23), T.text).lineLimit(1); state(folder) }
    }.padding(.leading, face ? 9 : 16).padding(.trailing, face ? 14 : 16)
  }
  @ViewBuilder private func state(_ folder: Folder) -> some View {
    let small = Role(13, line: 16, thai: 18)
    if chat.needsYou { Txt(L("รอคุณตอบ", "Waiting for you"), small.weight(.medium), T.needs).lineLimit(1) }
    // how long; what it does is said under the last message
    else if case .working(_, let since) = chat.state { HStack(spacing: 5) { Txt(L("กำลังทำงาน", "Working"), small, T.text2); RunningClock(since: since).role(small).foregroundStyle(T.text2) }.lineLimit(1) }
    else if chat.state == .failed { Txt(L("ตอบไม่ได้", "No answer"), small.weight(.medium), T.danger).lineLimit(1) }
    else if let full = health?.context, full >= 0.8 { Txt(L("ความจำใช้ไป \(Int(full * 100))%", "Memory \(Int(full * 100))% full"), small.weight(.medium), T.needs).lineLimit(1) }
    else if chat.kind == .group { Txt(nav.about(group: chat), small, T.text2).lineLimit(1) }
    else {
      let place = home?.name ?? (chat.place?.folder as NSString?)?.lastPathComponent ?? "", model = model
      HStack(spacing: 0) {
        if !place.isEmpty, folder != .none || model.isEmpty { Txt(place, small, T.text2).lineLimit(1).truncationMode(.middle).frame(minWidth: 0, idealWidth: folder == .cut ? 76 : nil) }
        if !model.isEmpty { Txt(place.isEmpty || folder == .none ? model : " · \(model)", small, T.text2).lineLimit(1).layoutPriority(1) }
      }
    }
  }
  private var model: String {
    guard chat.kind != .group else { return "" }
    return nav.store.model(of: chat.id).map { id in nav.store.models.first { $0.id == id }?.name ?? Say.model(id) } ?? health?.model.map { Say.model($0) } ?? ""
  }
}

/// the topics of an oracle: other chats with the same one
private struct TopicMenu: View {
  let nav: Nav, home: Chat, finds: Bool
  var body: some View {
    Menu {
      Button(L("เรื่องใหม่", "New topic"), systemImage: "plus.bubble") { nav.newTopic(with: home.id) }.mark(.newTopic)
      if finds { FindButton(nav: nav) }
      Section(home.name) {
        Toggle(L("แชทหลัก", "Main chat"), isOn: here(home.id))
        ForEach(nav.store.topics(of: home.id)) { t in
          Toggle(isOn: here(t.id)) { Text(Say.name(t)); if t.needsYou { Text(L("รอคุณตอบ", "Waiting for you")) } else if t.unread { Text(L("มีข้อความใหม่", "New messages")) } else { Text(Say.time(t.at)) } }
        }
      }
    } label: { Label(L("เรื่อง", "Topics"), systemImage: "bubble.left.and.text.bubble.right") }.tint(T.text).menuOrder(.fixed)
  }
  private func here(_ id: ChatID) -> Binding<Bool> { Binding { nav.chat == id } set: { _ in nav.go(id) } }
}
