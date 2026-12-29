import OracleCore
import OracleKit
import SwiftUI

/// The bar of a chat: who this is and where (a tap shows all its chats, or the details of the only one), the messages or the terminal, the
/// details, and the rest in one menu
struct ChatTools: ToolbarContent {
  let nav: Nav, chat: Chat, isNarrow: Bool
  /// a slim window on an iPad: iPadOS puts its own three buttons into this bar, and the name would have to go
  var isTight = false
  @Environment(\.openURL) private var openURL
  private var screen: some View {
    Button(nav.page == .screen ? L("ดูข้อความ", "Show the messages") : L("ดูหน้าจอเทอร์มินัล", "Show the terminal"), systemImage: nav.page == .screen ? "bubble.left.and.text.bubble.right" : "terminal") { nav.page = nav.page == .screen ? .chat : .screen }.tint(T.text)
  }
  var body: some ToolbarContent {
    let b = Here.board.body(chat.id), soul = Here.board.soul(of: chat.id), hasPane = b?.pane.isEmpty == false
    // always there, and not only when Desk opened this chat. (A slim window needs the room for the name: there the way stands in the menu)
    if nav.cameFrom != nil || (Sister.desk.canOpen && !isTight) {
      ToolbarItem(placement: .topBarLeading) {
        Button { if let back = nav.cameFrom { nav.cameFrom = nil; openURL(back) } else { Sister.desk.open() } } label: { HStack(spacing: 4) { Image(systemName: "chevron.left").font(.system(size: 14, weight: .semibold)); Text("Desk").font(.system(size: 16, weight: .medium)) }.padding(.horizontal, 4) }.tint(T.text).accessibilityLabel(nav.cameFrom == nil ? L("ไปที่ Oracle Desk", "Go to Oracle Desk") : L("กลับไปที่ Oracle Desk", "Back to Oracle Desk"))
      }
    }
    // (made anew when the window gets another shape: the bar gives it no more room than it had)
    ToolbarItem(placement: .principal) { ChatTitle(nav: nav, chat: chat, b: b, soul: soul).id(isTight ? 0 : isNarrow ? 1 : 2) }
    if hasPane, !isNarrow {
      ToolbarItem(placement: .topBarTrailing) {
        Picker(L("แชทหรือหน้าจอเทอร์มินัล", "Chat or terminal"), selection: Binding(get: { nav.page == .screen }, set: { nav.page = $0 ? .screen : .chat })) { Text(L("แชท", "Chat")).tag(false); Text(L("หน้าจอ", "Screen")).tag(true) }.pickerStyle(.segmented).frame(width: 150)
      }
      ToolbarSpacer(.fixed, placement: .topBarTrailing)
    }
    ToolbarItemGroup(placement: .topBarTrailing) {
      if hasPane, isNarrow, !isTight { screen }
      if !isNarrow { Button(L("รายละเอียด", "Details"), systemImage: "sidebar.right") { nav.toggle(.details) }.tint(T.text).mark(.details) }
      Menu {
        Button(L("ค้นในแชทนี้", "Find in this chat"), systemImage: "magnifyingglass") { nav.page = .chat; nav.find = nav.find ?? "" }
        if hasPane, isTight { screen }
        if isNarrow { Button(L("รายละเอียด", "Details"), systemImage: "info.circle") { nav.toggle(.details) }.mark(.details) }
        if let soul, soul.bodies.count > 1 { Button(L("ทุกแชทของ \(soul.name)", "All chats of \(soul.name)"), systemImage: "circle.hexagongrid") { nav.about = soul.id; nav.page = .places } }
        if Sister.desk.canOpen, hasPane { Button(L("ดูใน Oracle Desk", "Show in Oracle Desk"), systemImage: Sister.deskSymbol) { Sister.desk.open(chat.id) } }
        if Casts.shared.last != nil { Button(L("คำตอบของข้อความที่ส่งหลายแชท", "Answers to the message for several"), systemImage: "bubble.left.and.bubble.right") { nav.about = Casts.page; nav.page = .places } }
        if let b, let soul { Section { RowMenu(nav: nav, row: ChatRow(soul, b, nav)) } }
      } label: { Label(L("เพิ่มเติม", "More"), systemImage: "ellipsis") }.tint(T.text).menuOrder(.fixed)
    }
  }
}

