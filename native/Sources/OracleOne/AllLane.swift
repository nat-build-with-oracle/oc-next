import OracleCore
import OracleKit
import SwiftUI

/// one oracle in all its places: every message with its time and its place, and at the end what goes on at each of them now
struct AllLane: View {
  let nav: Nav, all: Everywhere, column: CGFloat, foot: CGFloat
  var body: some View {
    let ids = all.places.map(\.id)
    ChatScroll(nav.scroller, hasOlder: !all.older.isEmpty, loadOlder: { for id in all.older { nav.store.loadOlder(id) } }) {
      Color.clear.frame(height: 10)
      if all.rows.isEmpty { Txt(all.unread > 0 ? L("กำลังอ่านทั้ง \(ids.count) ที่", "Reading all \(ids.count) places") : L("ยังไม่ได้คุยกันเลยสักที่", "Nothing was said in any of them yet"), .body, T.text2).padding(.vertical, 40).lane(column, top: 0, .center) }
      ForEach(all.rows) { row($0) }
      if let c = all.onItsWay() {
        head(L("กำลังส่ง", "Sending"), c.to.compactMap { all.place($0) }.map { Here.spot($0.body, all.soul) }.joined(separator: ", "), true, nil).lane(column)
        if let chat = nav.current { BubbleRow(nav: nav, row: LaneRow(message: Self.message(c), first: true, last: true, stamp: nil, isNew: false), chat: BubbleChat(chat), column: column, find: "", isHit: false).lane(column, top: 0) }
      }
      if all.unread > 0, !all.rows.isEmpty { HStack(spacing: 8) { SpinArc(T.text2, width: 2, part: 0.7).frame(width: 13, height: 13); Txt(L("กำลังอ่านอีก \(all.unread) ที่", "Reading \(all.unread) more"), .small, T.text2) }.lane(column) }
      ForEach(all.places) { now($0) }
      Color.clear.frame(height: foot + 14)
    }
    .task(id: ids) { await Everywhere.follow(ids, nav) }
  }
  static func message(_ c: Cast) -> Message { var m = Message(id: "cast-\(c.id)", author: .me, text: c.text, at: c.at); m.delivery = c.isOut ? .sent : .sending; return m }

  @ViewBuilder private func row(_ r: EveryRow) -> some View {
    let m = r.row.message, mine = m.author == .me && Transcript.hand(m.text).by == .person
    VStack(spacing: 0) {
      if m.author == .note, ["cut", "gap"].contains(m.text) { CutLine(nav: nav, words: "\(all.at(r)) · \(Say.note(m))", chat: r.chats[0]).padding(.top, 14) }
      else if let chat = nav.store.chat(r.chats[0]) {
        if r.isHead, m.author != .note { head(r.at > .distantPast ? Say.hour(r.at) : "", all.at(r), mine, r.chats.count == 1 ? r.chats[0] : nil).padding(.top, 16).padding(.bottom, 2) }
        BubbleRow(nav: nav, row: r.row, chat: BubbleChat(chat), column: column, find: "", isHit: false).equatable()
      }
    }.lane(column, top: 0).message(r.id)
  }
  /// when, and where: a click there goes to that chat alone
  private func head(_ time: String, _ place: String, _ mine: Bool, _ chat: ChatID?) -> some View {
    HStack(spacing: 6) {
      if !time.isEmpty { Txt(time, .small.weight(.semibold), T.text2).monospacedDigit().fixedSize() }
      if let chat { Button { nav.go(chat) } label: { Txt(place, .small, T.text2).lineLimit(1).contentShape(Rectangle()) }.buttonStyle(.plain).hand().help(L("ไปที่แชทนี้", "Go to this chat")).accessibilityLabel(L("ไปที่แชท \(place)", "Go to the chat at \(place)")) }
      else { Txt(place, .small, T.text2).lineLimit(1) }
    }.padding(.horizontal, 4).frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
  }
  /// a question at one of them is answered here; and what is done there now
  @ViewBuilder private func now(_ p: ChatRow) -> some View {
    let place = Here.spot(p.body, all.soul)
    if let chat = nav.store.chat(p.id) {
      if !chat.asks.isEmpty {
        head("", place, false, p.id).lane(column)
        ForEach(chat.asks) { AskCard(ask: $0, chat: chat, nav: nav).lane(column, top: 6) }
      } else if chat.needsYou || p.needs {
        Button { nav.go(p.id) } label: { HStack(spacing: 8) { Image(systemName: "exclamationmark.circle.fill").font(.system(size: 13)); Txt(L("\(place) รอคำตอบจากคุณ", "\(place) waits for your answer"), .body.weight(.medium), T.needs) }.foregroundStyle(T.needs).contentShape(Rectangle()) }.buttonStyle(.plain).hand().lane(column)
      } else if case .working(let d, let since) = chat.state {
        Button { nav.go(p.id) } label: {
          HStack(spacing: 8) {
            SpinArc(T.working, width: 2, part: 0.7).frame(width: 13, height: 13)
            Txt(place, .body.weight(.medium), T.text).fixedSize(); Txt(Say.doing(d), .body, T.text2).lineLimit(1).truncationMode(.middle)
            RunningClock(since: since).font(Role.small.font).foregroundStyle(T.text3).fixedSize()
          }.contentShape(Rectangle())
        }.buttonStyle(.plain).hand().help(L("ไปที่แชทนี้", "Go to this chat")).lane(column)
      }
    }
  }
}

/// over its places in the tree: all of them at once
struct TreeAll: View {
  let nav: Nav, soul: Soul, count: Int
  var body: some View {
    Hover("all:" + soul.id) { over in
      Button { nav.words = ""; nav.goAll(soul) } label: {
        HStack(spacing: 7) {
          Image(systemName: "square.stack").font(.system(size: 11, weight: .medium)).foregroundStyle(T.text2).frame(width: 14, height: 14)
          Txt(L("ทั้งหมด", "All"), .body.weight(.medium), T.text); Txt(L("\(count) ที่", "\(count) places"), .body, T.text2)
          Spacer(minLength: 4)
        }.padding(.leading, 7).padding(.trailing, 34).frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
      }.buttonStyle(RowStyle(on: nav.isAll(soul), over: over, radius: 8)).padding(.leading, 40).background(alignment: .leading) { TreeLines(level: 1, last: false, under: nil) }
        .help(L("อ่านรวมทุกที่ และพิมพ์ถึงทุกที่", "Read all of them in one, and write to all of them")).accessibilityLabel(L("\(soul.name) ทั้งหมด \(count) ที่", "All \(count) places of \(soul.name)")).accessibilityAddTraits(nav.isAll(soul) ? .isSelected : [])
        .overlay(alignment: .trailing) { RoundButton(symbol: "plus", words: L("worktree ใหม่ของ \(soul.name)", "New worktree of \(soul.name)"), size: 24) { nav.sheet = .branch(soul.id, from: nil) }.padding(.trailing, 5) }
    }
  }
}
