import OracleCore
import OracleKit
import SwiftUI

extension Chat {
  /// approval that shows all there is: one click may answer it
  var quickAsk: Ask? { if let a = asks.first, case .approval(_, _, _, true) = a.kind { return a }; return nil }
  var askText: String { if let a = asks.first, case .approval(_, let detail, let input, _) = a.kind { return input.isEmpty ? detail : input }; return "" }
}

/// one chat in the list: face with its state, name, one line, and when it waits for you, the answer right here
struct ChatRow: View {
  let chat: Chat, nav: Nav, place: ListSection.Kind, topics: [Chat], open: Bool, picked: Bool
  var body: some View {
    let here = nav.chat == chat.id && nav.page == .chat
    Hover(chat.id) { over in
      let ground = here ? T.selected : over || picked ? T.hover : T.side
      VStack(alignment: .leading, spacing: 0) {
        Button { nav.words = ""; nav.go(chat.id) } label: {
          HStack(spacing: 10) {
            RowFace(chat: chat, ground: ground)
            VStack(alignment: .leading, spacing: 2) { first(over); RowLine(chat: chat, nav: nav, news: news, team: team) }
          }.padding(.leading, 16).padding(.trailing, 12).frame(minHeight: 70).contentShape(Rectangle())
        }
        .buttonStyle(.plain).hand().accessibilityLabel(spoken).accessibilityAddTraits(here ? .isSelected : [])
        .overlay(alignment: .topTrailing) { if over { tools } }
        .overlay(alignment: .leading) { if !topics.isEmpty { chevron } }
        if chat.needsYou { RowAnswer(chat: chat, nav: nav, here: here).padding(.leading, 68).padding(.trailing, 12).padding(.bottom, 11) }
      }
      .background(ground, in: .rect(cornerRadius: 12, style: .continuous))
      .contextMenu { RowMenu(chat: chat, nav: nav) }
    }
  }
  private var spoken: String {
    let line = Say.line(chat).text, state = Say.state(chat)
    return [Say.name(chat), state, line == state ? "" : line, news > 0 ? L("ใหม่ \(news)", "\(news) new") : ""].filter { !$0.isEmpty }.joined(separator: ", ")
  }
  /// a closed row counts for its topics too
  private var news: Int { (chat.unread ? chat.news : 0) + (open ? 0 : topics.filter { !$0.muted }.reduce(0) { $0 + $1.news }) }

  private func first(_ over: Bool) -> some View {
    HStack(spacing: 5) {
      Txt(title, .name.weight(news > 0 && !chat.muted ? .semibold : .medium), T.text).lineLimit(1)
      if chat.muted { glyph("bell.slash", L("ปิดเสียงแล้ว", "Muted")) }
      Spacer(minLength: 2)
      if chat.queued > 0, !over { HStack(spacing: 2) { glyph("paperplane", ""); Txt("\(chat.queued)", .small, T.text2) }.help(L("\(chat.queued) ข้อความรอส่ง", "\(chat.queued) waiting to be sent")) }
      if chat.pinned, place != .pinned, !over { glyph("pin.fill", L("ปักหมุดไว้", "Pinned")) }
      // the two buttons take the time's place, so the row keeps its height
      Txt(Say.time(chat.at), .small, T.text2).monospacedDigit().lineLimit(1).fixedSize().opacity(over ? 0 : 1).frame(minWidth: over ? 50 : nil, alignment: .trailing)
    }
  }
  /// found by a search: teams share names like "Relay 6", so one that never wrote says its team first
  private var team: String? { place == .found && chat.kind == .bot && chat.last == nil ? nav.store.teams.first { $0.id == chat.team }?.name : nil }
  private var title: String { chat.kind == .topic ? [chat.parent.flatMap { nav.store.chat($0)?.name }, Say.name(chat)].compactMap { $0 }.joined(separator: " / ") : Say.name(chat) }
  private func glyph(_ s: String, _ words: String) -> some View { Image(systemName: s).font(.system(size: 10)).foregroundStyle(T.text2).help(words).accessibilityLabel(words) }
  private var tools: some View {
    HStack(spacing: 2) {
      if chat.kind != .session { IconButton(symbol: chat.pinned ? "pin.slash" : "pin", words: chat.pinned ? L("เลิกปักหมุด", "Unpin") : L("ปักหมุด", "Pin"), size: 24) { nav.store.toggle(pin: chat.id) } }
      IconMenu(symbol: "ellipsis", words: L("เมนูของ \(Say.name(chat))", "Menu of \(Say.name(chat))"), size: 24) { RowMenu(chat: chat, nav: nav) }
    }.padding(.top, 10).padding(.trailing, 9)
  }
  private var chevron: some View {
    Button { nav.fold("topics:\(chat.id)", count: topics.count) } label: { Chevron(open: open).frame(width: 24, height: 42).contentShape(Rectangle()) }
      .buttonStyle(.plain).hand().help(open ? L("ซ่อนเรื่อง", "Hide topics") : L("ดู \(topics.count) เรื่อง", "Show \(topics.count) topics"))
      .accessibilityLabel(L("เรื่องของ \(chat.name)", "Topics of \(chat.name)")).offset(x: -5)
  }
}