/// face, name, and under it where this chat is and what it does
private struct ChatTitle: View {
  let nav: Nav, chat: Chat, b: OracleCore.Body?, soul: Soul?
  var body: some View {
    let many = (soul?.bodies.count ?? 0) > 1
    Button { if many, let soul { nav.about = soul.id; nav.page = .places } else { nav.toggle(.details) } } label: {
      ViewThatFits(in: .horizontal) { pill(face: true, state: true, many); pill(face: true, state: false, many); pill(face: false, state: false, many) }.frame(minHeight: 44).contentShape(Capsule())
    }
    .buttonStyle(.plain).glassEffect(.regular.interactive(), in: .capsule).dynamicTypeSize(...DynamicTypeSize.xxLarge)
    .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).accessibilityLabel([chat.name, place, words].filter { !$0.isEmpty }.joined(separator: ", ")).accessibilityHint(many ? L("ดูทุกแชทของตัวนี้", "Shows all its chats") : L("เปิดรายละเอียด", "Opens the details"))
  }
  private var place: String {
    if nav.page == .all, let soul { let n = Everywhere.places(soul, nav).count; return L("ทั้งหมด \(n) ที่", "All \(n) places") }
    guard let b else { return "" }
    return [Here.home(b), Here.job(b) ?? (["default", ""].contains(b.hsession) ? nil : b.hsession)].compactMap { $0 }.joined(separator: " · ")
  }
  private var words: String {
    guard let b else { return L("ไม่อยู่แล้ว", "Not there any more") }
    if case .working(let d, _) = chat.state, !chat.needsYou { return d.kind == .tool ? Say.tool(d.tool).now : Say.doing(d) }
    return BodyState.words(chat.needsYou ? "blocked" : b.status)
  }
  private func pill(face: Bool, state: Bool, _ many: Bool) -> some View {
    let small = Role(13, line: 16, thai: 18)
    return HStack(spacing: 9) {
      if face { FaceView(chat.face, size: 28).padding(3.5).overlay { ring } }
      VStack(alignment: .leading, spacing: 0) {
        Txt(chat.name, Role(16, .semibold, line: 20, thai: 23), T.text).lineLimit(1)
        HStack(spacing: 4) {
          if !place.isEmpty { Txt(place, small.weight(.medium), T.text2).lineLimit(1) }
          if many { Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(T.text2) }
          if state || b == nil, nav.page != .all { Txt((place.isEmpty ? "" : "· ") + words, small, b == nil ? T.danger : chat.needsYou ? T.needs : T.text2).lineLimit(1) }
        }
      }
    }.padding(.leading, face ? 6 : 16).padding(.trailing, face ? 14 : 16)
  }
  /// as in Oracle Desk: it turns while the oracle works, and stands still in orange while it waits for the person
  @ViewBuilder private var ring: some View {
    if chat.needsYou { Circle().strokeBorder(T.needsDot, lineWidth: 2) } else if case .working = chat.state { Comet(T.working, width: 2.5) }
  }
}

/// Where the list is not in sight its hand is here, beside the way back: how many others wait, and one page to answer them on
struct OthersWait: ToolbarContent {
  let nav: Nav, id: ChatID
  var body: some ToolbarContent {
    let n = nav.isSplit && !nav.listHidden ? 0 : nav.store.needsYou.count { $0.id != id }
    if n > 0 {
      ToolbarItem(placement: .topBarLeading) {
        Button { nav.toggle(.needs) } label: { HStack(spacing: 3) { Image(systemName: "hand.raised.fill"); Text("\(n)").font(.system(size: 16, weight: .bold)).monospacedDigit() }.frame(minWidth: 32, minHeight: 32) }
          .tint(T.needs).accessibilityLabel(L("แชทอื่นรอคุณตอบ \(n)", "\(n) others wait for you")).mark(.needs)
      }
    }
  }
}
