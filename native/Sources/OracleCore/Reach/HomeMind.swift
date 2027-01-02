import Foundation

// The notes of an oracle, found by what they mean: "why is my chat robot deaf" finds the note about the Discord bot that stopped hearing, in Thai as well as in English. A small model on this Mac turns words
// into numbers (embeddinggemma in Ollama, if the person has it); nothing goes anywhere else, and without it the search by words stays as it is (HomeFiles.swift). Notes are read while somebody waits for an
// answer and no longer. What is kept is the numbers, the paths and the days, in ~/.config/oc-next/meanings; the words themselves stay where they are.

/// what was found, and how far it has read. isThere: no: there is no such model on the Mac
public struct HomeMeant: Codable, Equatable, Sendable {
  public var papers: [HomePaper], read: Int, all: Int, isThere: Bool
  public init(papers: [HomePaper] = [], read: Int = 0, all: Int = 0, isThere: Bool = true) { (self.papers, self.read, self.all, self.isThere) = (papers, read, all, isThere) }
  /// one list out of two: who stands high in either stands high here. What has the very words keeps the place where they stand
  public static func blend(_ words: [HomePaper], _ meant: [HomePaper]) -> [HomePaper] {
    var score: [String: Double] = [:], first: [String: HomePaper] = [:]
    for (list, weight) in [(words, 0.7), (meant, 1.0)] { for (i, p) in list.enumerated() { score[p.path, default: 0] += weight / Double(12 + i); if first[p.path] == nil { first[p.path] = p } } }
    return first.values.sorted { (score[$0.path]!, $0.at, $0.path) > (score[$1.path]!, $1.at, $1.path) }.prefix(40).map { $0 }
  }
}

/// one note as its computer tells of it
struct NoteMark: Equatable { var path: String, at: Double, size: Int }

enum NoteWords {
  /// the parts a note is read in: its beginning, in at most four pieces. What stands between --- at the top is no sentence
  static func parts(_ text: String) -> [String] {
    var t = Substring(text)
    if t.hasPrefix("---\n"), let end = t.dropFirst(4).range(of: "\n---") { t = t[end.upperBound...] }
    var out: [String] = []
    while out.count < 4 {
      t = t.drop { $0.isWhitespace || $0 == "-" }
      guard !t.isEmpty else { break }
      var cut = t.index(t.startIndex, offsetBy: 1200, limitedBy: t.endIndex) ?? t.endIndex
      if cut < t.endIndex, let gap = t[..<cut].lastIndex(where: \.isWhitespace), t.distance(from: t.startIndex, to: gap) > 700 { cut = gap }
      out.append(String(t[..<cut])); t = t[cut...]
    }
    return out
  }
  static func short(_ part: String) -> String { String(part.split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(200)) }
}