/// the second line: what waits, what goes on, what failed, a draft, or the last words
struct RowLine: View {
  let chat: Chat, nav: Nav, news: Int, team: String?
  var body: some View {
    let line = Say.line(chat), words = [team, line.text].compactMap { $0 }.joined(separator: " · ")
    HStack(spacing: 6) {
      if line.tone == .draft { Image(systemName: "pencil").font(.system(size: 11)).foregroundStyle(T.text2).accessibilityHidden(true) }
      Txt(chat.doing(nav) ?? (words.isEmpty ? " " : words), .preview, line.tone == .needs ? T.needs : line.tone == .failed ? T.danger : T.text2).lineLimit(chat.quickAsk == nil ? 1 : nil).truncationMode(.tail).fixedSize(horizontal: false, vertical: chat.quickAsk != nil)
      Spacer(minLength: 0)
      if case .working(_, let since) = chat.state { RunningClock(since: since).font(Role.small.font).foregroundStyle(T.text2).fixedSize() }
      if news > 0 { if chat.muted { Txt("\(news)", .small, T.text2) } else { Badge(count: news) } }
    }
  }
}

/// the extra line of a row that waits: answer it here, or go and look
struct RowAnswer: View {
  let chat: Chat, nav: Nav, here: Bool
  var body: some View {
    HStack(spacing: 6) {
      if let a = chat.quickAsk {
        Button(L("อนุญาต", "Allow")) { nav.store.answer(a, in: chat.id, .allow) }.buttonStyle(Capsuled(kind: .needs, height: 26)).disabled(!nav.store.connection.isOnline)
          .help(L("อนุญาตครั้งนี้\n", "Allow this once\n") + chat.askText)
        if !here { Button(L("ดู", "Open")) { nav.go(chat.id) }.buttonStyle(Capsuled(kind: .bordered, height: 26)).help(L("เปิดแชทเพื่อดูก่อน", "Open the chat to look first")) }
      } else {
        Button(chat.asks.first?.isApproval == false || chat.asks.isEmpty ? L("ตอบ", "Answer") : L("ดูแล้วตอบ", "Review")) { nav.go(chat.id); if here { nav.scroller.jump() } }.buttonStyle(Capsuled(kind: .needs, height: 26)).help(here ? L("ไปที่คำถามในแชท", "Go to the question in the chat") : L("เปิดแชทเพื่อตอบ", "Open the chat to answer"))
      }
      if chat.asks.count > 1 { Txt(L("อีก \(chat.asks.count - 1)", "+\(chat.asks.count - 1) more"), .small, T.text2) }
      Spacer(minLength: 0)
    }
  }
}
