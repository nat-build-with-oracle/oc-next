import CryptoKit
import Foundation

// A plugin may draw its page by itself on a Mac: a guest.swift beside plugin.ts, a view in Swift that the Mac compiles and runs in a process of its own (OracleGuest). Its WebAssembly stays what it
// is: it calculates, keeps, has the tools and what was allowed, and its answer to `view` holds two things more: "guest", any JSON, the one value that the guest is handed, and "presses", the names it
// may say with a value of its own. Our parts stay, too: they stand wherever a guest cannot be shown.

extension Plugin {
  public static let guestSource = "guest.swift", mostGuest = 256 << 10
  public var guest: Data? { sources[Self.guestSource] }
  /// Where a guest is shown in this version. A tile that names one has its parts, until that comes
  public static let guestsIn: Set<PluginPlace> = [.page]
  /// the places it draws itself. Without a word about it that is its page
  public var guestPlaces: [PluginPlace] { guest == nil ? [] : (about.guest ?? about.places).filter(Self.guestsIn.contains) }
  /// its guest draws this place: then the value goes along with the view. atDoor: for an iPad or an iPhone, which cannot run what was compiled for a Mac
  public func draws(_ p: PluginPlace, atDoor: Bool = false) -> Bool { !atDoor && guestPlaces.contains(p) }
  /// what the hash gets of a guest: so the yes belongs to it, too. A plugin without one has the hash it always had
  static func guestSum(_ sources: [String: Data]) -> Data { sources[guestSource].map { Data(SHA256.hash(data: $0)) } ?? Data() }

  /// what macOS calls it beside its switch: one name for all languages, and plain letters, because it names a file, too
  public var guestName: String { Self.plain(about.name.en, or: id) }
  public static func plain(_ name: String, or id: String) -> String { let s = String(name.filter { $0.isLetter || $0.isNumber || $0 == " " || $0 == "-" }.prefix(40)); return s.allSatisfy { $0 == " " } ? id : s }

  func checkGuest() throws {
    guard let guest else {
      if about.guest != nil { throw PluginRefused("guest: there is no guest.swift in the folder") }
      return
    }
    guard guest.count <= Self.mostGuest else { throw PluginRefused("guest.swift is larger than \(Self.mostGuest >> 10) KB") }
    guard !guestPlaces.isEmpty else { throw PluginRefused("guest.swift has no place to draw in: \"places\": [\"page\"]") }
  }
}

extension PluginAnswer {
  /// what a guest may say: so many names, each so long, with a value of its own that is no longer than this
  public static let mostPresses = 20, longestPress = 40, longestValue = 2000
  /// The oracles that stand in what is shown, in our parts or in what a guest is handed: these can be opened, and no others
  public func names(of agents: [String]) -> Set<String> { (view?.agents ?? []).union((guest?.texts ?? []).intersection(agents)) }
}
extension JSON {
  /// every text that stands in it, for finding the ids of oracles
  var texts: Set<String> {
    switch self { case .string(let s): [s]; case .array(let a): a.reduce(into: []) { $0.formUnion($1.texts) }; case .object(let o): o.values.reduce(into: []) { $0.formUnion($1.texts) }; default: [] }
  }
}

/// in the list for whoever shows plugins: this one draws by itself. hash: of the plugin, and so of the yes. listed: its name in macOS's list
public struct PluginGuest: Codable, Equatable, Sendable {
  public var hash: String, places: [PluginPlace], listed: String
  public init?(_ p: Plugin) { if p.guestPlaces.isEmpty { return nil }; (hash, places, listed) = (p.hash, p.guestPlaces, p.guestName) }
}
/// The answer to `guest`: the source. Never a program: nobody could tell what it was made of
public struct GuestFiles: Codable, Equatable, Sendable {
  public var id: String, hash: String, name: String, source: Data
  public init?(_ p: Plugin) { guard let g = p.guest else { return nil }; (id, hash, name, source) = (p.id, p.hash, p.guestName, g) }
}