actor HomeMinds {
  typealias Embed = @Sendable (_ texts: [String]) async throws -> [[Float]]
  typealias Run = @Sendable (_ what: String, _ words: [String]) async throws -> Data
  static let size = 256, patience = 45.0
  struct Note { var at: Double, size: Int, numbers: [Int8] }
  private struct Book { var notes: [String: Note] = [:], marks: [NoteMark] = [], looked = Date.distantPast, asked = Date.distantPast, reader: Task<Void, Never>?, map: HomeMap? }
  private let folder: URL?, embed: Embed
  private var books: [String: Book] = [:], last: (String, [Float])?

  init(_ folder: URL?, embed: @escaping Embed) { (self.folder, self.embed) = (folder, embed) }

  func ask(_ key: String, _ question: String, _ run: @escaping Run) async throws -> HomeMeant {
    let q: [Float]
    if let last, last.0 == question { q = last.1 } else {
      guard let v = try? await embed(["task: search result | query: " + question]).first, v.count == Self.size else { return HomeMeant(isThere: false) }
      q = v; last = (question, v)
    }
    if books[key] == nil { books[key] = Book(notes: load(key)) }
    try await looks(key, run)
    // (a few new notes are read by then, and the first answer has them)
    for _ in 0..<15 where books[key]!.reader != nil { try await Task.sleep(for: .milliseconds(100)) }
    return try await found(key, q, run)
  }
  /// The map of all that is read. Made anew when it is done, or when a good part has come to it since
  func map(_ key: String, _ run: @escaping Run) async throws -> HomeMap {
    if books[key] == nil { books[key] = Book(notes: load(key)) }
    if books[key]!.notes.isEmpty, (try? await embed(["query: a"]))?.first?.count != Self.size { var m = HomeMap(); m.isThere = false; return m }
    try await looks(key, run)
    for _ in 0..<15 where books[key]!.reader != nil { try await Task.sleep(for: .milliseconds(100)) }
    let b = books[key]!, marks = b.marks.filter { b.notes[$0.path]?.numbers.isEmpty == false }, done = b.marks.count { b.notes[$0.path] != nil }
    if var m = b.map, m.papers.count == marks.count || b.reader != nil && marks.count < m.papers.count * 5 / 4 { (m.read, m.all) = (done, b.marks.count); return m }
    let numbers = marks.map { b.notes[$0.path]!.numbers }
    var m = await Task.detached(priority: .userInitiated) {
      var rows = [Float](); rows.reserveCapacity(marks.count * Self.size)
      for v in numbers {
        // (a note is the middle of its parts)
        var sum = [Float](repeating: 0, count: Self.size)
        for p in 0..<(v.count / Self.size) { let part = v[(p * Self.size)..<((p + 1) * Self.size)].map(Float.init), l = max(1e-6, part.reduce(0) { $0 + $1 * $1 }.squareRoot()); for k in 0..<Self.size { sum[k] += part[k] / l } }
        let l = max(1e-6, sum.reduce(0) { $0 + $1 * $1 }.squareRoot()); rows += sum.map { $0 / l }
      }
      let spots = NoteMap.lay(rows, marks.count, Self.size)
      var m = HomeMap()
      m.papers = marks.map { HomePaper(path: $0.path, at: $0.at * 1000) }
      m.spots = spots.map { [(Double($0.x) * 1000).rounded() / 1000, (Double($0.y) * 1000).rounded() / 1000] }
      m.regions = NoteMap.regions(m.papers.map(\.title), spots)
      return m
    }.value
    (m.read, m.all) = (done, b.marks.count)
    books[key]!.map = m
    return m
  }
  private func looks(_ key: String, _ run: @escaping Run) async throws {
    books[key]!.asked = .now
    if books[key]!.looked.timeIntervalSinceNow < -60 {
      guard let m = Reading.noteMarks(try await run("marks", [])) else { throw PurrError(status: 502, message: "not understood") }
      let there = Set(m.map(\.path))
      books[key]!.marks = m; books[key]!.looked = .now
      books[key]!.notes = books[key]!.notes.filter { there.contains($0.key) }
    }
    if books[key]!.reader == nil, todo(key).first != nil { books[key]!.reader = Task { await self.read(key, run) } }
  }
  private func todo(_ key: String) -> [NoteMark] { let b = books[key]!; return b.marks.filter { m in b.notes[m.path].map { $0.at != m.at || $0.size != m.size } ?? true } }

  /// reads on for as long as somebody waits
  private func read(_ key: String, _ run: Run) async {
    defer { books[key]!.reader = nil; save(key) }
    var left = todo(key)[...], since = 0
    while !left.isEmpty, books[key]!.asked.timeIntervalSinceNow > -Self.patience {
      let some = Array(left.prefix(32)); left = left.dropFirst(32)
      guard let texts = (try? await run("texts", some.map(\.path))).flatMap(Reading.noteTexts) else { return }
      let parts = some.map { m in (m, NoteWords.parts(texts[m.path] ?? "")) }
      let all = parts.flatMap { m, p in p.map { "title: \(HomePaper(path: m.path, at: 0).title) | text: \($0)" } }
      var numbers: [[Float]] = []
      for i in stride(from: 0, to: all.count, by: 32) { guard let v = try? await embed(Array(all[i..<min(i + 32, all.count)])) else { return }; numbers += v }
      guard numbers.count == all.count else { return }
      var i = 0
      // (one without words counts as read, too)
      for (m, p) in parts { books[key]!.notes[m.path] = Note(at: m.at, size: m.size, numbers: numbers[i..<(i + p.count)].flatMap(Self.small)); i += p.count }
      since += some.count
      if since >= 800 { since = 0; save(key) }
    }
  }
  private func found(_ key: String, _ q: [Float], _ run: Run) async throws -> HomeMeant {
    let b = books[key]!, small = Self.small(q)
    var best: [(near: Float, part: Int, mark: NoteMark)] = []
    for m in b.marks { if let n = b.notes[m.path], let (near, part) = Self.near(small, n.numbers), near > 0.27 { best.append((near + Self.weight(m.path), part, m)) } }
    best.sort { ($0.near, $0.mark.at) > ($1.near, $1.mark.at) }
    best = Array(best.prefix(24))
    let texts = best.isEmpty ? [:] : (try? await run("texts", best.map(\.mark.path))).flatMap(Reading.noteTexts) ?? [:]
    let papers = best.map { b in let p = NoteWords.parts(texts[b.mark.path] ?? ""); return HomePaper(path: b.mark.path, at: b.mark.at * 1000, words: p.indices.contains(b.part) ? NoteWords.short(p[b.part]) : nil) }
    return HomeMeant(papers: papers, read: b.marks.count { b.notes[$0.path] != nil }, all: b.marks.count)
  }

  // ── numbers ──
  /// a byte for each: the largest one is 127
  static func small(_ v: [Float]) -> [Int8] { let top = v.reduce(0) { max($0, abs($1)) }; return v.map { Int8(($0 / max(top, 1e-9) * 127).rounded()) } }
  /// what it learned counts a little more than what was printed while it worked
  static func weight(_ path: String) -> Float { path.hasPrefix("memory/") ? 0.03 : path.hasSuffix(".txt") || path.contains("/captures/") ? -0.05 : 0 }
  /// how near the nearest part is, and which one that is
  static func near(_ q: [Int8], _ all: [Int8]) -> (Float, Int)? {
    guard !all.isEmpty, all.count % size == 0, q.count == size else { return nil }
    var best: (Float, Int) = (-1, 0)
    q.withUnsafeBufferPointer { q in all.withUnsafeBufferPointer { a in
      for p in 0..<(all.count / size) {
        var dot: Int32 = 0, x: Int32 = 0, y: Int32 = 0
        for i in 0..<size { let u = Int32(q[i]), v = Int32(a[p * size + i]); dot &+= u &* v; x &+= u &* u; y &+= v &* v }
        let n = Float(dot) / max(1, (Float(x) * Float(y)).squareRoot())
        if n > best.0 { best = (n, p) }
      }
    } }
    return best
  }

  // ── kept ── (a line of JSON with the paths, then the bytes in the same order)
  private struct Kept: Codable { var v = 1, size = HomeMinds.size, paths: [String], at: [Double], sizes: [Int], parts: [Int] }
  private func file(_ key: String) -> URL? {
    var h: UInt64 = 0xcbf2_9ce4_8422_2325
    for c in key.utf8 { h = (h ^ UInt64(c)) &* 0x100_0000_01b3 }
    return folder?.appending(path: "meanings/\(String(h, radix: 16)).notes")
  }
  private func save(_ key: String) {
    guard let f = file(key), let n = books[key]?.notes, !n.isEmpty else { return }
    let all = n.sorted { $0.key < $1.key }
    guard var d = try? JSONEncoder().encode(Kept(paths: all.map(\.key), at: all.map(\.value.at), sizes: all.map(\.value.size), parts: all.map { $0.value.numbers.count / Self.size })) else { return }
    d.append(10)
    for (_, n) in all { n.numbers.withUnsafeBytes { d.append(contentsOf: $0) } }
    try? FileManager.default.createDirectory(at: f.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    try? d.write(to: f, options: .atomic)
    try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: f.path)
  }
  private func load(_ key: String) -> [String: Note] {
    guard let f = file(key), let d = try? Data(contentsOf: f), let end = d.firstIndex(of: 10), let k = try? JSONDecoder().decode(Kept.self, from: d[..<end]), k.v == 1, k.size == Self.size,
          k.at.count == k.paths.count, k.sizes.count == k.paths.count, k.parts.count == k.paths.count, k.parts.allSatisfy({ 0...4 ~= $0 }), d.count - end - 1 == k.parts.reduce(0, +) * k.size else { return [:] }
    var out: [String: Note] = [:], i = end + 1
    for (n, p) in k.paths.enumerated() { let to = i + k.parts[n] * k.size; out[p] = Note(at: k.at[n], size: k.sizes[n], numbers: d[i..<to].map { Int8(bitPattern: $0) }); i = to }
    return out
  }

  // ── the model ──
  /// Ollama on this very Mac, by its loopback: the words of a note do not leave it
  static let ollama: Embed = { texts in
    struct Ask: Encodable { var model = "embeddinggemma", input: [String], dimensions = HomeMinds.size, truncate = true, keep_alive = "2m" }
    struct Said: Decodable { var embeddings: [[Float]] }
    var r = URLRequest(url: URL(string: "http://127.0.0.1:11434/api/embed")!, timeoutInterval: 60)
    r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type"); r.httpBody = try JSONEncoder().encode(Ask(input: texts))
    let (d, a) = try await URLSession.shared.data(for: r)
    guard (a as? HTTPURLResponse)?.statusCode == 200 else { throw PurrError(status: 501, message: "no such model") }
    return try JSONDecoder().decode(Said.self, from: d).embeddings
  }
  /// for the made-up computers: a word is a place, and a few words share one
  static let madeUp: Embed = { texts in
    let same = ["robot": "bot", "deaf": "hears", "forecast": "sun", "weather": "sun", "sunshine": "sun"]
    return texts.map { t in
      var v = [Float](repeating: 0, count: HomeMinds.size)
      for w in t.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init) where w.count > 2 && !["title", "text", "task", "search", "result", "query", "the", "and", "for"].contains(w) {
        v[Int((same[w] ?? w).utf8.reduce(UInt32(7)) { $0 &* 31 &+ UInt32($1) } % UInt32(HomeMinds.size))] += 1
      }
      return v
    }
  }
}

