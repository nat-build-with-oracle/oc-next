import Foundation

// The canvas of an oracle: what it made and wants the person to see, in rows, the newest first; and one of the person's own. (Canvas is SwiftUI's word, so it is Slate in the
// code.) They lie in canvases.json beside the notes. An oracle puts its rows into a folder (SlateFolder.swift), and that is all it can say: no place, no size (SlateLayout.swift).
// What the person did with a row stands beside it in a part of its own, so neither of them can undo what the other has said.

/// another version of a thing in the same place: the picture that was there before
public struct SlateVersion: Codable, Equatable, Sendable { public var sum: String, w: Double, h: Double; public init(sum: String, w: Double, h: Double) { (self.sum, self.w, self.h) = (sum, w, h) } }
public struct SlateLine: Codable, Equatable, Sendable { public var words: String, done: Bool?; public init(words: String, done: Bool? = nil) { (self.words, self.done) = (words, done) } }

/// one thing: a picture (perhaps of a page, with its address), a few words, or a small list
public struct SlateThing: Codable, Identifiable, Equatable, Sendable {
  /// its row and a letter: "k3f7b"
  public var id: String
  /// a picture: the sum of the file it came from names our two copies (SlatePictures.swift). How large it was, in points
  public var sum: String?, w: Double?, h: Double?
  /// its name in the row's folder: the same name again is another version of it
  public var file: String?
  public var title: String?
  /// what the oracle says under it
  public var say: String?
  /// "https://…": shown in plain words, never loaded
  public var link: String?
  public var words: String?, list: [SlateLine]?
  /// the pictures before this one, the last of them first
  public var was: [SlateVersion]?
  public init(id: String) { self.id = id }
  public var isPicture: Bool { sum != nil }
  /// width by height. Of a very long page only the head is shown
  public var aspect: Double { guard let w, let h, w > 0, h > 0 else { return 1 }; return max(w / h, 1 / 2.2) }
  /// all its pictures, the first one first
  public var versions: [SlateVersion] { (was ?? []).reversed() + (sum.map { [SlateVersion(sum: $0, w: w ?? 1, h: h ?? 1)] } ?? []) }
}

/// a word of the person about one thing, and where they pointed, in parts of the picture's width and height. Another version lies there: it is no longer shown
public struct SlateSaid: Codable, Equatable, Sendable {
  public var words: String, at: [[Double]]?, sum: String?
  public init(words: String, at: [[Double]]? = nil, sum: String? = nil) { (self.words, self.at, self.sum) = (words, at, sum) }
}
/// something the oracle has to hear in its chat and has not heard yet: the words, and the picture that goes along, with the ring
public struct SlateOwed: Codable, Equatable, Sendable {
  public var words: String, sum: String?, at: [[Double]]?
  /// which one of the drafts it is about. A later choice takes its place
  public var isChoice: Bool?
  /// Somebody sends it since then, in this process. It stays here until it got there: if the app ends meanwhile, nothing is lost
  public var claimed: Double?, by: Int32?
  /// It may have got there, and nobody knows: since then its chat is asked, and it does not simply go out again. stuck: that did not tell either, and the person has to say
  public var unsure: Double?, stuck: Bool?
  public init(words: String, sum: String? = nil, at: [[Double]]? = nil, isChoice: Bool? = nil) { (self.words, self.sum, self.at, self.isChoice) = (words, sum, at, isChoice) }
}
/// what the person did with a row
public struct SlateMine: Codable, Equatable, Sendable {
  /// the thing they took; or none of them, and why ("": without a word)
  public var took: String?, none: String?
  /// by the id of the thing
  public var said: [String: SlateSaid]?
  /// the row as it was at this time was on the screen
  public var seen: Double?
  /// carried to the top, at this time; taken down
  public var top: Double?, isDown: Bool?
  public var owed: [SlateOwed]?
  /// when any of this changed last: the later one counts
  public var touched: Double = 0
  public init() {}
}

public struct SlateRow: Codable, Identifiable, Equatable, Sendable {
  /// "k3f7"
  public var id: String
  /// whose canvas: the last part of the oracle's id, "pigment-oracle", as its folder is called; "": the person's own
  public var of: String
  /// the person put it there
  public var isMine: Bool?
  public var title: String?, say: String?
  /// "Which one?": the pictures are drafts, and one of them is to be taken
  public var ask: String?
  public var things: [SlateThing]
  /// the session that put it, as Claude Code calls it: that chat hears what the person does
  public var chat: String?
  /// when it was put, brought to the front by the oracle, and changed last. ms
  public var at: Double, raised: Double?, changed: Double
  /// taken down by the oracle, or it fell off
  public var isGone: Bool?
  /// what its folder was like when it was read; and on which computer that folder is (nil: this one)
  public var sign: String?, from: String?
  public var mine: SlateMine?
  public init(id: String, of: String, things: [SlateThing] = [], at: Double = Note.now) { (self.id, self.of, self.things, self.at, self.changed) = (id, of, things, at, at) }

