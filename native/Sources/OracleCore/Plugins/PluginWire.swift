import CryptoKit
import Foundation

// What the Oracle One of a Mac, which runs the plugins, says to whoever shows them (Oracle Desk through a socket, a device through the door) and to the command `desk plugin`.
// There is no word here that switches one on by itself: a yes is a press in Oracle One, or it is signed in the chip of a device that the person allowed there, after a finger or a face (PluginFar.swift).

/// one line on the socket. `do`: list, add, call, pack, off, remove for an agent; look, press, card, guest and fares for an app that shows them (tiles and view: the same for one that is older than look)
public struct PluginAsk: Codable, Sendable {
  public var `do`: String
  public var id: String?, tool: String?, input: JSON?
  public var place: PluginPlace?, press: String?, value: String?, lang: String?
  /// "Try again": what was looked at a moment ago does not count
  public var again: Bool?
  /// with view and press: how large the tile is there
  public var size: PackSize?
  /// with look: what is on the screen there, and the sum of the list it has. calm: the battery is low, and nothing has to be new within five minutes
  public var wants: [PluginWanted]?, sum: String?, calm: Bool?
  /// with look and press: whose menu is open. Then `wants` are its lines, and only these are answered; with heard: whom the person has looked at
  public var of: ChatID?
  /// with card: where what was pressed stands on the screen (x, y from the top left corner of the main screen, width, height), for the card to grow out of
  public var at: [Double]?
  /// with card: "dark" or "light", so that the card looks like the page it grows out of
  public var look: String?
  /// a plugin that is put in: the bytes that were read, never a path
  public var manifest: Data?, wasm: Data?, sources: [String: Data]?
  /// It came as one file: who that says made it ("" when it says nobody), and which version it calls itself. Only words
  public var file: String?, number: Int?
  /// the folder of the one who asks, and by that its name
  public var from: String?
  /// With bind: the open half of the device's key, and its name. With bound, offer and say: which device. With say: what the yes is for, the Mac's word, and the signature over all of it
  public var key: Data?, name: String?, hand: String?, hash: String?, granted: [Want]?, word: String?, sign: Data?
  enum CodingKeys: String, CodingKey { case `do`, id, tool, input, place, press, value, lang, again, size, wants, sum, calm, at, look, manifest, wasm, sources, file, number, from, of, key, name, hand, hash, granted, word, sign }
  public init(do what: String, id: String? = nil, tool: String? = nil, input: JSON? = nil, place: PluginPlace? = nil, press: String? = nil, value: String? = nil, lang: String? = nil, again: Bool? = nil) {
    (self.do, self.id, self.tool, self.input, self.place, self.press, self.value, self.lang, self.again) = (what, id, tool, input, place, press, value, lang, again)
  }
  public init(adding p: Plugin) { self.init(do: "add", id: p.id); (manifest, wasm, sources) = (p.manifest, p.wasm, p.sources) }
  /// one that came as a file
  public init(adding f: PackFile, _ p: Plugin) { self.init(adding: p); (file, number) = (f.by ?? "", f.version) }
  /// everything that is on the screen, in one question
  public init(looking wants: [PluginWanted], sum: String?, lang: String, calm: Bool = false) { self.init(do: "look", lang: lang); (self.wants, self.sum, self.calm) = (wants, sum, calm ? true : nil) }
  /// Please show the card about it. It opens and can do nothing else: the yes on it is a press in Oracle One
  public init(card id: String, at: [Double]?) { self.init(do: "card", id: id); self.at = at }
  /// Everybody but whoever puts one in says little: a line may be so long
  public static let mostWords = 400_000, mostInput = 256 << 10
  /// Out of a line that anybody on this Mac can write, or a device. How deep and how large it is, is looked at first: a few hundred brackets in each other take the whole stack of a thread, and a
  /// list of three million numbers half a gigabyte
  public static func read(_ d: Data) throws -> PluginAsk {
    guard !JSON.isDeep(d) else { throw PluginRefused("what you say is deeper than \(JSON.deepest) levels") }
    struct Word: Decodable { var `do`: String }
    guard let w = try? JSONDecoder().decode(Word.self, from: d) else { throw PluginRefused("not understood") }
    guard w.do == "add" || d.count <= mostWords else { throw PluginRefused("\(PluginText.short(w.do)): what you say is larger than \(mostWords / 1000) KB") }
    guard let q = try? JSONDecoder().decode(PluginAsk.self, from: d) else { throw PluginRefused("not understood") }
    if let i = q.input, i.data.count > mostInput { throw PluginRefused("the input is larger than \(mostInput >> 10) KB") }
    return q
  }
  /// What a device may ask through the door. Not `add` nor `remove`, no tool, and not the card: that is on the Mac
  public static let atDoor: Set<String> = byHand.union(["look", "press", "off", "heard"])
  /// the way to a yes from a device, and only through the door
  public static let byHand: Set<String> = ["bind", "bound", "offer", "say"]
  /// where Oracle One listens on this Mac, for this account alone
  public static func socket(_ folder: String? = nil) -> String {
    let env = ProcessInfo.processInfo.environment
    return env["OC_NEXT_ONE_SOCK"] ?? (folder ?? env["OC_NEXT_DATA"] ?? NSHomeDirectory() + "/.config/oc-next") + "/one.sock"
  }
}

