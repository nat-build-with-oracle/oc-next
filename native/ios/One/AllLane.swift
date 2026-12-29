import OracleCore
import OracleKit
import SwiftUI

/// one oracle in all its places: every message with its time and its place, and at the end what goes on at each of them now (Everywhere.swift)
struct AllLane: View {
  let nav: Nav, all: Everywhere, width: CGFloat, select: (Message) -> Void
  var body: some View {
    let ids = all.places.map(\.id)
    ChatScroll(nav.scroller, hasOlder: !all.older.isEmpty, loadOlder: { for id in all.older { nav.store.loadOlder(id) } }) {
      if !all.older.isEmpty { ProgressView().padding(.vertical, 20).accessibilityLabel(L("กำลังเปิดข้อความเก่า", "Loading older messages")) }
      if all.rows.isEmpty { Txt(all.unread > 0 ? L("กำลังอ่านทั้ง \(ids.count) ที่", "Reading all \(ids.count) places") : L("ยังไม่ได้คุยกันเลยสักที่", "Nothing was said in any of them yet"), .preview, T.text2).padding(.vertical, 60) }
      ForEach(all.rows) { row($0) }
      if let c = all.onItsWay() {
        head(L("กำลังส่ง", "Sending"), c.to.compactMap { all.place($0) }.map { Here.spot($0.body, all.soul) }.joined(separator: ", "), true, nil).lane(width)
        if let chat = nav.current.map(Here.dress) { OneMessage(nav: nav, row: LaneRow(message: message(c), first: true, last: true, stamp: nil, isNew: false), chat: LaneChat(chat), width: width, find: "", isHit: false, select: select).lane(width) }
      }
      if all.unread > 0, !all.rows.isEmpty { HStack(spacing: 10) { ProgressView(); Txt(L("กำลังอ่านอีก \(all.unread) ที่", "Reading \(all.unread) more"), .small, T.text2) }.padding(.top, 16).lane(width) }
      ForEach(all.places) { now($0) }
      Color.clear.frame(height: 16)
    }
    .task(id: ids) { await Everywhere.follow(ids, nav) }
  }
  private func message(_ c: Cast) -> Message { var m = Message(id: "cast-\(c.id)", author: .me, text: c.text, at: c.at); m.delivery = c.isOut ? .sent : .sending; return m }

  @ViewBuilder private func row(_ r: EveryRow) -> some View {
    let m = r.row.message, mine = m.author == .me && Transcript.hand(m.text).by == .person
    VStack(spacing: 0) {
      if m.author == .note, ["cut", "gap"].contains(m.text) { CutLine(nav: nav, words: "\(all.at(r)) · \(Say.note(m))", chat: r.chats[0]).padding(.top, 16) }
      else if let chat = nav.store.chat(r.chats[0]).map(Here.dress) {
        if r.isHead, m.author != .note { head(r.at > .distantPast ? Say.hour(r.at) : "", all.at(r), mine, r.chats.count == 1 ? r.chats[0] : nil).padding(.top, 10) }
        OneMessage(nav: nav, row: r.row, chat: LaneChat(chat), width: width, find: "", isHit: false, select: select).equatable()
      }
    }.lane(width).message(r.id)
  }
  /// when, and where: a tap there goes to that chat alone
  private func head(_ time: String, _ place: String, _ mine: Bool, _ chat: ChatID?) -> some View {
    HStack(spacing: 7) {
      if !time.isEmpty { Txt(time, .small.weight(.semibold), T.text2).monospacedDigit().fixedSize() }
      if let chat { Button { nav.go(chat) } label: { Txt(place, .small, T.text2).lineLimit(1).frame(minHeight: 36).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel(L("ไปที่แชท \(place)", "Go to the chat at \(place)")) }
      else { Txt(place, .small, T.text2).lineLimit(1).frame(minHeight: 36) }
    }.padding(.horizontal, 6).frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
  }
  /// a question at one of them is answered here; and what is done there now
  @ViewBuilder private func now(_ p: ChatRow) -> some View {
    let place = Here.spot(p.body, all.soul)
    if let chat = nav.store.chat(p.id).map(Here.dress) {
      if !chat.asks.isEmpty {
        head("", place, false, p.id).padding(.top, 10).lane(width)
        ForEach(chat.asks) { AskCard(ask: $0, chat: chat, nav: nav).lane(width) }
      } else if chat.needsYou || p.needs {
        Button { nav.go(p.id) } label: { HStack(spacing: 9) { Image(systemName: "exclamationmark.circle.fill").sign(16); Txt(L("\(place) รอคำตอบจากคุณ", "\(place) waits for your answer"), .label.weight(.semibold), T.needs) }.foregroundStyle(T.needs).frame(minHeight: 44).contentShape(Rectangle()) }.buttonStyle(.plain).lane(width)
      } else if case .working(let d, let since) = chat.state {
        Button { nav.go(p.id) } label: {
          HStack(spacing: 9) {
            SpinArc(T.working, width: 2.5, part: 0.7).frame(width: 17, height: 17)
            Txt(place, .label.weight(.semibold), T.text).fixedSize(); Txt(Say.doing(d), .preview, T.text2).lineLimit(1).truncationMode(.middle)
            RunningClock(since: since).role(.small).foregroundStyle(T.text2).fixedSize()
          }.frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityHint(L("ไปที่แชทนี้", "Goes to this chat")).lane(width)
      }
    }
  }
}

/// over its places in the tree: all of them at once
struct TreeAll: View {
  let nav: Nav, soul: Soul, count: Int
  var body: some View {
    Button { nav.goAll(soul) } label: {
      HStack(spacing: 9) {
        Image(systemName: "square.stack").font(.system(size: 14, weight: .medium)).foregroundStyle(T.text2).frame(width: 18)
        Txt(L("ทั้งหมด", "All"), Role(16, .medium, line: 21, thai: 25), T.text); Txt(L("\(count) ที่", "\(count) places"), .preview, T.text2).lineLimit(1)
        Spacer(minLength: 4)
      }.padding(.leading, 7).padding(.trailing, 52).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }
    .buttonStyle(.row(T.inner, on: nav.isSplit && nav.isAll(soul))).padding(.leading, 56).padding(.trailing, 8).background(alignment: .leading) { TreeLines(level: 1, last: false, under: nil) }
    .accessibilityLabel(L("\(soul.name) ทั้งหมด \(count) ที่", "All \(count) places of \(soul.name)")).accessibilityAddTraits(nav.isSplit && nav.isAll(soul) ? .isSelected : [])
    .overlay(alignment: .trailing) {
      Button { nav.sheet = .branch(soul.id, from: nil) } label: { Image(systemName: "plus").font(.system(size: 16, weight: .medium)).foregroundStyle(T.text2).frame(width: 48, height: 44).contentShape(Rectangle()) }
        .buttonStyle(.plain).padding(.trailing, 8).accessibilityLabel(L("worktree ใหม่ของ \(soul.name)", "New worktree of \(soul.name)"))
    }
  }
}