  public var key: String { Self.key(of, id) }
  public static func key(_ of: String, _ id: String) -> String { of + "/" + id }
  public var isShown: Bool { isGone != true && mine?.isDown != true && !things.isEmpty }
  /// it waits for the person
  public var waits: Bool { isShown && ask != nil && mine?.took == nil && mine?.none == nil }
  public var isNew: Bool { isShown && isMine != true && changed > mine?.seen ?? 0 }
  public var took: Int? { mine?.took.flatMap { t in things.firstIndex { $0.id == t } } }
  public static func letter(_ i: Int) -> String { String(UnicodeScalar(UInt8(97 + min(25, i)))) }
  /// "B"
  /// (the one it was put with: it keeps it when another draft is taken down)
  public func letter(of thing: String) -> String? { things.contains { $0.id == thing } ? thing.last.map { $0.uppercased() } : nil }
  public func said(_ t: SlateThing) -> SlateSaid? { mine?.said?[t.id].flatMap { $0.sum == t.sum ? $0 : nil } }
}

public struct SlateBook: Codable, Equatable, Sendable { public var rows: [String: SlateRow] = [:]; public init() {} }

public enum Slate {
  /// letters of a title, a line, a question, a few words, one line of a list; things in a row and lines in a list
  public static let title = 60, line = 200, ask = 60, words = 400, item = 80, things = 6, lines = 8
  /// things on a canvas, days they stay, rows an oracle puts in an hour, versions that stay behind one
  public static let most = 30, days = 30.0, hourly = 20, versions = 3
  // (by hand: a pattern costs fifty times as much, and these are asked of every folder every four seconds)
  static func isFolder(_ s: String) -> Bool { isName(s, 81) { (97...122).contains($0) || $0 == 46 } }
  static func isRow(_ s: String) -> Bool { isName(s, 24) { (97...122).contains($0) || (65...90).contains($0) } }
  /// letters as told, digits, - and _, and the first one is no sign
  private static func isName(_ s: String, _ most: Int, _ letter: (UInt8) -> Bool) -> Bool {
    let all = s.utf8, isDigit = { (c: UInt8) in (48...57).contains(c) }
    guard let first = all.first, all.count <= most, isDigit(first) || letter(first) && first != 46 else { return false }
    return all.allSatisfy { isDigit($0) || letter($0) || $0 == 45 || $0 == 95 }
  }
  /// "demo-co/pigment-oracle" has its canvas in "pigment-oracle"
  public static func folder(of soul: String) -> String? { let f = (soul as NSString).lastPathComponent.lowercased(); return isFolder(f) ? f : nil }
  /// a name for a new row, without letters that look like others
  public static func fresh() -> String { String((0..<4).map { _ in "abcdefghjkmnpqrstuvwxyz23456789".randomElement()! }) }

  /// Of a row that is there on both sides the later word of the oracle counts, and by itself the later word of the person
  public static func merge(_ a: [String: SlateRow], _ b: [SlateRow]) -> [String: SlateRow] {
    b.reduce(into: a) { all, new in
      guard var now = all[new.key] else { all[new.key] = new; return }
      let mine = (new.mine?.touched ?? 0) > (now.mine?.touched ?? 0) ? new.mine : now.mine
      if new.changed > now.changed { now = new }
      // (what lay there is through: under the same name something else may lie one day)
      now.mine = now.isGone == true ? nil : mine
      all[new.key] = now
    }
  }
  /// What falls off: over thirty things, or after thirty days, what was put first. Never what waits for the person, what they carried to the top, or what their word still has to
  /// go out about, and nothing of their own canvas. (Its name stays for as long, so that its folder does not bring it back)
  public static func tidy(_ all: [String: SlateRow], now: Double = Note.now) -> [String: SlateRow] {
    let old = now - days * 86_400_000
    var out = all.filter { $0.value.isGone != true || $0.value.changed > old }
    // (what the person took down can be had back for a moment, and is gone after a day)
    for r in out.values where r.isGone != true && r.mine?.isDown == true && (r.mine?.touched ?? 0) < now - 86_400_000 { out[r.key] = r.gone(now) }
    for (of, rows) in Dictionary(grouping: out.values, by: \.of) where !of.isEmpty {
      var n = 0
      for r in rows.filter(\.isShown).sorted(by: { ($0.waits ? 1 : 0, $0.at, $0.id) > ($1.waits ? 1 : 0, $1.at, $1.id) }) {
        n += r.things.count
        if !r.waits, r.mine?.top == nil, r.mine?.owed == nil, n > most || max(r.at, r.raised ?? 0) < old { out[r.key] = r.gone(now) }
      }
    }
    return out
  }
  /// As they stand on a canvas: what waits for the person, what they carried to the top, and then the newest first
  public static func rows(_ all: some Collection<SlateRow>, of: String) -> [SlateRow] {
    func place(_ r: SlateRow) -> (Int, Double, String) { (r.waits ? 2 : r.mine?.top != nil ? 1 : 0, r.waits ? r.at : r.mine?.top ?? max(r.at, r.raised ?? 0), r.id) }
    return all.filter { $0.of == of && $0.isShown }.sorted { place($0) > place($1) }
  }
  /// may it lie there, beside the others? nil: yes
  static func no(_ r: SlateRow, among all: some Collection<SlateRow>, now: Double = Note.now) -> String? {
    if r.ask != nil, let q = all.first(where: { $0.of == r.of && $0.id != r.id && $0.waits }) { return "a question waits there already: \(q.id)\(q.title.map { " “\($0)”" } ?? ""). \(q.chat != nil && q.chat == r.chat ? "Take it down first if it is through" : "It is of another session of yours: leave it, and put this one without --ask, or later")" }
    guard !all.contains(where: { $0.key == r.key && $0.isGone != true }) else { return nil }
    return all.count { $0.of == r.of && $0.isMine != true && $0.at > now - 3_600_000 } >= hourly ? "\(hourly) rows an hour, no more: put side by side what belongs together, or give one another version with swap" : nil
  }
}
extension SlateRow {
  public func gone(_ now: Double = Note.now) -> SlateRow { var r = self; (r.isGone, r.things, r.mine, r.changed) = (true, [], nil, max(now, changed + 1)); return r }
}

