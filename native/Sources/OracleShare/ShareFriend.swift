import CryptoKit
import Foundation
import Observation

/// The other side: what a friend has of a chat that was shared with them. It believes nothing: words are words, and nothing in them is opened, loaded or run
@MainActor @Observable public final class ShareFriend {
  public enum State: Equatable, Sendable { case knocks, code(String), inside, over(String) }
  public private(set) var state = State.knocks
  public private(set) var rows: [ShareRow] = []
  public private(set) var chat = ""
  public private(set) var host = ""
  public private(set) var me = ""
  public private(set) var letters = ""
  public private(set) var colour = ""
  public private(set) var mood = ShareMood.free
  public private(set) var rests = false
  public private(set) var suggests = false
  public private(set) var hasOlder = false
  /// the one who shares lets everything through that is written here, for a while
  public private(set) var isFree = false
  /// what was suggested from here and is not in the chat yet
  public struct Mine: Identifiable, Equatable, Sendable { public let id: String, text: String; public var fate: String }
  public private(set) var mine: [Mine] = []
  public private(set) var isAway = true
  public private(set) var isDirect = false
  private let link: ShareLink
  @ObservationIgnored private var word = ShareCode.word()
  @ObservationIgnored private var first: Data?
  @ObservationIgnored private var enc = Data()
  @ObservationIgnored private var root: SymmetricKey?
  @ObservationIgnored private var salt = Data()
  @ObservationIgnored private var ticket: SymmetricKey?
  @ObservationIgnored private var keys: ShareKeys?
  @ObservationIgnored private var rev = 0
  @ObservationIgnored public private(set) var room: String?
  public init(_ l: ShareLink) { link = l }

  /// The same one every time: on a phone the app goes behind another one to pass the figures on, its line breaks, and back again it is the same person with the same figures
  public func knock() throws -> Data {
    if let first { return first }
    let s = try HPKE.Sender(recipientKey: Curve25519.KeyAgreement.PublicKey(rawRepresentation: link.key), ciphersuite: .Curve25519_SHA256_ChachaPoly, info: link.info)
    let r = try s.exportSecret(context: Data("root".utf8), outputByteCount: 32); (enc, root) = (s.encapsulatedKey, r)
    var p = ShareKeys(r, salt: Data()).seal("guest", "promise")
    first = Data([1]) + enc + (try p.seal(Data(SHA256.hash(data: word))))
    return first!
  }
  /// somebody else, with other figures
  private func anew() {
    (word, first, salt, root, state) = (ShareCode.word(), nil, Data(), nil, .knocks)
    // (That Mac keeps to its salt, so somebody stands between. Each time they may hope for the figures they want: once is one chance in a million, and for ever is a door)
    again += 1; if again > 1 { state = .over("swapped") }
  }
  @ObservationIgnored private var again = 0
  /// what the Mac says at the door; and what to answer
  public func answered(_ d: Data) -> Data? {
    guard let root else { return nil }
    if d.first == 2, d.count == 33, ticket == nil {
      let said = Data(d.dropFirst())
      // (The word was shown for one salt alone. Whoever stands between the two and has seen it could look for another salt that brings up the figures they want: so with another one everything begins anew)
      guard salt.isEmpty || said == salt else { anew(); return nil }
      salt = said
      var s = ShareKeys(root, salt: salt).seal("guest", "meet")
      state = .code(ShareCode.of(enc, link.key, salt: salt, word: word))
      return (try? s.seal(word)).map { Data([3]) + $0 }
    }
    if d.first == 4, case .code = state {
      let k = ShareKeys(root, salt: salt); var s = k.seal("host", "meet")
      guard (try? s.open(Data(d.dropFirst()))) == Data("in".utf8) else { return nil }
      (ticket, room, state) = (k.key("ticket"), String(ShareLink.hex(k.key("room")).prefix(32)), .inside)
    }
    return nil
  }
  private struct Line { let way: any ShareWay; var voice: ShareVoice }
  @ObservationIgnored private var lines: [ObjectIdentifier: Line] = [:]
  @ObservationIgnored private weak var speaks: (any ShareWay)?
  /// Said last, and not answered yet. (The Mac may come back while one is on its way, and then it is said again: the answer to the one before is none to this)
  @ObservationIgnored private var entering: (way: any ShareWay, root: SymmetricKey)?
  @ObservationIgnored public var onIce: ((Int, String) -> Void)?
  /// a new way through the server: with the ticket nobody has to be asked again
  public func enters(_ way: any ShareWay) throws {
    guard state == .inside, let ticket else { throw ShareNo.over }
    let s = try HPKE.Sender(recipientKey: Curve25519.KeyAgreement.PublicKey(rawRepresentation: link.key), ciphersuite: .Curve25519_SHA256_ChachaPoly, info: link.info, presharedKey: ticket, presharedKeyIdentifier: Data("ticket".utf8))
    let r = try s.exportSecret(context: Data("root".utf8), outputByteCount: 32)
    var p = ShareKeys(r, salt: Data()).seal("guest", "promise")
    entering = (way, r)
    way.send(Data([5]) + s.encapsulatedKey + (try p.seal(Data())))
  }
  public func opened(_ way: any ShareWay, try k: Int) {
    guard state == .inside, let keys else { return way.close() }
    lines[ObjectIdentifier(way)] = Line(way: way, voice: ShareVoice(out: keys.seal("guest", "direct \(k)"), into: keys.seal("host", "direct \(k)"), most: ShareVoice.mostOut))
    speaks = way; heardAt = .now; here()
  }
  public var isFront = true { didSet { if isFront != oldValue { here() } } }
  /// when the Mac was heard last. (A line that is dead says nothing of it)
  @ObservationIgnored private(set) var heardAt = Date.distantPast
  /// "are you there?" It always answers
  func asksAgain() { if let w = speaks { say(ShareAsked(here: .init(rev: rev, front: isFront)), on: w) } }
  /// It did not answer: this way counts as broken.
  func givesUp() { guard let w = speaks else { return }; broke(w); if w.isDirect { w.close() } }
  private func here() {
    guard let w = speaks else { return }
    (isAway, isDirect) = (false, w.isDirect); say(ShareAsked(here: .init(rev: rev, front: isFront)), on: w)
    // (nobody knows whether these arrived before the line broke. The other side knows them by their names, and takes each once)
    for m in mine where m.fate == "going" { say(ShareAsked(say: .init(s: m.id, text: m.text)), on: w) }
  }
  public func broke(_ way: any ShareWay) { lines[ObjectIdentifier(way)] = nil; if speaks === way { (speaks, isAway, isDirect) = (nil, true, false); if state == .inside { onAway?() } } }
  /// nobody speaks to us any more: whoever has the ways goes and looks for one
  @ObservationIgnored public var onAway: (() -> Void)?
  /// the server says that this room is over (410)
  public func isOver() { if state == .inside { ends("stopped") } }
  func say(_ a: ShareAsked, on way: any ShareWay) {
    guard var l = lines[ObjectIdentifier(way)], let d = try? JSONEncoder().encode(a), let all = try? l.voice.pieces(d) else { return }
    lines[ObjectIdentifier(way)] = l; all.forEach(way.send)
  }
  /// While the line is gone the words wait here, and go by themselves when there is one again (`here`). false: nothing is in them, or they are too long, and they stay where they were written
  @discardableResult public func suggest(_ text: String) -> Bool { guard state == .inside, let t = ShareWords.clean(text) else { return false }; let s = UUID().uuidString.lowercased(); mine.append(Mine(id: s, text: t, fate: "going")); if let w = speaks { say(ShareAsked(say: .init(s: s, text: t)), on: w) }; return true }
  /// one that did not go on: out of the way
  public func forgets(_ id: String) { mine.removeAll { $0.id == id } }
  public func types() { if let w = speaks { say(ShareAsked(types: true), on: w) } }
  public func older() { if hasOlder, let w = speaks, let n = rows.first?.n { say(ShareAsked(more: n), on: w) } }
  public func ice(_ k: Int, _ sdp: String) { if let w = speaks { say(ShareAsked(ice: .init(k: k, sdp: sdp)), on: w) } }
  /// (whoever has the lines closes them a moment later: the goodbye has to get through)
  public func leaves() { if let w = speaks { say(ShareAsked(bye: true), on: w) }; ends("left", cuts: false) }
  private func ends(_ why: String, cuts: Bool = true) { state = .over(why); if cuts { for l in lines.values { l.way.close() } }; (lines, speaks, ticket, keys, isAway, entering) = ([:], nil, nil, nil, true, nil) }

