import Foundation
@_exported import OracleShare

// A chat that is open to a friend (OracleShare), as the views have it: the same on the Mac that shares it (ShareKeeper) and on an iPad beside that Mac, which asks its door.

/// What stands at a shared chat now
public struct ShareNow: Codable, Equatable, Identifiable, Sendable {
  /// waits: nobody has come. knocks: somebody stands at the door with six figures. here, away: the friend. rests: paused, and nothing new goes out. over: it has ended
  public enum Stand: String, Codable, Sendable { case waits, knocks, here, away, rests, over }
  /// what the friend would like to say to the oracle
  public struct Words: Codable, Equatable, Identifiable, Sendable {
    public var id: String, text: String, at: Double
    /// it was sent, and stands in the chat in a moment
    public var isGoing: Bool?
    public var trouble: String?
  }
  public var id: String, chat: String, friend: String, link: String, stand: Stand
  /// straight from one device to the other; else over the server, sealed
  public var isDirect: Bool?
  /// this Mac does not reach the server
  public var isCutOff: Bool?
  public var types: Bool?
  /// how many have come with this link: more than one, and it is in other hands, too
  public var came: Int?
  /// so many that the link takes nobody else: the friend needs a new one
  public var isFull: Bool?
  /// since when the friend is in, and until when the link is good; seconds
  public var since: Double?, until: Double?
  /// It begins, or goes on, only when the oracle rests: until then nothing that is said here goes out, also not the words that the person writes now
  public var opens: Bool?
  /// Since when the friend is away, and since when it rests; seconds. Whoever is away without that has not been in yet: they come from the door
  public var left: Double?, rested: Double?
  /// where in the chat the friend's eyes begin, and where they end for a while
  public var eyes: [ShareEye]?
  public var suggests = true
  /// until then the friend's words go to the oracle without a press
  public var free: Double?
  public var words: [Words] = []
  /// so many messages the friend has seen
  public var seen: Int?
  /// over: "stopped", "left", "moved" (another session in that pane), "late" (nobody came), "code" (too many wrong figures), "time", "key"
  public var why: String?
  public init(id: String, chat: String, friend: String, link: String, stand: Stand) { self.id = id; self.chat = chat; self.friend = friend; self.link = link; self.stand = stand }
}
extension ShareNow.Stand {
  /// (a newer Mac may know one more: a device must not lose the whole line of news over it)
  public init(from d: Decoder) throws { self = Self(rawValue: try d.singleValueContainer().decode(String.self)) ?? .away }
}
/// where it may begin: the person's own last words, and how many messages came after them. host: what the Mac calls its person, for a device that does not know their name
public struct ShareStart: Codable, Equatable, Sendable { public var at: String?; public var text: String; public var more: Int; public var host: String? }
/// A place in the chat, by the message that stands there. sees: from this one on it is for the friend's eyes. Else: after this one it is not, because it rests
public struct ShareEye: Codable, Equatable, Sendable { public var at: String, sees: Bool }
/// at: the message from which on the friend sees the chat. nil: from its next words on
public struct ShareAsk: Codable, Sendable {
  public var chat: String, title: String, letters: String, colour: String, host: String, friend: String, suggests: Bool, at: String?
  public init(chat: String, title: String, letters: String, colour: String, host: String, friend: String, suggests: Bool, at: String?) { (self.chat, self.title, self.letters, self.colour, self.host, self.friend, self.suggests, self.at) = (chat, title, letters, colour, host, friend, suggests, at) }
}
/// what a person does at one of them. said: the figures, or which of the friend's words; or for how many seconds
public struct ShareDeed: Codable, Sendable {
  /// sees: nothing is done, and the person is there and has the sign before their eyes. Without that it rests by itself after two hours
  public enum What: String, Codable, Sendable { case types, sends, drops, rests, goesOn, frees, stops, forgets, sees }
  public var what: What, id: String, said: String?
  public init(_ what: What, _ id: String, _ said: String? = nil) { (self.what, self.id, self.said) = (what, id, said) }
}
@MainActor public protocol Sharing: AnyObject {
  /// A chat can be shared from here. false on a device whose Mac has an app that is older than this: then nothing on the page offers it
  var canShare: Bool { get }
  var shares: [ShareNow] { get }
  func start(of chat: String) async throws -> ShareStart
  func share(_ a: ShareAsk) async throws -> ShareNow
  /// throws when it did not work: wrong figures are 422 "no such figures"
  func does(_ d: ShareDeed) async throws
}
extension Sharing { public var canShare: Bool { true } }
extension PurrError {
  /// what is set as one's own server (shareSite) is no address
  public static let oddServer = PurrError(status: 400, message: "no such server")
  /// the figures belong to nobody who stands at the door; and a chat that cannot be shared
  public static let noFigures = PurrError(status: 422, message: "no such figures"), noShare = PurrError(status: 404, message: "no such share"), manyShares = PurrError(status: 409, message: "enough shares")
}
