import Foundation
import SQLite3

/// where a message stands on its way (channel/APP.md)
/// dropped: a person took it out, or put it away
enum Stand: String, Codable, Sendable { case waits, given, heard, answered, givenUp, dropped }

/// one message from Discord, as it lies in the buffer
struct Mail: Identifiable, Equatable, Sendable {
  var bot: String, id: String, chat: String, text: String, who: String, room: String
  var stand = Stand.waits
  /// the piece it went out in, "K3F7Q2": what the oracle names when it answers. was: those before it, when it had to go out again
  var piece: String?, was: String?
  /// a person said: now
  var isNow = false
  /// its turn ended and no answer came
  var isQuiet = false
  /// when it came, and when it last went on: seconds since 1970
  var at: Double, moved: Double
}
struct Bot: Identifiable, Equatable, Sendable { var id: String, title: String, folder: String }

/// The buffer: every message until it is through, the bots, and the rules. What stands here outlives the app; nothing goes into a terminal before it is written down
final class Buffer: @unchecked Sendable {
  struct Trouble: Error { var words: String }
  private var db: OpaquePointer?
  private let lock = NSRecursiveLock()
  private static let copies = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

  init(_ file: URL) throws {
    guard sqlite3_open(file.path, &db) == SQLITE_OK else { throw Trouble(words: "the buffer cannot be opened") }
    try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    try run("pragma journal_mode = wal"); try run("pragma busy_timeout = 3000")
    try run("create table if not exists mail (bot text, id text, chat text, text text, who text, room text, stand text, piece text, was text, now integer, quiet integer, at real, moved real, primary key (bot, id))")
    try run("create index if not exists mail_stand on mail (stand, moved)")
    try run("create table if not exists bot (id text primary key, title text, folder text, at real, held integer, holder text)")
    try run("create table if not exists rule (bot text primary key, json text)")
  }
  deinit { sqlite3_close(db) }

  @discardableResult private func run(_ sql: String, _ values: [Any?] = []) throws -> [[String: Any]] {
    try lock.withLock {
      var s: OpaquePointer?
      guard sqlite3_prepare_v2(db, sql, -1, &s, nil) == SQLITE_OK else { throw Trouble(words: String(cString: sqlite3_errmsg(db))) }
      defer { sqlite3_finalize(s) }
      for (i, v) in values.enumerated() {
        let n = Int32(i + 1)
        switch v {
        case let v as String: sqlite3_bind_text(s, n, v, -1, Self.copies)
        case let v as Double: sqlite3_bind_double(s, n, v)
        case let v as Bool: sqlite3_bind_int(s, n, v ? 1 : 0)
        default: sqlite3_bind_null(s, n)
        }
      }
      var all: [[String: Any]] = []
      while true {
        switch sqlite3_step(s) {
        case SQLITE_ROW:
          var row: [String: Any] = [:]
          for c in 0..<sqlite3_column_count(s) {
            let k = String(cString: sqlite3_column_name(s, c))
            switch sqlite3_column_type(s, c) {
            case SQLITE_TEXT: row[k] = String(cString: sqlite3_column_text(s, c))
            case SQLITE_INTEGER, SQLITE_FLOAT: row[k] = sqlite3_column_double(s, c)
            default: break
            }
          }
          all.append(row)
        case SQLITE_DONE: return all
        default: throw Trouble(words: String(cString: sqlite3_errmsg(db)))
        }
      }
    }
  }
  /// all of it or nothing
  private func together(_ what: () throws -> Void) throws {
    try lock.withLock { try run("begin immediate"); do { try what(); try run("commit") } catch { _ = try? run("rollback"); throw error } }
  }