/// how a plugin stands there. waits: for the first yes. A newer version that waits beside one that is on: `next`
public enum PackState: String, Codable, Sendable { case on, off, waits }
/// Whoever a tool was called by last, when it changed something: `by` is an oracle's id ("demo-co/solis-oracle") or "", and only what it says of itself. say: its one line, sent for a minute
public struct PluginFed: Codable, Equatable, Sendable {
  public var by: String, at: Int, say: String?
  public init(by: String, at: Int, say: String? = nil) { (self.by, self.at, self.say) = (by, at, say) }
}
/// it takes much more than the others today: so many times as much, and who called it how often
public struct PluginHeavy: Codable, Equatable, Sendable {
  public var times: Int, by: String, calls: Int
  public init(times: Int, by: String, calls: Int) { (self.times, self.by, self.calls) = (times, by, calls) }
}

/// A plugin, for whoever shows it. rev: another number when there may be something else to see. From `about` on an older Oracle One says nothing: then it is on, and that is all one knows.
/// It is read kindly: a word nobody knows here never costs the whole list
public struct PluginShown: Codable, Equatable, Identifiable, Sendable {
  public var id: String, name: PluginWords, icon: String, places: [PluginPlace], rev: Int
  public var about: PluginWords?
  public var state = PackState.on
  /// counted by the host, one for each program that came; next: the one that waits for a yes beside it
  public var version: Int?, next: Int?
  /// the number on its icon, 1 to 99
  public var badge: Int?
  public var colour: PackColour
  /// Who says it put it in: an oracle's id, "" for somebody. nil: it came with the app
  public var maker: String?
  /// It came as a file: who that says made it, plain words, "" for nobody. nil: it came from its folder
  public var file: String?
  public var size = PackSize.small, fresh: Int?, fed: PluginFed?
  /// what it asks for, and how many tools it brings
  public var wants: [Want] = [], tools = 0
  /// switched off after its mistakes: why
  public var stopped: PluginStop.Kind?
  public var heavy: PluginHeavy?
  /// it came with the app
  public var isOurs = false
  /// It draws by itself on a Mac. (A device hears nothing of it: there the parts stand)
  public var guest: PluginGuest?
  /// where it would like to stand in the ring of an oracle
  public var ring: PluginRing?
  /// Never off: Activate places it on a screen, and nobody has to say yes
  public var isFree: Bool { isOurs && wants.isEmpty }

  public init(_ p: Plugin, rev: Int) {
    let a = p.about
    (id, name, icon, places, self.rev, about, colour, size, fresh, wants, tools, guest, ring) = (p.id, a.name, a.icon, a.places, rev, a.about, a.colour(of: p.id), a.size, a.fresh, a.wants.keys.sorted(), a.tools.count, PluginGuest(p), a.ring)
  }
  private enum CodingKeys: String, CodingKey { case id, name, icon, places, rev, about, state, version, next, badge, colour, maker, file, size, fresh, fed, wants, tools, stopped, heavy, isOurs, guest, ring }
  public init(from d: Decoder) throws {
    let c = try d.container(keyedBy: CodingKeys.self)
    func kind<T: Decodable>(_ k: CodingKeys) -> T? { (try? c.decodeIfPresent(T.self, forKey: k)) ?? nil }
    id = try c.decode(String.self, forKey: .id)
    (name, icon, rev) = (kind(.name) ?? PluginWords(th: id, en: id), kind(.icon) ?? "puzzlepiece", kind(.rev) ?? 0)
    places = (kind(.places) as [String]? ?? []).compactMap(PluginPlace.init)
    (about, version, next, badge, maker, file, fresh, fed, heavy, stopped, guest, ring) = (kind(.about), kind(.version), kind(.next), kind(.badge), kind(.maker), kind(.file), kind(.fresh), kind(.fed), kind(.heavy), kind(.stopped), kind(.guest), kind(.ring))
    // (a state nobody knows here is not taken for a yes)
    state = c.contains(.state) ? kind(.state) ?? .off : .on
    (colour, size, wants, tools, isOurs) = (kind(.colour) ?? .of(id), kind(.size) ?? .small, (kind(.wants) as [String]? ?? []).compactMap(Want.init), kind(.tools) ?? 0, kind(.isOurs) ?? false)
  }
}
/// one place that is on the screen of whoever asks. sum: of what it has already
public struct PluginWanted: Codable, Equatable, Sendable {
  public var id: String, place: PluginPlace, size: PackSize?, sum: String?
  /// in the menu of an oracle: what opens there, and not only the word at the right of its line
  public var open: Bool?
  public init(id: String, place: PluginPlace, size: PackSize? = nil, sum: String? = nil, open: Bool? = nil) { (self.id, self.place, self.size, self.sum, self.open) = (id, place, size, sum, open) }
}
/// One question of a device that is newer than this Mac may name a size or a place that nobody knows here. That one is skipped; the others are answered
extension KeyedDecodingContainer where Key == PluginAsk.CodingKeys {
  func decodeIfPresent(_ type: [PluginWanted].Type, forKey k: Key) throws -> [PluginWanted]? {
    try decodeIfPresent([Kindly].self, forKey: k)?.compactMap(\.wanted)
  }
}
private struct Kindly: Decodable { var wanted: PluginWanted?; init(from d: Decoder) throws { wanted = try? PluginWanted(from: d) } }
/// The answer to look: only what is another one than the asker has. all nil: the list is the same
public struct PluginLooked: Codable, Equatable, Sendable {
  public struct View: Codable, Equatable, Sendable {
    public var id: String, place: PluginPlace, size: PackSize?, sum: String, seen: PluginSeen
    public init(_ w: PluginWanted, sum: String, seen: PluginSeen) { (id, place, size, self.sum, self.seen) = (w.id, w.place, w.size, sum, seen) }
  }
  public var all: [PluginShown]?, sum: String?, views: [View]
  /// whose card stands on the Mac's screen at this moment; and whose page the person has just asked for on it ("Open"), said for a moment. Neither goes through the door
  public var card: String?, go: String?
  /// of whom the person wants to be reminded, set and due. nil: of nobody
  public var bells: [PluginBell]?
  public init(all: [PluginShown]? = nil, sum: String? = nil, views: [View] = []) { (self.all, self.sum, self.views) = (all, sum, views) }
  /// what an Oracle One answers: this, or the plain list that one gives which does not know look yet. nil: neither
  public static func read(_ d: Data) -> PluginLooked? {
    let j = JSONDecoder()
    if let l = try? j.decode(PluginLooked.self, from: d) { return l }
    return (try? j.decode([PluginShown].self, from: d)).map { PluginLooked(all: $0) }
  }
}
/// One reminder, as those who show it hear of it. chat, soul: the place, and the oracle it belongs to
public struct PluginBell: Codable, Equatable, Sendable {
  public var chat: ChatID, soul: String, remind: PluginRemind
  public init(chat: ChatID, soul: String, remind: PluginRemind) { (self.chat, self.soul, self.remind) = (chat, soul, remind) }
}
/// the answer to card
public struct PluginCard: Codable, Sendable { public var up: Bool, why: String?; public init(up: Bool, why: String? = nil) { (self.up, self.why) = (up, why) } }

