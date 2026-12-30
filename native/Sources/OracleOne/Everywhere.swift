import OracleCore
import OracleKit
import SwiftUI

// One oracle in all its places at once: everything that was said to it, wherever it is, by the clock. It stands over its places in the tree. The iPad app (ios/One) has this file, too.

/// a message among those of all places
struct EveryRow: Identifiable, Equatable {
  var row: LaneRow
  /// where it was said. What went to several at once stands there once, with all of its places
  var chats: [ChatID]
  let at: Date
  /// its time and its place stand over it
  let isHead: Bool
  var id: String { row.id }
}

@MainActor struct Everywhere {
  let soul: Soul
  /// its places, in the order of the tree; one conversation in two panes only once
  let places: [ChatRow]
  let rows: [EveryRow]
  /// further up there is more of these
  let older: [ChatID]
  /// how many were not read yet
  let unread: Int

  static func places(_ s: Soul, _ nav: Nav) -> [ChatRow] {
    var seen: Set<String> = []
    return Spot.all(s, nav).flatMap(\.rows).filter { !$0.body.pane.isEmpty && seen.insert($0.body.session).inserted }
  }
  init?(_ soul: Soul?, _ nav: Nav) {
    guard let soul else { return nil }
    self.soul = soul
    places = Self.places(soul, nav)
    guard places.count > 1 else { return nil }
    let all = places.map { (chat: $0.id, c: nav.store.conversation($0.id)) }
    unread = all.count { $0.c.phase == .loading }
    // Of a chat with more above nothing is known before its first line. The others end there, too: else something would be missing without a word
    let floors = all.compactMap { x in x.c.hasOlder ? x.c.messages.lazy.compactMap(\.at).first.map { (x.chat, $0) } : nil }, floor = floors.map(\.1).max()
    older = floors.filter { $0.1 == floor }.map(\.0)
    var lines: [(m: Message, chat: ChatID, at: Date)] = [], seen: Set<String> = []
    for x in all {
      var before = Date.distantPast
      for (i, m) in x.c.messages.enumerated() {
        // (what has no time of its own stands with what follows it, or else with what came before)
        let at = m.said ?? m.at ?? x.c.messages[i...].lazy.compactMap(\.at).first ?? before
        before = at
        if let floor, at < floor { continue }
        var m = m
        if m.author == .note { m.id += "·" + x.chat }
        // (a worktree's conversation may begin as a copy of another one: that part stands there once)
        if seen.insert(m.id).inserted { lines.append((m, x.chat, at)) }
      }
    }
    var out: [EveryRow] = []
    for l in lines.enumerated().sorted(by: { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }).map(\.element) {
      if l.m.author == .me, Transcript.scope(l.m.text) != nil,
         let i = out.indices.suffix(40).last(where: { out[$0].row.message.author == .me && out[$0].row.message.text == l.m.text && abs(out[$0].at.timeIntervalSince(l.at)) < 180 && !out[$0].chats.contains(l.chat) }) { out[i].chats.append(l.chat); continue }
      let last = out.last, isNewDay = last.map { !Calendar.current.isDate($0.at, inSameDayAs: l.at) } ?? true
      let isHead = last == nil || isNewDay || last!.chats != [l.chat] || last!.row.message.author != l.m.author || l.at.timeIntervalSince(last!.at) > 900
      if isHead, !out.isEmpty { out[out.count - 1].row.last = true }
      out.append(EveryRow(row: LaneRow(message: l.m, first: isHead || !l.m.steps.isEmpty, last: false, stamp: isNewDay && l.at > .distantPast ? l.at : nil, isNew: false), chats: [l.chat], at: l.at, isHead: isHead))
    }
    if !out.isEmpty { out[out.count - 1].row.last = true }
    rows = out
  }
  /// "m5", "black, white"
  func at(_ r: EveryRow) -> String { r.chats.compactMap { id in places.first { $0.id == id }.map { Here.spot($0.body, soul) } }.joined(separator: ", ") }
  func place(_ id: ChatID) -> ChatRow? { places.first { $0.id == id } }

  /// Reads all of them for as long as somebody looks, each by itself: a computer that takes long holds up nobody. One at work every two seconds and the others now and
  /// then; where nothing is new that costs a line
  static func follow(_ ids: [ChatID], _ nav: Nav) async {
    ids.forEach { nav.store.widen($0) }
    await withTaskGroup(of: Void.self) { g in
      for id in ids {
        g.addTask { @MainActor in
          var last = Date.distantPast
          while !Task.isCancelled {
            if nav.store.isFront, Date.now.timeIntervalSince(last) > Thrift.shared.wait(nav.store.chat(id)?.state.isWorking == true || Casts.shared.last.map { $0.at.timeIntervalSinceNow > -60 } == true ? 1.5 : 9) { await nav.store.sync(id); nav.store.markRead(id); last = .now }
            try? await Task.sleep(for: .seconds(1))
          }
        }
      }
    }
  }
  /// what was sent to all of them a moment ago, until it stands in their transcripts
  func onItsWay() -> Cast? {
    guard let c = Casts.shared.last, c.at.timeIntervalSinceNow > -45, Set(c.to).isSubset(of: Set(places.map(\.id))), !rows.suffix(30).contains(where: { $0.row.message.author == .me && $0.at > c.at.addingTimeInterval(-20) && Transcript.hand($0.row.message.text).1.hasSuffix(c.text) }) else { return nil }
    return c
  }
}

extension Nav {
  /// one oracle in all its places. The chat one talked in last is the open one meanwhile: its field holds what is written
  func goAll(_ s: Soul) {
    let all = Everywhere.places(s, self)
    guard all.count > 1, let first = all.max(by: { $0.talked < $1.talked }) else { return open(s) }
    if Here.board.soul(of: chat)?.id != s.id { go(first.id) }
    #if os(iOS)
    isInChat = true
    #endif
    page = .all
    scroller.reset()
  }
  func isAll(_ s: Soul) -> Bool { page == .all && Here.board.soul(of: chat)?.id == s.id }
}
