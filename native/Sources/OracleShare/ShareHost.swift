import CryptoKit
import Foundation
import Observation

/// What a friend was shown, in the order in which it came. rev counts every change: whoever says how far they are gets the rest, over whichever way, after whatever break
struct ShareBook {
  private(set) var rows: [ShareRow] = [], rev = 0
  private var revs: [Int] = [], at: [String: Int] = [:]
  func has(_ id: String) -> Bool { at[id] != nil }
  mutating func take(_ now: [(id: String, row: ShareRow)]) {
    for (id, row) in now {
      var r = row; r.text = Self.fits(r.text)
      if let i = at[id] { r.n = i + 1; r.s = r.s ?? rows[i].s; if rows[i] != r { rev += 1; (rows[i], revs[i]) = (r, rev) } } else { rev += 1; r.n = rows.count + 1; at[id] = rows.count; rows.append(r); revs.append(rev) }
    }
  }
  /// What came after that, in portions that fit into one message each. A portion says how far one is with it, and with nothing more: if the line breaks after it, the rest is still to come
  func since(_ r: Int, most: Int = 48_000) -> [ShareSaid.Put] {
    var out: [ShareSaid.Put] = [], left = 0
    for (row, v) in zip(rows, revs).filter({ $0.1 > r }).sorted(by: { $0.1 < $1.1 }) {
      let n = row.text.utf8.count + 80
      if out.isEmpty || left < n { out.append(.init(rev: v, rows: [])); left = most }
      left -= n; out[out.count - 1].rows.append(row); out[out.count - 1].rev = v
    }
    return out
  }
  /// A single one that would fill a message by itself is cut, and says so. (Without control letters: each of them takes six on its way)
  private static func fits(_ t: String) -> String {
    let t = t.unicodeScalars.contains { $0.value < 32 && $0 != "\n" && $0 != "\t" } ? String(String.UnicodeScalarView(t.unicodeScalars.filter { $0.value >= 32 || $0 == "\n" || $0 == "\t" })) : t
    guard t.utf8.count > 90_000 else { return t }
    return String(t.unicodeScalars.prefix(30_000)) + "…"
  }
  /// the last ones before this number that fit into one message
  func before(_ n: Int, most: Int = 48_000) -> [ShareRow] {
    var left = most, out: [ShareRow] = []
    for r in rows.prefix(max(0, n - 1)).reversed() { left -= r.text.utf8.count + 80; if left < 0, !out.isEmpty { break }; out.append(r) }
    return out.reversed()
  }
}

/// One chat, shared with one friend, on the Mac of whoever shares it
@MainActor @Observable public final class ShareHost {
  public enum State: Equatable, Sendable { case waits, shared, rests, over(String) }
  /// what the friend would like to say. It waits here until the person sends it, in the card of the chat and with their own hand
  public struct Suggestion: Identifiable, Equatable, Sendable { public let id: String, text: String, at: Date }
  /// All that it has of this world: what the friend may see now, and the time. There is no word here for writing into the chat: not even a mistake in this file could do it
  public struct World {
    var page: @MainActor () async -> (rows: [(id: String, row: ShareRow)], mood: ShareMood)?, now: @MainActor () -> Date
    public init(page: @escaping @MainActor () async -> (rows: [(id: String, row: ShareRow)], mood: ShareMood)?, now: @escaping @MainActor () -> Date = { .now }) { (self.page, self.now) = (page, now) }
  }
  /// link: so long somebody may come (by itself it opens nothing: the person types the figures). unseen: so long after the person has last had to do with it, it rests by itself. In seconds
  public struct Limits { public var link = 24 * 3600.0, share = 12 * 3600.0, unseen = 2 * 3600.0, knocks = 40, wrong = 6, waits = 5, burst = 5.0, every = 3.0; public init() {} }

  public private(set) var state = State.waits
  public private(set) var suggestions: [Suggestion] = []
  /// the app is open there, and somebody looks at it
  public private(set) var isThere = false
  public private(set) var isDirect = false
  public let friend: String, suggests: Bool
  /// the friend's app says every half minute that it is there. So long without a word, and the person does not read that they are: their device sleeps, or was ended
  private static let silence = 80.0
  @ObservationIgnored private var heardAt = Date.distantPast
  /// when the friend last wrote something there
  public private(set) var typed: Date?
  @ObservationIgnored public private(set) var told = (rows: 0, bytes: 0)
  /// How many messages of the chat the friend was shown. (told counts every time one goes out: an answer that grows goes out again and again)
  public var shown: Int { out.count }
  @ObservationIgnored private var out: Set<Int> = []
  private func counts(_ r: [ShareRow]) { told.rows += r.count; out.formUnion(r.lazy.filter { $0.by != .gap && $0.by != .other }.map(\.n)) }
  private let world: World, limits: Limits, key = Curve25519.KeyAgreement.PrivateKey(), chat: String, letters: String, colour: String, me: String
  private let made: Date
  /// since when the friend is let in
  public private(set) var began: Date?
  @ObservationIgnored private var seen: Date
  /// It is made once: where the two meet stays as it was when it was sent, whatever is set here afterwards
  public let link: ShareLink

