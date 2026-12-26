import OracleCore
import OracleKit
import SwiftUI

extension OracleStore {
  /// purrbot cannot be reached: an answer or an order given now would not arrive. Words typed now do, they wait in line
  var isOffline: Bool { if case .offline = connection { true } else { false } }
}

extension Chat {
  /// nobody has said a word to it yet. purrbot calls that asleep too, but there is nothing to wake
  var isNew: Bool { session == nil && last == nil && kind != .group }
  var isAsleep: Bool { state == .asleep && session != nil }
}

/// who speaks, and whom a line in a list is about
@MainActor enum Who {
  /// a topic speaks as its oracle, a running session as the oracle whose folder it runs in
  static func name(_ c: Chat, _ store: OracleStore) -> String {
    c.kind == .topic ? c.parent.flatMap { store.chat($0)?.name } ?? Say.name(c) : Say.speaker(c)
  }
  /// "solis-oracle": the folder without its owner, for narrow places
  static func folder(_ p: Place) -> String { p.folder.split(separator: "/").last.map(String.init) ?? p.folder }
  /// for a list where the place is not clear: "Solis · ค่าไฟเดือนธันวา"
  static func title(_ c: Chat, _ store: OracleStore) -> String { c.kind == .topic ? name(c, store) + " · " + Say.name(c) : Say.name(c) }
  static func team(_ c: Chat, _ store: OracleStore) -> String? { c.team.flatMap { t in store.teams.first { $0.id == t }?.name } }
}

@MainActor enum RowWords {
  /// line 2: what it is for
  static func about(_ c: Chat, _ store: OracleStore) -> String {
    switch c.kind {
    case .topic: c.parent.flatMap { store.chat($0)?.name }.map { L("เรื่องกับ \($0)", "Topic with \($0)") } ?? ""
    case .group: ([L("\(c.members.count) oracle", "\(c.members.count) oracles")] + c.members.prefix(4).map(\.name)).joined(separator: " · ")
    case .session: c.place?.folder ?? ""
    default: c.about ?? ""
    }
  }
  /// how it is, where there are no last words to show
  static func state(_ c: Chat) -> String { c.isNew ? L("ยังไม่ได้คุยกัน", "No messages yet") : c.isAsleep ? L("หลับอยู่", "Asleep") : Say.state(c) }
  /// a row as one sentence: who, how it stands, its last words, when
  static func spoken(_ c: Chat, _ store: OracleStore) -> String {
    var parts = [Who.title(c, store)]
    if c.needsYou { parts.append(L("รอคุณตอบ", "waiting for you")) }
    else if c.state == .failed { parts.append(L("ตอบไม่ได้", "could not answer")) }
    else if case .working = c.state { parts.append(L("กำลังทำงาน", "at work")) }
    else if c.unread { parts.append(L("ข้อความใหม่ \(max(1, c.news))", c.news > 1 ? "\(c.news) new messages" : "new message")) }
    else if c.isAsleep { parts.append(L("หลับอยู่", "asleep")) }
    let line = c.last == nil && Say.line(c).tone == .plain ? c.isNew ? state(c) : "" : Say.line(c).text
    if !line.isEmpty { parts.append(line) }
    if c.queued > 0 { parts.append(L("\(c.queued) ข้อความรอส่ง", "\(c.queued) waiting to go out")) }
    if c.muted { parts.append(L("ปิดการแจ้งเตือน", "muted")) }
    let when = Say.time(c.at)
    if !when.isEmpty { parts.append(when) }
    return parts.joined(separator: ", ")
  }
}

/// what the list shows: everyone, one team, or what runs on the computer (Nav has one name for it, so Fleet borrows one)
@MainActor enum Scope {
  static let fleet = "~fleet"
  static func pick(_ id: String?, _ nav: Nav) { nav.team = nav.team == id ? nil : id; nav.words = "" }
  /// everything that belongs to a team: its bots and its groups
  static func chats(of t: Team, _ store: OracleStore) -> [Chat] { store.chats.values.filter { t.bots.contains($0.id) || ($0.kind == .group && $0.team == t.id) } }
}