/// What stands in a place now. parts nil and stopped nil: nothing to show, and no tile
public struct PluginSeen: Codable, Equatable, Sendable {
  public var rev: Int, parts: Parts?, stopped: PluginStop.Kind?
  /// the oracles that are named in it: their ids are made for this plugin alone, and only the host knows whose they are
  public var who: [PluginWho]
  /// what its guest is handed. A device gets it for nothing: it draws the parts
  public var guest: JSON?
  public init(rev: Int, parts: Parts? = nil, stopped: PluginStop.Kind? = nil, who: [PluginWho] = []) { (self.rev, self.parts, self.stopped, self.who) = (rev, parts, stopped, who) }
}
public struct PluginWho: Codable, Equatable, Sendable {
  public var id: String, chat: ChatID, name: String, computer: String
  /// what it does now, on the screen alone: the app says it, and the plugin hears nothing of it
  public var glance: Glance?
  public init(id: String, chat: ChatID, name: String, computer: String) { (self.id, self.chat, self.name, self.computer) = (id, chat, name, computer) }
}
extension Encodable {
  /// Twelve characters that are others when something in it is. rev counts for nothing: a new number alone is nothing new to see
  public var pluginSum: String {
    let e = JSONEncoder()
    e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    return SHA256.hash(data: (try? e.encode(self)) ?? Data()).prefix(6).map { String(format: "%02x", $0) }.joined()
  }
}
extension PluginSeen { public var sum: String { var s = self; s.rev = 0; return s.pluginSum } }
/// What became of a press. written: the notes, word for word, so that they can be shown and taken back. seen: what stands there after it, also when it was refused
public struct PluginPressed: Codable, Sendable {
  public var error: String?, written: [Note], notDone: [JSON], seen: PluginSeen?
  /// after a press that asked for a reminder: all there are now
  public var bells: [PluginBell]?
  public init(error: String? = nil, written: [Note] = [], notDone: [JSON] = [], seen: PluginSeen? = nil) { (self.error, self.written, self.notDone, self.seen) = (error, written, notDone, seen) }
}

extension Parts {
  /// the ids of oracles that stand in it
  public var agents: Set<String> {
    var all: Set<String> = []
    for p in parts { if case .rows(let r) = p { all.formUnion(r.compactMap(\.agent)) } else if case .faces(let f) = p { all.formUnion(f.map(\.agent)) } else if case .mascot(let m) = p, let a = m.agent { all.insert(a) } }
    for b in buttons { if case .open(let a) = b.deed { all.insert(a) } }
    return all
  }
}
extension Note {
  /// a plugin wrote it, after a press: which one
  public var plugin: String? { Self.plugin(by) }
  public static func plugin(_ by: String) -> String? { by.hasPrefix("plugin:") ? String(by.dropFirst(7)) : nil }
}
