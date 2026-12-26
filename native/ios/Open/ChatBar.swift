import OracleCore
import OracleKit
import SwiftUI

extension View {
  /// the chat's name in the system's bar, and what one can do with it
  func chatBar(_ nav: Nav, _ chat: Chat, _ c: Conversation, room: CGFloat) -> some View {
    let isOracle = chat.kind == .oracle || chat.kind == .topic, hasTopics = isOracle && !nav.store.topics(of: chat.parent ?? chat.id).isEmpty
    // the list beside it says it already
    let others = nav.isSplit && !nav.listHidden ? [] : nav.store.needsYou.filter { $0.id != chat.id }
    // Both are found in the details too. Where the bar is short the title needs their place: it would not be there at all
    let isTight = room < (others.isEmpty ? 260 : 340)
    let canFind = room >= 560 || !isOracle && !isTight
    // with topics the button stands at the end of their row
    let canBegin = isOracle && !hasTopics && !isTight
    let most = titleEnd(room, others: others.count, buttons: canFind || canBegin ? 2 : 1)
    return navigationTitle(Say.name(chat)).navigationBarTitleDisplayMode(.inline).titleAtTheEdge()
      .toolbar {
        if !others.isEmpty { ToolbarItem(placement: .topBarLeading) { OthersWait(nav: nav, others: others) }.sharedBackgroundVisibility(.hidden) }
        // it wants more than there is, and so gets all there is: a bar gives a title that wants little no more than that
        ToolbarItem(placement: .principal) { ChatTitle(nav: nav, chat: chat, c: c).frame(minWidth: 0, idealWidth: min(600, most), maxWidth: most, alignment: .leading) }
        // each says its colour itself: in the dark the bar forgets the app's now and then
        ToolbarItemGroup(placement: .topBarTrailing) {
          if canFind { Button(L("ค้นในแชทนี้", "Find in this chat"), systemImage: "magnifyingglass") { nav.find = nav.find == nil ? "" : nil }.tint(T.accentText) }
          if canBegin { Button(L("เรื่องใหม่", "New topic"), systemImage: "plus.bubble") { nav.newTopic(with: chat.id) }.tint(T.accentText).mark(.newTopic) }
          Button(L("รายละเอียด", "Details"), systemImage: "info.circle") { nav.toggle(.details) }.tint(T.accentText).mark(.details)
        }
      }
  }
}

/// How wide the title may be. The bar knows it best, but before iOS 27.2 it forgets the hand when one goes back and into the same
/// chat again: the title's words then ran under the buttons. There it is counted: the edge and the way back, the hand, the
/// buttons and the other edge
private func titleEnd(_ room: CGFloat, others: Int, buttons: Int) -> CGFloat {
  if #available(iOS 27.2, *) { return .infinity }
  guard room < 560 else { return .infinity }
  let hand: CGFloat = others == 0 ? 0 : others < 10 ? 65 : 74
  return max(60, room - 72 - hand - (buttons == 1 ? 44 : 108) - 28)
}

extension View {
  /// the title over the words it belongs to, at the same edge, also where there is no way back beside it. Before iOS 27.2 the
  /// system puts it in the middle of a wide bar
  @ViewBuilder fileprivate func titleAtTheEdge() -> some View {
    if #available(iOS 27.2, *) { toolbarTitleAlignment(.leading) } else { self }
  }
}

/// Face, name, and in one line what it does now, or how it is, where it works and which model answers. The name stays whole as
/// long as it can: the model gives way first, then the folder, then the face. A tap opens the details
private struct ChatTitle: View {
  let nav: Nav, chat: Chat, c: Conversation
  var body: some View {
    Button { nav.toggle(.details) } label: {
      // a name that is too long without its face too is cut short beside it
      ViewThatFits(in: .horizontal) { whole; words; whole }.contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityHint(L("เปิดรายละเอียด", "Opens the details")).accessibilityAddTraits(.isHeader)
      // a bar's words do not grow: held with a finger, very large letters show them in the middle of the screen
      .accessibilityShowsLargeContentViewer { Label(Say.name(chat), systemImage: "bubble.left") }
  }
  private var whole: some View { HStack(spacing: 10) { ChatFace(chat: chat, size: 36); words } }
  private var words: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 4) {
        Text(Say.name(chat)).font(.system(size: 17, weight: .semibold)).foregroundStyle(T.text).lineLimit(1)
        if chat.muted { Image(systemName: "bell.slash").font(.system(size: 11)).foregroundStyle(T.text3) }
      }
      // it takes what room there is, and has no say in what fits
      state.font(.system(size: 13)).lineLimit(1).frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .leading)
    }
  }
  @ViewBuilder private var state: some View {
    if case .working(let d, let since) = chat.state, !chat.needsYou {
      // in a group who it is, else what it is at
      let who = c.turn?.name
      ViewThatFits(in: .horizontal) {
        busy(who.map { L("\($0) กำลังตอบ", "\($0) answering") } ?? Say.doing(d), since)
        busy(who ?? L("ทำอยู่", "Working"), since)
      }.foregroundStyle(T.text3)
    } else if chat.needsYou || chat.state == .failed {
      // what needs a person stands alone
      ViewThatFits(in: .horizontal) { Text(Say.state(chat)); Text(chat.needsYou ? L("รอคุณ", "Waiting") : L("ไม่สำเร็จ", "Failed")) }.foregroundStyle(chat.needsYou ? T.needsText : T.dangerText)
    } else {
      let parts = parts
      ViewThatFits(in: .horizontal) { ForEach(parts.indices.reversed(), id: \.self) { Text(parts[...$0].joined(separator: " · ")) } }.foregroundStyle(T.text3)
    }
  }
  private func busy(_ words: String, _ since: Date) -> some View { HStack(spacing: 4) { Text(words); RunningClock(since: since) } }
  /// what matters most stands first
  private var parts: [String] {
    let how = chat.isNew ? "" : RowWords.state(chat), model = ModelChoices.name(of: chat, nav.store) ?? ""
    let all = switch chat.kind {
    case .group: [RowWords.about(chat, nav.store)]
    case .topic: [Who.name(chat, nav.store), how, model]
    default: [how, chat.place.map(Who.folder) ?? "", model]
    }
    return all.filter { !$0.isEmpty }
  }
}