/// Words of an oracle, as they may stand on the screen: one line, nothing invisible
/// passes: it may lie there later
public struct SlateNo: Error { public let why: String, passes: Bool; public init(_ s: String, passes: Bool = false) { (why, self.passes) = (s, passes) } }
extension Slate {
  /// strict: too long is refused, and whoever wrote it says it shorter. Else it is cut
  static func clean(_ s: String?, _ most: Int, _ what: String, strict: Bool, lines: Int = 1) throws -> String? {
    guard let s else { return nil }
    let t = PluginText.clean(s, most: most * 4, lines: lines).text.trimmingCharacters(in: .whitespacesAndNewlines)
    if t.isEmpty { return nil }
    guard t.count > most else { return t }
    if strict { throw SlateNo("\(what) has at most \(most) letters, this one has \(t.count)") }
    return t.prefix(most - 1) + "…"
  }
  /// an address that can be shown as it is: https, a name in plain letters, nobody's password
  static func address(_ s: String?, strict: Bool) throws -> String? {
    guard let s, !s.isEmpty else { return nil }
    if s.utf8.count <= 300, s.utf8.allSatisfy({ $0 > 32 && $0 < 127 }), let u = URLComponents(string: s), u.scheme?.lowercased() == "https", let h = u.host, h.contains("."), u.user == nil, u.password == nil, u.url != nil { return s }
    if strict { throw SlateNo("a link is an https address in plain letters, of at most 300") }
    return nil
  }
}

// ── what the oracle hears, and what stands in its chat ──
/// The words that go into the oracle's chat, as every message of the person does, with a mark in front that says which thing is meant
public enum SlateSays {
  private static func name(_ t: SlateThing) -> String { t.title.map { " “\($0.replacing(":", with: " ").replacing("]", with: ")").replacing("“", with: "’").replacing("”", with: "’"))”" } ?? "" }
  /// before: the letter it was told before
  public static func takes(_ r: SlateRow, _ t: SlateThing, before: String?, thai: Bool) -> String {
    let l = r.letter(of: t.id) ?? "?"
    if let before, before != l { return "[canvas \(t.id)] " + (thai ? "เปลี่ยนเป็น \(l) แทน \(before)" : "\(l) instead of \(before)") }
    return "[canvas \(t.id)] " + (thai ? "เอา \(l)\(name(t))" : "I take \(l)" + (t.title == nil ? "" : ",") + name(t))
  }
  public static func none(_ r: SlateRow, _ why: String, thai: Bool) -> String { "[canvas \(r.id)] " + (thai ? "ไม่เอาสักอัน" : "None of them") + (why.isEmpty ? "" : ": " + why) }
  /// version: which one it is about, when that is not the newest
  public static func says(_ t: SlateThing, _ words: String, ringed: Bool, version: Int? = nil, thai: Bool = false) -> String { "[canvas \(t.id)\(name(t))] " + (version.map { about($0, thai) } ?? "") + (ringed ? "1: " : "") + words }
  static func about(_ version: Int, _ thai: Bool) -> String { thai ? "แบบที่ \(version): " : "Version \(version): " }
  public static func puts(_ t: SlateThing, thai: Bool) -> String { "[canvas \(t.id)\(name(t))] " + (thai ? "วางรูปนี้ไว้บนกระดานของคุณ" : "I put this on your canvas") }
  /// the mark at the beginning of such a message: which row or thing, and the words without it
  public static func read(_ s: String) -> (id: String, words: String)? {
    s.prefixMatch(of: /\[canvas ([A-Za-z0-9_-]{2,26})( “[^\]\n]{0,120}”)?\] ?/).map { (String($0.1), String(s[$0.range.upperBound...])) }
  }
}