  public init(chat: String, letters: String, colour: String, host: String, friend: String, suggests: Bool = true, limits: Limits = Limits(), world: World) {
    (self.chat, self.letters, self.colour, me, self.friend, self.suggests, self.limits, self.world) = (ShareWords.short(chat), ShareWords.short(letters, 3), colour, ShareWords.short(host), ShareWords.name(friend), suggests, limits, world)
    (made, seen) = (world.now(), world.now())
    let site = ShareLines.mine
    link = ShareLink(key.publicKey, card: ShareCard(host: me, chat: self.chat, you: self.friend, until: (made + limits.link).timeIntervalSince1970.rounded(), site: site == ShareLines.home ? nil : site))
    if site == nil { state = .over("site") }
  }

  // ── at the door ──
  /// seat: where they stand now. nil: their line is broken, and they come back to the same place with the same figures
  private struct Knock { var enc: Data, promise: Data, salt: Data, root: SymmetricKey, code: String? = nil, seat: Int? }
  private var knocks: [Knock] = []
  /// those that opened: each is taken once
  @ObservationIgnored private var heard: Set<Data> = []
  /// What does not open costs work, and nothing else: it is not counted against the link, or whoever knows its room could keep the friend outside with rubbish. Forty at once, then one a second
  @ObservationIgnored private var junk = (left: 40.0, at: Date.distantPast)
  private func mayLook() -> Bool { let n = world.now(); junk = (min(40, junk.left + max(0, n.timeIntervalSince(junk.at))), n); return junk.left >= 1 }
  private func wasJunk() { junk.left -= 1 }
  /// so many different ones have knocked who do have the link
  private var came = 0
  @ObservationIgnored private var wrong = 0
  /// The one who was let in, and the word that says so, until they are inside: on a phone the app may lie behind another one just then, because the figures had to be passed on
  @ObservationIgnored private var admitted: (knock: Knock, word: Data)?
  /// so many stand there with a number on their screen. Only that they are there is told: whoever knocks says nothing of themselves
  public var waiting: Int { knocks.count { $0.code != nil } }
  /// What somebody at the door says; and what they hear. nil: nothing at all
  public func knock(_ d: Data, seat: Int) -> Data? {
    if d.first == 1, d.count == 81 {
      let enc = Data(d.dropFirst().prefix(32))
      // (The same knock again is the same person, or somebody who plays it again: they hear what everybody on the way has heard already, and what comes after it opens for the first one alone)
      if let a = admitted, a.knock.enc == enc { admitted!.knock.seat = seat; return Data([2]) + a.knock.salt }
      guard state == .waits else { return nil }
      for i in knocks.indices where knocks[i].seat == seat { knocks[i].seat = nil }
      if let i = knocks.firstIndex(where: { $0.enc == enc }) { knocks[i].seat = seat; return Data([2]) + knocks[i].salt }
      guard came < limits.knocks, !heard.contains(enc), mayLook() else { return nil }
      guard let r = try? HPKE.Recipient(privateKey: key, ciphersuite: .Curve25519_SHA256_ChachaPoly, info: link.info, encapsulatedKey: enc), let root = try? r.exportSecret(context: Data("root".utf8), outputByteCount: 32) else { wasJunk(); return nil }
      var s = ShareKeys(root, salt: Data()).seal("guest", "promise")
      guard let promise = try? s.open(Data(d.dropFirst(33))) else { wasJunk(); return nil }
      heard.insert(enc); came += 1
      let salt = ShareCode.word()
      knocks.append(Knock(enc: enc, promise: promise, salt: salt, root: root, seat: seat))
      return Data([2]) + salt
    }
    guard d.first == 3 else { return nil }
    func word(_ k: Knock) -> Data? { var s = ShareKeys(k.root, salt: k.salt).seal("guest", "meet"); return (try? s.open(Data(d.dropFirst()))).flatMap { Data(SHA256.hash(data: $0)) == k.promise ? $0 : nil } }
    // (let in while they were away: they hear it now)
    if let a = admitted { return a.knock.seat == seat && word(a.knock) != nil ? a.word : nil }
    guard state == .waits, let i = knocks.firstIndex(where: { $0.seat == seat }) else { return nil }
    guard let w = word(knocks[i]) else { knocks.remove(at: i); return nil }
    knocks[i].code = ShareCode.of(knocks[i].enc, key.publicKey.rawRepresentation, salt: knocks[i].salt, word: w)
    return nil
  }
  /// somebody's line is broken. Their place is kept
  public func leaves(seat: Int) { for i in knocks.indices where knocks[i].seat == seat { knocks[i].seat = nil }; if admitted?.knock.seat == seat { admitted!.knock.seat = nil } }
  /// this Mac's own line to the server is broken: nobody stands anywhere until they come again
  public func leavesAll() { for i in knocks.indices { knocks[i].seat = nil }; admitted?.knock.seat = nil }
  /// how many have come at all: more than one, and the link is in other hands, too
  public var cameByLink: Int { came }
  /// So many have come that it takes no more: whoever is not at the door yet stays outside, the friend, too. Only a new link helps
  public var isFull: Bool { state == .waits && came >= limits.knocks }
  /// The figures the friend reads out. They find the right one by themselves, whoever else stands there. nil: nobody has them. There is no other way in, and no button for it.
  /// seat nil: they are not at the door at this moment, and hear it when they come back
  public func types(_ said: String) -> (seat: Int?, word: Data)? {
    let code = ShareCode.plain(said)
    guard state == .waits, code.count == 6 else { return nil }
    let hits = knocks.filter { $0.code == code }
    guard hits.count == 1, let k = hits.first else { wrong += 1; if wrong >= limits.wrong { stop("code") }; return nil }
    let keys = ShareKeys(k.root, salt: k.salt)
    var s = keys.seal("host", "meet")
    guard let word = (try? s.seal(Data("in".utf8))).map({ Data([4]) + $0 }) else { return nil }
    (ticket, room, state, knocks, admitted, began, seen) = (keys.key("ticket"), String(ShareLink.hex(keys.key("room")).prefix(32)), .shared, [], (k, word), world.now(), world.now())
    return (k.seat, word)
  }