/// Who else waits, seen from inside a chat on a phone, where the tabs and their number are gone: the badge of the faces, a size
/// larger, and how many (for one as well: a hand alone, where the face has no room, would be taken for this chat's own state). A tap
/// goes to the next one
private struct OthersWait: View {
  let nav: Nav, others: [Chat]
  var body: some View {
    let names = others.prefix(3).map { Who.name($0, nav.store) }.joined(separator: ", ")
    let words = others.count == 1 ? L("\(names) รอคุณอยู่", "\(names) waits for you") : L("\(others.count) แชทรอคุณอยู่ \(names)", "\(others.count) wait for you: \(names)")
    Button(action: nav.nextNeed) {
      HStack(spacing: 3) {
        Image(systemName: "hand.raised.fill").font(.system(size: 13, weight: .bold))
        Text("\(others.count)").font(.system(size: 14, weight: .bold)).monospacedDigit()
      }.fixedSize().foregroundStyle(.black).padding(.horizontal, 10).frame(minHeight: 32).background(T.needs, in: .capsule).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityLabel(words).accessibilityHint(L("ไปที่แชทนั้น", "Goes there")).accessibilityShowsLargeContentViewer { Label(words, systemImage: "hand.raised.fill") }
  }
}

/// under the bar: the topics, and the search in this chat
struct ChatTop: View {
  let nav: Nav, chat: Chat, c: Conversation
  @Environment(\.verticalSizeClass) private var height
  var body: some View {
    VStack(spacing: 0) {
      // on a phone on its side the keyboard leaves room for a line or two of the chat: the topics give theirs
      if chat.kind == .oracle || chat.kind == .topic, height != .compact || !nav.focus.isOn { TopicStrip(nav: nav, chat: chat) }
      if nav.find != nil { FindBar(nav: nav, c: c).readingWidth(744) }
    }
  }
}

/// the oracle's main chat and its topics, side by side, and always in sight the way to a new one. They keep their places while
/// the chat is open
private struct TopicStrip: View {
  let nav: Nav, chat: Chat
  @State private var steady = Steady()
  var body: some View {
    let home = chat.parent ?? chat.id, topics = steady.order(nav.store.topics(of: home), still: true)
    if !topics.isEmpty, let oracle = nav.store.chat(home) {
      let chips = HStack(spacing: 6) {
        TopicChip(nav: nav, chat: oracle, name: L("หลัก", "Main")).id(home)
        ForEach(topics) { TopicChip(nav: nav, chat: $0, name: Say.name($0)).id($0.id) }
      }.padding(.leading, 12)
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 6) { chips; plus(home) }
        HStack(spacing: 0) {
          ScrollViewReader { reader in
            ScrollView(.horizontal) { chips.padding(.trailing, 12) }.scrollIndicators(.never).softEnds(12)
              .onAppear { reader.scrollTo(chat.id, anchor: .center) }
          }
          plus(home)
        }
      }.frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 2)
    }
  }
  private func plus(_ home: ChatID) -> some View {
    Button { nav.newTopic(with: home) } label: { Icon("plus", 16, T.text2, .semibold).frame(width: 44, height: 36).background(T.raised, in: .capsule).overlay(Capsule().strokeBorder(T.strongLine)).touchable() }
      .buttonStyle(.plain).mark(.newTopic).accessibilityLabel(L("เรื่องใหม่", "New topic")).padding(.trailing, 12)
  }
}
private struct TopicChip: View {
  let nav: Nav, chat: Chat, name: String
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let on = nav.chat == chat.id
    Button { nav.go(chat.id) } label: {
      HStack(spacing: 7) {
        Txt(name, .preview.weight(.medium), on ? T.onPrimary : T.text2).lineLimit(1)
        if !on, chat.needsYou || chat.unread || chat.state.isWorking || chat.state == .failed { TopicMark(chat: chat) }
      }.padding(.horizontal, 14).frame(minHeight: 36).frame(maxWidth: reader.isAccessibilitySize ? 320 : 220).fixedSize(horizontal: true, vertical: false).background(on ? T.primary : T.raised, in: .capsule).overlay { if !on { Capsule().strokeBorder(T.strongLine) } }
        .contentShape(.hoverEffect, .capsule).hoverEffect(.highlight).frame(minHeight: 44).contentShape(Rectangle())
    }.buttonStyle(.plain).contextMenu { RowMenu(nav: nav, chat: chat) }
      .accessibilityLabel(on ? name : RowWords.spoken(chat, nav.store)).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
  }
}
