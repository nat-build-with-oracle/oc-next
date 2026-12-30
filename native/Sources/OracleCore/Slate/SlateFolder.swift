#if os(macOS)
import CryptoKit
import Foundation

// How an oracle puts something on its canvas: it is a folder, and any shell can do it.
//   ~/.config/oc-next/canvas/pigment-oracle/k3f7/row.json, sun.png …     a row. Without row.json: all PNG and JPEG in it, by name
//   ~/.config/oc-next/canvas/pigment-oracle/k3f7a.txt                    a line under that thing. The same file name again: another version. Folder gone: taken down
// `desk canvas` writes this very folder, so there is one way in, and this is the only code that reads it. What is through is thrown away only where the command made it (copies of its own);
// what a shell has put there is its own to take away.

/// row.json
struct SlateFile: Decodable {
  struct Thing: Decodable { var file, title, say, link, words, tile: String?, list: [Line]? }
  struct Line: Decodable {
    var line: SlateLine
    private enum Key: String, CodingKey { case words, done }
    init(from d: Decoder) throws {
      if let s = try? d.singleValueContainer().decode(String.self) { line = SlateLine(words: s); return }
      let c = try d.container(keyedBy: Key.self)
      line = SlateLine(words: try c.decode(String.self, forKey: .words), done: try c.decodeIfPresent(Bool.self, forKey: .done))
    }
  }
  var title, say, ask, chat, by: String?, things: [Thing]?
}

public enum SlateFolder {
  public static func root(_ files: Files) -> URL { files.folder.appending(path: "canvas") }
  /// in the row.json of a row that the command laid down
  public static let maker = "desk canvas"
  /// a file that lies there itself, and is none of those behind a link
  private static func plain(_ u: URL) -> (size: Int, at: Double)? { plain(u.path) }
  private static func plain(_ path: String) -> (size: Int, at: Double)? {
    var s = stat()
    guard lstat(path, &s) == 0, s.st_mode & S_IFMT == S_IFREG else { return nil }
    return (Int(s.st_size), Double(s.st_mtimespec.tv_sec) * 1000 + Double(s.st_mtimespec.tv_nsec / 1_000_000))
  }
  private static func isDirectory(_ path: String) -> Bool { var s = stat(); return lstat(path, &s) == 0 && s.st_mode & S_IFMT == S_IFDIR }
  /// as they come: this is asked every four seconds
  private static func listed(_ path: String) -> [String] { seen(path) ?? [] }
  /// nil: it cannot be read at this moment, which does not mean that nothing is there. A folder that does not exist is an empty one
  private static func seen(_ path: String) -> [String]? {
    do { return try FileManager.default.contentsOfDirectory(atPath: path).filter { !$0.hasPrefix(".") } } catch {
      return (error as? CocoaError)?.code == .fileReadNoSuchFile ? [] : nil
    }
  }
  private static func names(_ u: URL) -> [String] { listed(u.path).sorted { $0.localizedStandardCompare($1) == .orderedAscending } }
  private static func sum(_ s: String) -> String { SHA256.hash(data: Data(s.utf8)).prefix(8).reduce(into: "") { out, b in if b < 16 { out += "0" }; out += String(b, radix: 16) } }
  /// what is in a row's folder, without reading it; and when that changed last
  static func sign(_ row: URL) -> (sign: String, at: Double, last: Double) { sign(path: row.path) }
  private static func sign(path home: String) -> (sign: String, at: Double, last: Double) {
    let all = listed(home).sorted().prefix(200).compactMap { n in plain(home + "/" + n).map { (n, $0) } }
    var s = stat()
    let made = stat(home, &s) == 0 ? Double(s.st_birthtimespec.tv_sec) * 1000 : Note.now
    return (sum(all.map { "\($0) \($1.size) \($1.at)" }.joined(separator: "\n")), made, all.map(\.1.at).max() ?? 0)
  }
  /// the lines that stand beside the rows, by the id of their thing. wanted: only those of things that lie there, for an old one may have been left behind
  static func lines(_ of: URL, _ names: [String]? = nil, wanted: ((String) -> Bool)? = nil) -> [String: String] {
    Dictionary((names ?? listed(of.path)).filter { $0.hasSuffix(".txt") && wanted?(String($0.dropLast(4))) != false }.prefix(300).compactMap { n in
      let u = of.appending(path: n)
      guard let p = plain(u), p.size <= 4000, let d = try? Data(contentsOf: u), let t = try? Slate.clean(String(decoding: d, as: UTF8.self), Slate.line, "a line", strict: false) else { return nil }
      return (String(n.dropLast(4)), t)
    }) { a, _ in a }
  }