  // ── inside ──
  /// the second room at the server. The link does not name it
  @ObservationIgnored public private(set) var room: String?
  @ObservationIgnored private var ticket: SymmetricKey?
  private struct Line { let way: any ShareWay; var voice: ShareVoice }
  @ObservationIgnored private var lines: [ObjectIdentifier: Line] = [:]
  @ObservationIgnored private var keys: ShareKeys?
  @ObservationIgnored private var tries = 0
  @ObservationIgnored private weak var speaks: (any ShareWay)?
  @ObservationIgnored private var book = ShareBook()
  @ObservationIgnored private var rev = 0
  @ObservationIgnored private var now: ShareSaid.Now?
  @ObservationIgnored private var mood = ShareMood.free
  @ObservationIgnored private var budget = (left: 5.0, at: Date.distantPast)
  /// what became of each suggestion, by its name: one that comes again after a break is not a second one
  @ObservationIgnored private var fates: [String: String] = [:]
  /// the first words on a new way through the server: whoever has the ticket is the friend, and nobody has to be asked again
  public func enters(_ d: Data, on way: any ShareWay) -> Bool {
    guard isOpen, let ticket, d.first == 5, d.count == 49, heard.count < 2000 else { return false }
    let enc = Data(d.dropFirst().prefix(32))
    guard !heard.contains(enc), mayLook() else { return false }
    guard let r = try? HPKE.Recipient(privateKey: key, ciphersuite: .Curve25519_SHA256_ChachaPoly, info: link.info, encapsulatedKey: enc, presharedKey: ticket, presharedKeyIdentifier: Data("ticket".utf8)),
      let root = try? r.exportSecret(context: Data("root".utf8), outputByteCount: 32) else { wasJunk(); return false }
    var proof = ShareKeys(root, salt: Data()).seal("guest", "promise")
    guard (try? proof.open(Data(d.dropFirst(33)))) != nil else { wasJunk(); return false }
    heard.insert(enc); admitted = nil
    // (one friend, one visit: the lines of the one before are over)
    for l in lines.values where l.way !== way { l.way.close() }
    let salt = ShareCode.word(), k = ShareKeys(root, salt: salt)
    (keys, tries, speaks) = (k, 0, nil)
    lines = [ObjectIdentifier(way): Line(way: way, voice: ShareVoice(out: k.seal("host", "relay"), into: k.seal("guest", "relay"), most: ShareVoice.mostIn))]
    // (which entry this answers is under the seal: the friend may have said it twice)
    var yes = k.seal("host", "hello"); way.send(Data([2]) + salt + ((try? yes.seal(Data())) ?? Data()))
    return true
  }
  /// a line from one to the other, whose description went over the server under our seal
  public func opened(_ way: any ShareWay, try k: Int) {
    guard isOpen, let keys, k == tries else { return way.close() }
    lines[ObjectIdentifier(way)] = Line(way: way, voice: ShareVoice(out: keys.seal("host", "direct \(k)"), into: keys.seal("guest", "direct \(k)"), most: ShareVoice.mostIn))
  }
  @ObservationIgnored public var onIce: ((Int, String) -> Void)?
  public func nextTry() -> Int { tries += 1; return tries }
  /// false: the friend has not said that they are there, and nobody hears it yet
  @discardableResult public func ice(_ k: Int, _ sdp: String) -> Bool { guard let w = speaks else { return false }; say(ShareSaid(ice: .init(k: k, sdp: sdp)), on: w); return true }
  public func broke(_ way: any ShareWay) { lines[ObjectIdentifier(way)] = nil; if speaks === way { (speaks, isThere, isDirect) = (nil, false, false) } }