  public func heard(_ piece: Data, on way: any ShareWay) {
    if let e = entering, e.way === way {
      let k = ShareKeys(e.root, salt: Data(piece.dropFirst().prefix(32))); var yes = k.seal("host", "hello")
      guard piece.first == 2, piece.count == 49, (try? yes.open(Data(piece.suffix(16)))) != nil else { return }
      (keys, entering) = (k, nil)
      lines[ObjectIdentifier(way)] = Line(way: way, voice: ShareVoice(out: k.seal("guest", "relay"), into: k.seal("host", "relay"), most: ShareVoice.mostOut))
      speaks = way; heardAt = .now; return here()
    }
    guard var l = lines[ObjectIdentifier(way)] else { return }
    do {
      let whole = try l.voice.hears(piece); lines[ObjectIdentifier(way)] = l; heardAt = .now
      guard let whole else { return }
      try ShareVoice.isFlat(whole, 4)
      guard let s = try? JSONDecoder().decode(ShareSaid.self, from: whole) else { return }
      did(s)
    } catch { broke(way); way.close() }
  }
  private func did(_ s: ShareSaid) {
    // (short names and nothing that turns a line round, whoever sits there)
    if let h = s.hello { (chat, letters, colour, host, me, suggests) = (ShareWords.short(h.chat), ShareWords.short(h.letters, 3), h.colour.wholeMatch(of: /#[0-9A-Fa-f]{6}/) != nil ? h.colour : "#5B6472", ShareWords.short(h.host), ShareWords.short(h.you), h.suggests) }
    if let p = s.put {
      var all = p.fresh == true ? [:] : Dictionary(rows.map { ($0.n, $0) }, uniquingKeysWith: { $1 })
      for var r in p.rows.prefix(2000) where r.n > 0 && r.text.utf8.count <= 100_000 { r.text = ShareWords.flat(r.text); all[r.n] = r }
      // (a host may send without an end: the last 4,000, and no more than 16 MB of them)
      var left = 16_000_000; let last = all.values.sorted { $0.n > $1.n }.prefix(4000).prefix { left -= $0.text.utf8.count; return left >= 0 }
      rows = last.reversed()
      if p.older != nil { hasOlder = p.older == true }
      rev = max(p.fresh == true ? 0 : rev, p.rev)
      mine.removeAll { m in rows.contains { $0.s == m.id } }
    }
    if let n = s.now { (mood, rests, suggests, isFree) = (n.mood, n.rests, n.suggests, n.free == true) }
    if let f = s.fate, let i = mine.firstIndex(where: { $0.id == f.s }) { mine[i].fate = f.is }
    if let i = s.ice { onIce?(i.k, i.sdp) }
    if let why = s.over { ends(why) }
  }
}