  /// One row out of its folder. was: how it stands there now; among: all others. strict: a command waits for the answer, and hears what is wrong with it
  static func read(_ row: URL, id: String, of: String, was: SlateRow?, among: some Collection<SlateRow>, lines: [String: String], pictures: URL, strict: Bool, chat: String? = nil) throws -> SlateRow {
    let (sign, made, _) = sign(row), json = row.appending(path: "row.json"), now = Note.now
    var f = SlateFile()
    if let p = plain(json) {
      guard p.size <= 100_000, let d = try? Data(contentsOf: json) else { throw SlateNo("row.json is too long") }
      do { f = try JSONDecoder().decode(SlateFile.self, from: d) } catch { throw SlateNo("row.json is not as it should be: {\"title\":…,\"things\":[{\"file\":\"a.png\"}]}") }
    }
    let there = names(row).filter { n in [".png", ".jpg", ".jpeg"].contains { n.lowercased().hasSuffix($0) } }
    var given = f.things ?? there.map { SlateFile.Thing(file: $0) }
    guard !given.isEmpty else { throw SlateNo("there is nothing in it: a row has 1 to \(Slate.things) things") }
    if given.count > Slate.things { if strict { throw SlateNo("a row has at most \(Slate.things) things") }; given = Array(given.prefix(Slate.things)) }
    var r = SlateRow(id: id, of: of, at: was.flatMap { $0.isGone == true ? nil : $0.at } ?? (strict ? now : min(now, made)))
    if r.at < now - Slate.days * 86_400_000 { throw SlateNo("it lies there for more than \(Int(Slate.days)) days") }
    r.title = try Slate.clean(f.title, Slate.title, "a title", strict: strict)
    r.say = try Slate.clean(f.say, Slate.line, "a line", strict: strict)
    r.ask = try Slate.clean(f.ask, Slate.ask, "a question", strict: strict)
    r.chat = (chat ?? f.chat ?? was?.chat).flatMap { Scripts.isSession($0) ? $0 : nil }
    (r.sign, r.raised, r.changed) = (sign, was?.isGone == true ? nil : was?.raised, max(now, (was?.changed ?? 0) + 1))
    // (before any picture is read)
    if let why = Slate.no(r, among: among) { throw SlateNo(why, passes: true) }
    // a thing is known by the name of its file, else by where it stands; a new one gets the next letter
    let old = was?.things ?? []
    var used: Set<String> = [], n = 0
    func name(_ t: SlateFile.Thing, _ i: Int) -> (String, SlateThing?) {
      if let o = old.first(where: { !used.contains($0.id) && (t.file != nil ? $0.file == t.file : !$0.isPicture && $0.file == nil) }) { used.insert(o.id); return (o.id, o) }
      let taken = Set(old.map(\.id)).union(used)
      while taken.contains(id + SlateRow.letter(n)) { n += 1 }
      let new = id + SlateRow.letter(n)
      used.insert(new)
      return (new, nil)
    }
    for (i, g) in given.enumerated() {
      let (tid, before) = name(g, i)
      var t = SlateThing(id: tid)
      t.title = try Slate.clean(g.title, Slate.title, "a name", strict: strict)
      t.say = try lines[tid] ?? Slate.clean(g.say, Slate.line, "a line", strict: strict)
      t.link = try Slate.address(g.link, strict: strict)
      if let file = g.file {
        guard !file.isEmpty, !file.contains("/"), !file.hasPrefix("."), let p = plain(row.appending(path: file)) else { throw SlateNo("there is no picture \(PluginText.short(file)) in this row") }
        guard p.size <= SlatePictures.heaviest, let d = try? Data(contentsOf: row.appending(path: file)) else { throw SlateNo("\(PluginText.short(file)) has more than 20 MB") }
        let v = try autoreleasepool { try SlatePictures.take(d, in: pictures) }
        (t.file, t.sum, t.w, t.h, t.was) = (file, v.sum, v.w, v.h, before?.was)
        if let b = before, let s = b.sum, s != v.sum { t.was = Array(([SlateVersion(sum: s, w: b.w ?? 1, h: b.h ?? 1)] + (b.was ?? []).filter { $0.sum != v.sum }).prefix(Slate.versions)) }
      } else if let l = g.list {
        guard !l.isEmpty, !strict || l.count <= Slate.lines else { throw SlateNo("a list has 1 to \(Slate.lines) lines") }
        t.list = try l.prefix(Slate.lines).compactMap { x in try Slate.clean(x.line.words, Slate.item, "a line of a list", strict: strict).map { SlateLine(words: $0, done: x.line.done == true ? true : nil) } }
        if t.list!.isEmpty { throw SlateNo("a list without words") }
      } else if let w = try Slate.clean(g.words, Slate.words, "a few words", strict: strict, lines: 12) { t.words = w }
      else { throw SlateNo(g.tile != nil ? "a tile cannot lie on a canvas yet" : "a thing is a file, words or a list") }
      r.things.append(t)
    }
    if r.ask != nil, !(2...4).contains(r.things.count) || !r.things.allSatisfy(\.isPicture) { throw SlateNo("a question stands over 2 to 4 pictures") }
    return r
  }