extension Reading {
  /// which notes there are: those it learned first, and the newest before the older ones
  static func noteMarks(_ d: Data) -> [NoteMark]? {
    guard let (all, _, _) = home(d) else { return nil }
    let first = ["memory", "writing", "inbox"]
    func rank(_ p: String) -> Int { first.firstIndex { p.hasPrefix($0 + "/") } ?? first.count }
    return all.filter { $0.first! == "@@MARK" && $0.count > 3 }.map { NoteMark(path: unhex($0[3]), at: Double($0[1]) ?? 0, size: Int($0[2]) ?? 0) }.sorted { (rank($0.path), $1.at, $0.path) < (rank($1.path), $0.at, $1.path) }
  }
  static func noteTexts(_ d: Data) -> [String: String]? {
    home(d).map { Dictionary($0.lines.filter { $0.first! == "@@NOTE" && $0.count > 2 }.map { (unhex($0[1]), unhex($0[2]).replacingOccurrences(of: "\u{FFFD}", with: "")) }, uniquingKeysWith: { a, _ in a }) }
  }
}

extension Reach {
  public func homeMap(_ s: String) async throws -> HomeMap {
    guard let b = body(s) else { throw PurrError(status: 404, message: "it is not there any more") }
    let shell = shell
    return try await minds.map("\(b.account) \(b.cwd)") { what, words in try await shell.run(Scripts.home(what, b.cwd, words), in: b.account, wait: 45) }
  }
  public func homeMean(_ s: String, _ question: String) async throws -> HomeMeant {
    guard let b = body(s) else { throw PurrError(status: 404, message: "it is not there any more") }
    let q = String(question.prefix(400)).trimmingCharacters(in: .whitespacesAndNewlines), shell = shell
    guard !q.isEmpty else { throw PurrError(status: 400, message: "not understood") }
    return try await minds.ask("\(b.account) \(b.cwd)", q) { what, words in try await shell.run(Scripts.home(what, b.cwd, words), in: b.account, wait: 45) }
  }
}