  // ── messages ──
  /// One that is there already stays as it is: the gateway gives a message again when the receipt did not reach it
  func add(_ m: Mail) throws {
    try run("insert or ignore into mail values (?, ?, ?, ?, ?, ?, 'waits', null, null, 0, 0, ?, ?)", [m.bot, m.id, m.chat, m.text, m.who, m.room, m.at, m.moved])
  }
  /// in the order in which they were written (numbers of 64 bits, as words: the longer one is the larger one)
  func mails(_ bot: String, _ stands: [Stand]) throws -> [Mail] {
    try run("select * from mail where bot = ? and stand in (\(stands.map { "'\($0.rawValue)'" }.joined(separator: ","))) order by length(id), id", [bot]).map(Self.mail)
  }
  /// by its number, or by any it had before: the oracle may answer the first one it heard
  func piece(_ p: String) throws -> [Mail] { try run("select * from mail where piece = ?1 or \(Self.had("?1")) order by length(id), id", [p]).map(Self.mail) }
  private static func had(_ n: String) -> String { "instr(' ' || coalesce(was, '') || ' ', ' ' || \(n) || ' ') > 0" }
  private static let keeps = "was = trim(coalesce(was, '') || ' ' || coalesce(piece, ''))"
  func count(_ s: Stand, since: Double) throws -> Int { Int(try run("select count(*) as n from mail where stand = ? and moved >= ?", [s.rawValue, since]).first?["n"] as? Double ?? 0) }
  /// written down before the words go out: whoever finds it later looks whether they arrived
  /// Gives back which of them it was in the end: a person may have taken one out in this moment
  func give(_ all: [Mail], as piece: String, at now: Double) throws -> [Mail] {
    try together { for m in all { try run("update mail set stand = 'given', piece = ?, quiet = 0, moved = ? where bot = ? and id = ? and stand = 'waits'", [piece, now, m.bot, m.id]) } }
    return try mails(all.first?.bot ?? "", [.given]).filter { $0.piece == piece }
  }
  /// (an answer may come while somebody looks whether the words were heard: what is answered stays so)
  func move(_ piece: String, to s: Stand, quiet: Bool = false, at now: Double) throws { try run("update mail set stand = ?1, quiet = ?2, now = 0, moved = ?3 where (piece = ?4 or \(Self.had("?4"))) and (?1 = 'answered' or stand in ('given', 'heard'))", [s.rawValue, quiet, now, piece]) }
  /// the words never arrived, or its usage limit came before it could answer: it waits again, in its old place
  func back(_ piece: String, at now: Double) throws { try run("update mail set stand = 'waits', \(Self.keeps), piece = null, quiet = 0, moved = ? where piece = ? and stand in ('given', 'heard')", [now, piece]) }
  func giveUp(_ m: Mail, at now: Double) throws { try run("update mail set stand = 'givenUp', now = 0, moved = ? where bot = ? and id = ? and stand = 'waits'", [now, m.bot, m.id]) }
  /// a person wants it sent again, and with it what went out in the same piece. It counts as new, or it would be given up at once
  func again(_ bot: String, _ id: String, at now: Double) throws {
    try run("update mail set stand = 'waits', \(Self.keeps), piece = null, quiet = 0, now = 0, at = ?1, moved = ?1 where bot = ?2 and (id = ?3 or piece in (select piece from mail where bot = ?2 and id = ?3 and piece is not null)) and (stand in ('givenUp', 'given') or quiet = 1)", [now, bot, id])
  }
  /// a person takes it out, or puts away one that got no answer. (An answer that comes all the same still finds its way)
  func drop(_ bot: String, _ id: String, at now: Double) throws { try run("update mail set stand = 'dropped', quiet = 0, now = 0, moved = ? where bot = ? and id = ? and stand != 'answered'", [now, bot, id]) }
  func hurry(_ bot: String) throws { try run("update mail set now = 1 where bot = ? and stand = 'waits'", [bot]) }
  /// what is through goes after a week
  func tidy(_ now: Double) throws { try run("delete from mail where stand in ('answered', 'givenUp', 'heard', 'dropped') and moved < ?", [now - 7 * 86400]) }
  private static func mail(_ r: [String: Any]) -> Mail {
    func s(_ k: String) -> String { r[k] as? String ?? "" }
    func d(_ k: String) -> Double { r[k] as? Double ?? 0 }
    return Mail(bot: s("bot"), id: s("id"), chat: s("chat"), text: s("text"), who: s("who"), room: s("room"), stand: Stand(rawValue: s("stand")) ?? .waits, piece: r["piece"] as? String, was: r["was"] as? String, isNow: d("now") == 1, isQuiet: d("quiet") == 1, at: d("at"), moved: d("moved"))
  }

  // ── bots and rules ──
  func bots() throws -> [Bot] { try run("select * from bot order by at").map { Bot(id: $0["id"] as? String ?? "", title: $0["title"] as? String ?? "", folder: $0["folder"] as? String ?? "") } }
  func register(_ b: Bot, at now: Double) throws { try run("insert into bot (id, title, folder, at) values (?, ?, ?, ?) on conflict do update set title = excluded.title, folder = excluded.folder", [b.id, b.title, b.folder, now]) }
  /// a name for a new bot: that of its folder, and with its owner where another one has it already
  func name(for folder: String) throws -> String {
    let parts = folder.split(separator: "/").suffix(2).map { String($0).replacingOccurrences(of: "[^A-Za-z0-9_-]", with: "-", options: .regularExpression) }
    let had = Set(try bots().filter { $0.folder != folder }.map(\.id)), last = parts.last ?? "bot"
    let all: [String] = [last, parts.joined(separator: "-")] + (2...99).map { "\(last.prefix(36))-\($0)" }
    return all.map { String($0.prefix(40)) }.first { !had.contains($0) } ?? UUID().uuidString
  }
  func hold(_ bot: String, _ on: Bool) throws { try run("update bot set held = ? where id = ?", [on, bot]) }
  func held() throws -> Set<String> { Set(try run("select id from bot where held = 1").compactMap { $0["id"] as? String }) }
  /// who had its last piece (Way.body)
  func holds(_ bot: String, _ who: String) throws { try run("update bot set holder = ? where id = ?", [who, bot]) }
  func holders() throws -> [String: String] { try run("select id, holder from bot where holder is not null").reduce(into: [:]) { all, r in if let k = r["id"] as? String { all[k] = r["holder"] as? String } } }
  /// "": the rule for everybody
  func rules() throws -> [String: Rule] {
    try run("select * from rule").reduce(into: [:]) { all, r in if let k = r["bot"] as? String, let j = r["json"] as? String { all[k] = try? JSONDecoder().decode(Rule.self, from: Data(j.utf8)) } }
  }
  /// nil: as everybody's
  func set(_ r: Rule?, for bot: String) throws {
    guard let r else { try run("delete from rule where bot = ?", [bot]); return }
    try run("insert or replace into rule values (?, ?)", [bot, String(decoding: try JSONEncoder().encode(r), as: UTF8.self)])
  }
}