  /// `desk canvas off` takes single things out of a row: they go from its folder, too
  public static func without(_ rows: [SlateRow], in root: URL) throws {
    for r in rows where r.isGone != true {
      let home = root.appending(path: r.of).appending(path: r.id), json = home.appending(path: "row.json")
      if let d = try? Data(contentsOf: json), var o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let all = o["things"] as? [[String: Any]] {
        // (what has no file is told by its words)
        o["things"] = all.filter { t in r.things.contains { x in t["file"] as? String == x.file && (x.file != nil || t["words"] as? String == x.words && (t["list"] == nil) == (x.list == nil)) } }
        do { try JSONSerialization.data(withJSONObject: o, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]).write(to: json, options: .atomic) } catch { throw SlateNo("the disk did not take it") }
      }
      for n in names(home) where [".png", ".jpg", ".jpeg"].contains(where: { n.lowercased().hasSuffix($0) }) && !r.things.contains(where: { $0.file == n }) { try? FileManager.default.removeItem(at: home.appending(path: n)) }
    }
  }
  public static func sign(of r: SlateRow, in root: URL) -> String { sign(root.appending(path: r.of).appending(path: r.id)).sign }

  /// What became of all folders since the last look: new rows, changed ones, and those that are gone. Where nothing changed only names and times are looked at. vain: rows that
  /// were no good, as they were then
  static func look(_ root: URL, known: [String: SlateRow], pictures: URL, vain: inout [String: String]) -> [SlateRow] {
    var all = known, out: [SlateRow] = []
    func set(_ r: SlateRow) { all[r.key] = r; out.append(r) }
    // (the same folder may come back)
    func away(_ r: SlateRow) { var g = r.gone(); g.sign = ""; set(g) }
    guard let names = seen(root.path) else { return [] }
    let there = names.filter { Slate.isFolder($0) && isDirectory(root.path + "/" + $0) }.sorted()
    for of in there.prefix(300) {
      let home = root.appending(path: of)
      guard let inside = seen(home.path) else { continue }
      let path = home.path + "/", rows = inside.filter { !$0.hasSuffix(".txt") && Slate.isRow($0) && isDirectory(path + $0) }.sorted(), has = Set(rows)
      // (a line of a thing that is read just now belongs to a row that is there)
      let lines = lines(home, inside) { t in has.contains { t.hasPrefix($0) } || known.values.contains { r in r.of == of && r.isMine == true && t.hasPrefix(r.id) } }
      for id in rows {
        let key = SlateRow.key(of, id), was = all[key], s = sign(path: path + id)
        // (it was taken down, or fell off. The command's own copy goes, too; what somebody else has put there stays, and is passed over)
        if let was, was.isGone == true, was.sign == s.sign {
          if vain[key] != s.sign, let u = Optional(home.appending(path: id)), let d = try? Data(contentsOf: u.appending(path: "row.json")), (try? JSONDecoder().decode(SlateFile.self, from: d))?.by == maker { try? FileManager.default.removeItem(at: u) } else { vain[key] = s.sign }
          continue
        }
        if was?.isMine == true || was?.sign == s.sign || vain[key] == s.sign { continue }
        let u = home.appending(path: id)
        // (somebody is still copying. A file may also come from a clock that is ahead)
        if abs(Note.now - s.last) < 900 { continue }
        do { set(try read(u, id: id, of: of, was: was, among: Array(all.values), lines: lines, pictures: pictures, strict: false)) } catch let e as SlateNo {
          // (a second question waits until the first one is answered, and the twenty-first row for its hour)
          if !e.passes { vain[key] = s.sign }
        } catch { vain[key] = s.sign }
      }
      for r in all.values where r.of == of && r.isGone != true && r.from == nil {
        if r.isMine != true, r.sign != nil, !has.contains(r.id) { away(r); continue }
        var now = r
        for i in now.things.indices { if let l = lines[now.things[i].id] { now.things[i].say = l } else if r.isMine == true { now.things[i].say = nil } }
        if now.things != r.things { now.changed = max(Note.now, r.changed + 1); set(now) }
      }
    }
    // a whole canvas may be gone
    for r in all.values where r.isGone != true && r.isMine != true && r.sign != nil && r.from == nil && !r.of.isEmpty && !there.contains(r.of) { away(r) }
    return out
  }
}
#endif