  private var isOpen: Bool { state == .shared || state == .rests }
  private func say(_ s: ShareSaid, on way: any ShareWay) {
    guard isOpen, var l = lines[ObjectIdentifier(way)], let d = try? JSONEncoder().encode(s), let all = try? l.voice.pieces(d) else { return }
    lines[ObjectIdentifier(way)] = l
    for p in all { told.bytes += p.count; way.send(p) }
  }
  public func heard(_ piece: Data, on way: any ShareWay) {
    guard isOpen, var l = lines[ObjectIdentifier(way)] else { return }
    heardAt = world.now()
    do {
      let whole = try l.voice.hears(piece)
      lines[ObjectIdentifier(way)] = l
      guard let whole else { return }
      try did(ShareAsked.read(whole), way)
    } catch { broke(way); way.close() }
  }
  private func did(_ a: ShareAsked, _ way: any ShareWay) throws {
    if let h = a.here {
      // (asked again on the same way: everything has gone out there already, in its order, and what is still on its way does not go twice)
      let isNew = speaks !== way
      (speaks, isThere, isDirect) = (way, h.front, way.isDirect)
      if !isNew { tells(book.since(rev), on: way) } else if h.rev <= 0 || h.rev > book.rev {
        say(ShareSaid(hello: .init(chat: chat, letters: letters, colour: colour, host: me, you: friend, suggests: suggests)), on: way)
        if state == .shared || !book.rows.isEmpty { let r = book.before(book.rows.count + 1); counts(r); say(ShareSaid(put: .init(rev: book.rev, rows: r, fresh: true, older: (r.first?.n ?? 1) > 1)), on: way) }
      } else { tells(book.since(h.rev), on: way) }
      rev = book.rev
      // (always an answer: on a quiet line the friend asks only whether somebody is there)
      now = nil; tellsNow()
    } else if let s = a.say { suggested(s, way) } else if let n = a.more {
      let r = book.before(n); counts(r)
      say(ShareSaid(put: .init(rev: rev, rows: r, older: (r.first?.n ?? 1) > 1)), on: way)
    } else if let i = a.ice { if i.k == tries { onIce?(i.k, i.sdp) } } else if a.types != nil { typed = world.now() } else if a.bye != nil { stop("left") }
  }
  private func tells(_ all: [ShareSaid.Put], on way: any ShareWay) { for p in all { counts(p.rows); say(ShareSaid(put: p), on: way) } }
  private func suggested(_ s: ShareAsked.Say, _ way: any ShareWay) {
    func fate(_ f: String) { if fates.count < 2000 { fates[s.s] = f }; say(ShareSaid(fate: .init(s: s.s, is: f)), on: way) }
    guard s.s.wholeMatch(of: /[0-9a-f\-]{8,40}/) != nil else { return }
    if let was = fates[s.s] { return fate(was) }
    typed = nil
    let t = world.now()
    budget = (min(limits.burst, budget.left + max(0, t.timeIntervalSince(budget.at)) / limits.every), t)
    guard state == .shared, suggests, budget.left >= 1, suggestions.count < limits.waits, let text = ShareWords.clean(s.text) else { return fate("no") }
    budget.left -= 1
    suggestions.append(Suggestion(id: s.s, text: text, at: t))
    fate("waits")
  }
  /// The person does not want to send it
  public func drops(_ id: String) { guard suggestions.contains(where: { $0.id == id }) else { return }; suggestions.removeAll { $0.id == id }; fates[id] = "no"; if let w = speaks { say(ShareSaid(fate: .init(s: id, is: "no")), on: w) } }

