import Foundation

// What is said between the two. Made field by field: nothing that the apps have inside is handed on, in neither direction.

/// A message as a friend may see it: who, words, when. (other: the oracle did something for somebody else, and that is all that is told) did: so many steps, and never which (of a gap: so many minutes); pics: so many pictures and files, and never one of them
public struct ShareRow: Codable, Equatable, Sendable {
  public enum By: String, Codable, Sendable { case host, oracle, guest, gap, other }
  public var n = 0; public var by: By, text: String, at: Double? = nil, did: Int? = nil, pics: Int? = nil, s: String? = nil
  public init(by: By, text: String, at: Double? = nil, did: Int? = nil, pics: Int? = nil, s: String? = nil) { (self.by, self.text, self.at, self.did, self.pics, self.s) = (by, text, at, did, pics, s) }
}
public enum ShareMood: String, Codable, Sendable { case works, asks, done, free, asleep }

/// host to friend: exactly one of these
struct ShareSaid: Codable, Equatable {
  struct Hello: Codable, Equatable { var v = 1; var chat: String, letters: String, colour: String, host: String, you: String, suggests: Bool }
  /// rev: how far one is with it. fresh: forget what you have. older: there is more before the first of these
  struct Put: Codable, Equatable { var rev: Int, rows: [ShareRow], fresh: Bool? = nil, older: Bool? = nil }
  /// free: what the friend writes goes to the oracle at once, for a while
  struct Now: Codable, Equatable { var mood: ShareMood, rests: Bool, suggests: Bool, free: Bool? = nil }
  /// what became of a suggestion: waits, sent, no
  struct Fate: Codable, Equatable { var s: String, `is`: String }
  struct Ice: Codable, Equatable { var k: Int, sdp: String }
  var hello: Hello? = nil, put: Put? = nil, now: Now? = nil, fate: Fate? = nil, ice: Ice? = nil, over: String? = nil
}
/// friend to host: exactly one of these, and there is no other word. Not one of them has a field for a chat, a path, an address or a command
struct ShareAsked: Codable, Equatable {
  struct Say: Codable, Equatable { var s: String, text: String }
  /// what the friend has already (0: nothing), and whether somebody looks at it there
  struct Here: Codable, Equatable { var rev: Int, front: Bool }
  var here: Here? = nil, say: Say? = nil, more: Int? = nil, types: Bool? = nil, ice: ShareSaid.Ice? = nil, bye: Bool? = nil
  /// Read strictly: a word that nobody knows here, two at once, or anything deep ends the line
  static func read(_ d: Data) throws -> ShareAsked {
    guard d.count <= ShareVoice.mostIn else { throw ShareNo.large }
    try ShareVoice.isFlat(d, 2)
    guard let all = try? JSONSerialization.jsonObject(with: d) as? [String: Any], all.count == 1, let one = try? JSONDecoder().decode(ShareAsked.self, from: d),
      one.here != nil || one.say != nil || one.more != nil || one.types == true || one.ice != nil || one.bye == true else { throw ShareNo.word }
    return one
  }
}

/// Whole messages over a way that carries pieces of at most 16 kB. They are sealed here, inside whatever the way does itself: a server that carries them, or a web view, learns nothing
struct ShareVoice {
  static let piece = 16_384, mostIn = 24_000, mostOut = 256_000
  private var out: ShareSeal, into: ShareSeal, half = Data()
  private let most: Int
  init(out: ShareSeal, into: ShareSeal, most: Int) { (self.out, self.into, self.most) = (out, into, most) }
  /// How deep it is, is looked at before anything reads it: a few hundred brackets in each other take the whole stack of a thread. In both directions: a host may be a stranger, too
  static func isFlat(_ d: Data, _ most: Int) throws {
    var deep = 0, inside = false, skip = false
    for b in d { if skip { skip = false } else if inside { if b == 0x5C { skip = true } else if b == 0x22 { inside = false } } else if b == 0x22 { inside = true } else if b == 0x7B || b == 0x5B { deep += 1; if deep > most { throw ShareNo.word } } else if b == 0x7D || b == 0x5D { deep -= 1 } }
  }
  mutating func pieces(_ d: Data) throws -> [Data] {
    var all: [Data] = [], at = d.startIndex
    repeat { let to = min(d.endIndex, at + Self.piece - 17); all.append(try out.seal(Data([to < d.endIndex ? 1 : 0]) + d[at..<to])); at = to } while at < d.endIndex
    return all
  }
  /// nil: there is more to come
  mutating func hears(_ p: Data) throws -> Data? {
    guard p.count <= Self.piece else { throw ShareNo.large }
    let d = try into.open(p)
    guard let more = d.first, more < 2, half.count + d.count <= most else { throw ShareNo.large }
    half += d.dropFirst()
    guard more == 0 else { return nil }
    defer { half = Data() }
    return half
  }
}

/// What carries pieces, in order: the server between the two, or the line from one to the other. It can read nothing of them, and may break at any time
@MainActor public protocol ShareWay: AnyObject { var isDirect: Bool { get }; func send(_ piece: Data); func close() }