  /// It was sent, and the chat never showed it as one of theirs: it rests just then, or the terminal has written it down in another way. Nobody waits for it any more
  public func went(_ id: String) { guard suggestions.contains(where: { $0.id == id }) else { return }; suggestions.removeAll { $0.id == id }; fates[id] = "sent"; if let w = speaks { say(ShareSaid(fate: .init(s: id, is: "sent")), on: w) } }

  /// Looks at the chat, and tells what is new. Called by the clock of the app while it is shared and the friend is there, and never by a word of the friend's
  public func look() async {
    // (nobody is there, and nothing of theirs waits for its place in the chat: then nothing is read)
    guard state == .shared, isThere || !suggestions.isEmpty else { return }
    let got = await world.page()
    // (it may have been stopped or paused while that was read: nothing of it goes out then)
    guard state == .shared else { return }
    guard let got else { return stop("moved") }
    book.take(got.rows.map { id, row in
      var row = row
      // the person has sent what the friend suggested: the transcript says so, and nobody else has to
      // (a new one alone: they may say "yes" twice, and the first yes stands there already)
      if row.by == .guest, !book.has(id), let i = suggestions.firstIndex(where: { Self.same($0.text, row.text) }) { row.s = suggestions[i].id; let s = suggestions.remove(at: i); fates[s.id] = "sent"; if let w = speaks { say(ShareSaid(fate: .init(s: s.id, is: "sent")), on: w) } }
      return (id, row)
    })
    mood = got.mood
    guard let w = speaks else { return }
    tells(book.since(rev), on: w); rev = book.rev
    tellsNow()
  }
  /// (the terminal and the transcript cut spaces at the end of a line)
  private static func same(_ a: String, _ b: String) -> Bool { a.filter { !$0.isWhitespace } == b.filter { !$0.isWhitespace } }
  /// The person has said that everything of the friend's goes on without a press, for a while. Whoever has the words of this chat does it: here it is only told
  @ObservationIgnored public var isFree = false { didSet { if isFree != oldValue { tellsNow() } } }
  private func tellsNow() {
    guard let w = speaks else { return }
    let n = ShareSaid.Now(mood: state == .rests ? .free : mood, rests: state == .rests, suggests: suggests, free: isFree ? true : nil)
    if n != now { now = n; say(ShareSaid(now: n), on: w) }
  }

  // ── the person ──
  /// They have the sign before their eyes: the card with its strip is on the screen, and they are there; or they pressed something on it
  public func sees() { seen = world.now() }
  public func pause() { guard state == .shared else { return }; sees(); state = .rests; tellsNow() }
  public func goesOn() { guard state == .rests else { return }; sees(); state = .shared; tellsNow() }
  public func stop(_ why: String = "stopped") {
    if case .over = state { return }
    // (Any other end than the person's Stop, a /clear or the time, says over the line between the two what it was, too. That one is cut a moment later: what still waits in it was meant for the friend)
    let isSoft = why != "stopped", all = Array(lines.values), last = isOpen ? all.filter { isSoft || !$0.way.isDirect }.compactMap { l -> (any ShareWay, [Data])? in var l = l; return (try? JSONEncoder().encode(ShareSaid(over: why))).flatMap { try? l.voice.pieces($0) }.map { (l.way, $0) } } : []
    // first the mark, then the keys, then everything else: whatever is on its way finds a closed door
    state = .over(why); (ticket, keys, room, speaks, lines, knocks, admitted, suggestions, isThere, isDirect) = (nil, nil, nil, nil, [:], [], nil, [], false, false); book = ShareBook()
    // (the line between the two is cut at once, with whatever still waits in it. The friend asks the server then, and hears that it is over)
    if !isSoft { for l in all where l.way.isDirect { l.way.close() } }
    for (w, p) in last { p.forEach(w.send) }
    for l in all where !l.way.isDirect { l.way.close() }
    if isSoft { Task { try? await Task.sleep(for: .milliseconds(400)); for l in all where l.way.isDirect { l.way.close() } } }
  }
  /// Once in a while: what ends or rests by itself
  public func tick() {
    let t = world.now()
    if state == .waits, t.timeIntervalSince(made) > limits.link { return stop("late") }
    if isThere, t.timeIntervalSince(heardAt) > Self.silence { isThere = false }
    if isOpen, let began, t.timeIntervalSince(began) > limits.share { return stop("time") }
    if state == .shared, t.timeIntervalSince(seen) > limits.unseen { state = .rests; tellsNow() }
  }
}
