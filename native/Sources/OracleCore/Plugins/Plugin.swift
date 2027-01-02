import CryptoKit
import Foundation

// A plugin is a folder that an agent made: what it says of itself (plugin.json) and a program that can only calculate (plugin.wasm). Everything the host knows of it comes out
// of these bytes, and they are read once: what was looked at, what has the hash and what runs are the same bytes. docs/plan-plugins.md

/// what the person can let it have
public enum Want: String, CaseIterable, Codable, Sendable, Comparable {
  case agents, tasks, note, oracle, remind
  /// what a plugin is shown by it, and could keep. The others are something it may wish for
  public var shows: Bool { self != .note && self != .remind }
  public static func < (a: Want, b: Want) -> Bool { a.rawValue < b.rawValue }
}
public enum PluginPlace: String, CaseIterable, Codable, Sendable {
  case tile, chat, button, page
  /// a line in the menu of an oracle, and what opens there (Oracle Desk, OracleMenu.swift)
  case oracle
  /// a figure on the screen of the Mac, over all apps (Oracle One, Mascot.swift). Only for those that come with the app: words of a stranger there could pass for those of macOS
  case screen
  /// the others come one day. Whoever names them, or one that nobody knows, has it said by `check`, and stands in the rest
  public static let ready: Set<PluginPlace> = [.tile, .page, .oracle, .screen]
}
/// How large a tile is. A plugin says with which it begins; the person changes it. Round is for the person alone: any tile can be made that small
public enum PackSize: String, CaseIterable, Codable, Sendable {
  case small, wide, tall, round
  /// what plugin.json may say
  public static let first: [PackSize] = [.small, .wide, .tall]
}
/// the ten colours of the faces, by the names a plugin may say
public enum PackColour: String, CaseIterable, Codable, Sendable {
  case gold, green, blue, copper, purple, red, teal, olive, pink, slate
  public var hex: String { OracleStore.palette[Self.allCases.firstIndex(of: self)!] }
  /// one that says none has the one of its id, as faces have
  public static func of(_ id: String) -> PackColour { allCases[OracleStore.palette.firstIndex(of: OracleStore.colour(id))!] }
}
/// one call of its own tools, with made-up numbers: so its card can show what it will look like
public struct PluginSample: Equatable, Sendable { public var tool: String, input: JSON }
/// what stands in plugin.json for a person: plain words, or one for each language
public struct PluginWords: Codable, Equatable, Sendable {
  public var th: String, en: String
  public init(th: String, en: String) { (self.th, self.en) = (th, en) }
  public func said(_ lang: String) -> String { lang == "th" ? th : en }
}
public struct PluginTool: Equatable, Sendable { public var name: String, about: String, input: JSON }
/// No, and why: it goes to an agent, so it is in English and says what would be right
public struct PluginRefused: Error, CustomStringConvertible, Sendable, Equatable { public var why: String; public init(_ why: String) { self.why = why }; public var description: String { why } }

public struct Plugin: Identifiable, Sendable {
  /// the name of its folder
  public let id: String
  public let about: PluginAbout
  /// SHA-256 over the SHA-256 of both files, and of a guest. A yes belongs to it (PluginGuest.swift)
  public let hash: String
  public let manifest: Data, wasm: Data
  /// its source, by the path in the folder, for whoever changes it next. The host only keeps it
  public let sources: [String: Data]
  public var short: String { String(hash.prefix(12)) }

  /// Oracle Desk's own pages and items: no plugin is called like one of them
  public static let taken: Set<String> = ["computers", "teams", "sessions", "works", "tasks", "canvas", "rooms", "voice", "ranks", "desk", "pins", "apps", "settings"]
  /// Those that come with the app. The host reads them out of its own bundle alone, and refuses an `add` under their names
  public static let ours: Set<String> = ["plan-left", "who-waits", "deploys", "one-thing", "ready-words", "remind-me", "bud", "bring", "mascot"]
  /// Of ours those that are good for something with nothing allowed: they are on from the first start, as if nothing had been asked for, and what they want waits for the yes
  public static let ready: Set<String> = ["one-thing", "remind-me"]
  /// What one of ours is allowed from the first start: a wish that shows it nothing, comes only from a press, and does nothing but bring somebody to the front of this very page
  public static let given: [String: Set<Want>] = ["remind-me": [.remind]]
  public static let mostManifest = 32 << 10, mostWasm = 2 << 20, mostSources = 1 << 20, mostFiles = 60
  public init(id: String, manifest: Data, wasm: Data, sources: [String: Data] = [:]) throws {
    guard id.wholeMatch(of: /[a-z][a-z0-9-]{1,23}/) != nil else { throw PluginRefused("the folder is called \"\(PluginText.short(id))\". Its name is the id: a-z, 0-9 and -, 2 to 24 characters, a letter first, for example who-waits") }
    guard !Self.taken.contains(id) else { throw PluginRefused("\"\(id)\" is a part of Oracle Desk itself. Call it something else") }
    guard manifest.count <= Self.mostManifest else { throw PluginRefused("plugin.json is larger than 32 KB") }
    guard wasm.count <= Self.mostWasm else { throw PluginRefused("plugin.wasm is larger than 2 MB") }
    guard wasm.starts(with: [0, 0x61, 0x73, 0x6D, 1, 0, 0, 0]) else { throw PluginRefused("plugin.wasm is no WebAssembly program") }
    // (they may come over a socket, and `write` makes paths of these names)
    for name in sources.keys { let own = name.hasPrefix("src/") ? String(name.dropFirst(4)) : name; guard !own.contains("/"), name.utf8.count <= 200, Self.isSource(own) else { throw PluginRefused("\"\(PluginText.short(name))\" is no name of a source") } }
    guard sources.count <= Self.mostFiles, sources.values.reduce(0, { $0 + $1.count }) <= Self.mostSources else { throw PluginRefused("its sources are more than 1 MB or \(Self.mostFiles) files") }
    about = try PluginAbout(manifest)
    (self.id, self.manifest, self.wasm, self.sources) = (id, manifest, wasm, sources)
    hash = SHA256.hash(data: Data(SHA256.hash(data: manifest)) + Data(SHA256.hash(data: wasm)) + Self.guestSum(sources)).map { String(format: "%02x", $0) }.joined()
    try checkGuest()
  }

  /// Out of a folder. Each file is opened once, and only when it is a file itself: through a link its maker could change it after it was looked at
  /// called: its id, when the folder is not named after it (the host's own copies are named by their hash)
  public static func read(_ folder: URL, called id: String? = nil) throws -> Plugin {
    let folder = folder.standardizedFileURL
    var all: [String: Data] = [:], size = 0
    for dir in ["", "src/"] {
      for name in ((try? FileManager.default.contentsOfDirectory(atPath: folder.path + "/" + dir)) ?? []).sorted() where isSource(name) {
        all[dir + name] = try bytes(folder.path + "/" + dir + name, dir + name, most: mostSources)
        size += all[dir + name]!.count
        guard size <= mostSources, all.count <= mostFiles else { throw PluginRefused("its sources are more than 1 MB or \(mostFiles) files") }
      }
    }
    let manifest = try bytes(folder.path + "/plugin.json", "plugin.json", most: mostManifest), wasm = try bytes(folder.path + "/plugin.wasm", "plugin.wasm", most: mostWasm)
    return try Plugin(id: id ?? folder.lastPathComponent, manifest: manifest, wasm: wasm, sources: all)
  }
  private static func isSource(_ name: String) -> Bool { !name.hasPrefix(".") && ["swift", "ts", "rs", "zig", "c", "h", "toml", "lock", "md", "txt"].contains((name as NSString).pathExtension) }
  public static func bytes(_ path: String, _ name: String, most: Int) throws -> Data {
    let f = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
    guard f >= 0 else { throw PluginRefused(errno == ELOOP ? "\(name) is a link. It has to be a file of its own" : errno == ENOENT ? "there is no \(name) in \((path as NSString).deletingLastPathComponent)" : "\(name) cannot be read: \(String(cString: strerror(errno)))") }
    defer { close(f) }
    var s = stat()
    guard fstat(f, &s) == 0, s.st_mode & S_IFMT == S_IFREG else { throw PluginRefused("\(name) is no plain file") }
    var d = Data(), part = [UInt8](repeating: 0, count: 65536)
    while d.count <= most { let n = Darwin.read(f, &part, part.count); if n <= 0 { break }; d.append(contentsOf: part[0..<n]) }
    guard d.count <= most else { throw PluginRefused("\(name) is larger than \(most >> 10) KB") }
    return d
  }
  /// writes the bytes that were read, never the files they came from
  public func write(_ folder: URL) throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    if sources.keys.contains(where: { $0.hasPrefix("src/") }) { try FileManager.default.createDirectory(at: folder.appending(path: "src"), withIntermediateDirectories: true) }
    for (name, d) in sources.merging(["plugin.json": manifest, "plugin.wasm": wasm], uniquingKeysWith: { $1 }) { try d.write(to: folder.appending(path: name), options: .atomic) }
  }
  /// May this one take the place of `old` without a press? Only when it says the same of itself, may see and do nothing, draws by itself as before, and comes from the same oracle
  public func follows(_ old: Plugin, granted: Set<Want>, sameMaker: Bool) -> Bool { id == old.id && manifest == old.manifest && guest == old.guest && granted.isEmpty && sameMaker }
}

/// A button of its own in the ring round a face that is held: where it would like to stand, and what it says when one means it. It is a wish. Where the person puts it counts more
public struct PluginRing: Codable, Equatable, Sendable {
  /// the smaller stands earlier; ours have 10, 20, 30 and 40
  public var weight: Int, about: PluginWords?
  public static let weights = 1...99
  public init(weight: Int, about: PluginWords? = nil) { (self.weight, self.about) = (weight, about) }
}

// ── plugin.json ──
public struct PluginAbout: Equatable, Sendable {
  public var name: PluginWords, about: PluginWords
  /// the name of an SF Symbol. One nobody knows gets a puzzle piece
  public var icon: String
  /// each with the plugin's own reason
  public var wants: [Want: PluginWords]
  public var places: [PluginPlace]
  public var tools: [PluginTool]
  /// with which size its tile begins; and after so many seconds without a call that changed something it is shown as old. nil: never
  public var size = PackSize.small, fresh: Int?
  /// what it said, or what its id has: `colour(of:)`
  public var colour: PackColour?
  public var sample: [PluginSample] = []
  /// nil: it stands in the list alone, until the person brings it into the ring
  public var ring: PluginRing?
  /// the places its guest.swift draws; nil: its page (PluginGuest.swift)
  public var guest: [PluginPlace]?
  /// places that are skipped, and what its maker should think of: for `check`
  public private(set) var left: [String] = [], careful: [String] = []
  public func colour(of id: String) -> PackColour { colour ?? .of(id) }

  public init(_ d: Data) throws {
    let j: JSON
    do { j = try JSON.read(d) } catch { throw PluginRefused("plugin.json is no JSON: \(error)") }
    guard case .object(let o) = j else { throw PluginRefused("plugin.json holds one object: { \"api\": 1, … }") }
    let known = ["api", "name", "about", "icon", "wants", "places", "tools", "size", "fresh", "colour", "sample", "guest", "ring"]
    if let x = o.keys.sorted().first(where: { !known.contains($0) }) { throw PluginRefused("plugin.json: nothing is called \"\(PluginText.short(x))\"; it has \(known.joined(separator: ", "))") }
    guard o["api"] == .number(1) else { throw PluginRefused("api: this app speaks 1") }
    name = try Self.words(o["name"], "name", most: 40)
    for w in [name.th, name.en] {
      if let x = Self.poses(w) { throw PluginRefused("name: \"\(w)\" sounds like \(x) itself. Call it something else") }
      if Self.pages.contains(Self.plain(w)) { throw PluginRefused("name: \"\(w)\" is a page of Oracle Desk itself. Call it something else") }
    }
    about = try Self.words(o["about"], "about", most: 200)
    guard let i = o["icon"] == nil ? "puzzlepiece" : o["icon"]?.string, i.wholeMatch(of: /[a-z0-9.]{1,60}/) != nil else { throw PluginRefused("icon: the name of an SF Symbol, for example \"hourglass\"") }
    icon = i
    var wants: [Want: PluginWords] = [:]
    if let w = o["wants"] {
      guard case .object(let all) = w else { throw PluginRefused("wants: an object, each with its reason: { \"agents\": \"to see who waits\" }") }
      for (k, v) in all.sorted(by: { $0.key < $1.key }) {
        guard let x = Want(rawValue: k) else { throw PluginRefused("wants: there is no \"\(PluginText.short(k))\" to want; there are \(Want.allCases.map(\.rawValue).joined(separator: ", "))") }
        wants[x] = try Self.words(v, "wants.\(k)", most: 200)
      }
    }
    self.wants = wants
    // (one that is not known here is skipped: it may be meant for a newer app, and the rest of the plugin is as good as before)
    var left: [String] = []
    places = try (try Self.list(o["places"], "places")).compactMap { p in
      guard let s = p.string else { throw PluginRefused("places: \(p.kind) is no place; there is \(Self.names(PluginPlace.ready))") }
      guard let x = PluginPlace(rawValue: s) else { left.append("places: no place is called \"\(PluginText.short(s))\"; there is \(Self.names(PluginPlace.ready))"); return nil }
      guard PluginPlace.ready.contains(x) else { left.append("places: \"\(s)\", not yet; there is \(Self.names(PluginPlace.ready))"); return nil }
      return x
    }
    guard Set(places).count == places.count else { throw PluginRefused("places: one of them stands there twice") }
    tools = try (try Self.list(o["tools"], "tools")).enumerated().map { try Self.tool($1, "tools[\($0)]") }
    guard tools.count <= 8 else { throw PluginRefused("tools: up to 8, not \(tools.count)") }
    guard Set(tools.map(\.name)).count == tools.count else { throw PluginRefused("tools: two of them have one name") }
    guard !places.isEmpty || !tools.isEmpty else { throw PluginRefused("it has no place and no tool, so nothing could ever call it" + (left.isEmpty ? "" : ". " + left.joined(separator: ". "))) }
    if let v = o["size"] { guard let x = v.string.flatMap(PackSize.init), PackSize.first.contains(x) else { throw PluginRefused("size: \(v.kind); there is \(PackSize.first.map(\.rawValue).joined(separator: ", "))") }; size = x }
    if let v = o["fresh"] { guard let n = v.number, n == n.rounded(), n >= 60, n <= 2_678_400 else { throw PluginRefused("fresh: whole seconds, 60 to 2678400 (a month)") }; fresh = Int(n) }
    if let v = o["colour"] { guard let x = v.string.flatMap(PackColour.init) else { throw PluginRefused("colour: \(v.kind); there is \(PackColour.allCases.map(\.rawValue).joined(separator: ", "))") }; colour = x }
    if let v = o["ring"] {
      guard case .object(let x) = v, x.keys.allSatisfy({ ["weight", "about"].contains($0) }) else { throw PluginRefused("ring: { \"weight\": 45, \"about\": \"…\" }, the second only if you want one") }
      guard let n = x["weight"]?.number, n == n.rounded(), PluginRing.weights.contains(Int(exactly: n) ?? 0) else { throw PluginRefused("ring.weight: a whole number, \(PluginRing.weights.lowerBound) to \(PluginRing.weights.upperBound). The smaller stands earlier: Chat has 10, Last shot 20, Task 30, Worktree 40") }
      guard places.contains(.oracle) else { throw PluginRefused("ring: it stands round an oracle, so places needs \"oracle\"") }
      ring = PluginRing(weight: Int(n), about: x["about"] == nil ? nil : try Self.words(x["about"], "ring.about", most: 40))
    }
    let calls = try Self.list(o["sample"], "sample"), tools = tools
    guard calls.count <= 8 else { throw PluginRefused("sample: up to 8 calls, not \(calls.count)") }
    sample = try calls.enumerated().map { i, c in
      guard case .object(let x) = c, x.keys.allSatisfy({ ["tool", "input"].contains($0) }), let n = x["tool"]?.string else { throw PluginRefused("sample[\(i)]: { \"tool\": \"set\", \"input\": { … } }") }
      guard let t = tools.first(where: { $0.name == n }) else { throw PluginRefused("sample[\(i)]: it has no tool \"\(PluginText.short(n))\"") }
      let input = x["input"] ?? .object([:])
      if let w = PluginInput.wrong(input, t.input) { throw PluginRefused("sample[\(i)]: \(w)") }
      return PluginSample(tool: n, input: input)
    }
    if o["guest"] != nil {
      let all = try Self.list(o["guest"], "guest").map { $0.string ?? "" }, own = places.map(\.rawValue)
      guard !all.isEmpty, Set(all).count == all.count, all.allSatisfy(own.contains) else { throw PluginRefused("guest: which of its places guest.swift draws; its places are \(own.joined(separator: ", "))") }
      guest = all.compactMap(PluginPlace.init)
    }
    if let n = [name.th, name.en].first(where: { $0.count > 14 }) { careful.append("name: \"\(n)\" is longer than 14 letters, and is cut under its icon") }
    if places.contains(.oracle), wants[.oracle] == nil { careful.append("oracle: without \"wants\": { \"oracle\": \"…\" } it does not hear whose menu is open. It may offer words all the same") }
    if places.contains(.tile) || places.contains(.page), !tools.isEmpty, sample.isEmpty { careful.append("sample: without one its card shows it empty. Up to 8 calls of its own tools, with made-up numbers") }
    self.left = left
  }
  private static func plain(_ w: String) -> String { w.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil).filter { $0.isLetter || $0.isNumber } }
  /// whose name this one sounds like, when that is none that anybody may say of itself
  public static func poses(_ w: String) -> String? { let p = plain(w); return ["Oracle One", "Oracle Desk", "Claude"].first { p.contains($0.lowercased().filter { $0 != " " }) } }
  /// what our own pages are called, in both languages
  private static let pages = Set(["Computers", "Teams", "Session", "Sessions", "Projects", "Tasks", "Canvas", "Apps", "เครื่อง", "ทีม", "งาน", "สิ่งที่ต้องทำ", "กระดาน", "แอป"].map(plain))
  private static func names(_ p: Set<PluginPlace>) -> String { PluginPlace.allCases.filter(p.contains).map(\.rawValue).joined(separator: ", ") }
  private static func list(_ j: JSON?, _ at: String) throws -> [JSON] {
    guard let j else { return [] }
    guard let a = j.array else { throw PluginRefused("\(at): a list") }
    return a
  }
  private static func words(_ j: JSON?, _ at: String, most: Int) throws -> PluginWords {
    let right = "\(at): words, or { \"th\": \"…\", \"en\": \"…\" }"
    switch j {
    case .string(let s)?: let w = try line(s, at, most); return PluginWords(th: w, en: w)
    case .object(let o)?:
      guard let one = o["en"]?.string ?? o["th"]?.string, o.keys.allSatisfy({ ["th", "en"].contains($0) }), o.values.allSatisfy({ $0.string != nil }) else { throw PluginRefused(right) }
      return PluginWords(th: try line(o["th"]?.string ?? one, at, most), en: try line(o["en"]?.string ?? one, at, most))
    default: throw PluginRefused(right)
    }
  }
  private static func line(_ s: String, _ at: String, _ most: Int) throws -> String {
    guard !PluginText.hides(s), !s.contains(where: \.isNewline) else { throw PluginRefused("\(at): it has a character nobody can see, or more than one line") }
    let w = s.trimmingCharacters(in: .whitespaces)
    guard !w.isEmpty, w.unicodeScalars.count <= most else { throw PluginRefused("\(at): 1 to \(most) characters, not \(w.unicodeScalars.count)") }
    return w
  }
  // What a tool says of itself is read by every agent that has `desk mcp`, before anybody calls it. So it is short, all of it together: the free words, and everything else that is written by hand.
  // And it is exact: the model behind an agent takes no request at all with a schema in it that is none
  static let mostWords = 200, mostRest = 1000
  private static func tool(_ j: JSON, _ at: String) throws -> PluginTool {
    guard case .object(let o) = j, let n = o["name"]?.string, let a = o["about"]?.string else { throw PluginRefused("\(at): { \"name\": \"set\", \"about\": \"…\", \"input\": { \"type\": \"object\" } }") }
    if let x = o.keys.sorted().first(where: { !["name", "about", "input"].contains($0) }) { throw PluginRefused("\(at): nothing is called \"\(PluginText.short(x))\"; it has name, about, input") }
    guard n.wholeMatch(of: /[a-z][a-z0-9_]{0,19}/) != nil else { throw PluginRefused("\(at).name: a-z, 0-9 and _, up to 20 characters, a letter first") }
    let input = o["input"] ?? .object(["type": .string("object")])
    guard input["type"] == .string("object") else { throw PluginRefused("\(at).input: a JSON Schema with \"type\": \"object\"") }
    var count = (words: try line(a, "\(at).about", mostWords).unicodeScalars.count, rest: 0)
    try schema(input, "\(at).input", 0, &count)
    guard count.words <= mostWords else { throw PluginRefused("\(at): about and all the descriptions in its input are \(count.words) characters together, more than \(mostWords)") }
    guard count.rest <= mostRest else { throw PluginRefused("\(at): the names, the choices and the patterns in its input are \(count.rest) characters together, more than \(mostRest)") }
    return PluginTool(name: n, about: a.trimmingCharacters(in: .whitespaces), input: input)
  }
  private static let keys = ["type", "properties", "required", "enum", "items", "description", "pattern", "minimum", "maximum", "minLength", "maxLength", "minItems", "maxItems", "additionalProperties"]
  /// what the input itself may say; the others are for the fields in it
  private static let top = ["type", "properties", "required", "description", "additionalProperties"]
  private static func schema(_ j: JSON, _ at: String, _ deep: Int, _ count: inout (words: Int, rest: Int)) throws {
    guard case .object(let o) = j, deep < 6 else { throw PluginRefused("\(at): an object, and not deeper than 6") }
    let keys = deep == 0 ? top : Self.keys
    for (k, v) in o.sorted(by: { $0.key < $1.key }) {
      let here = "\(at).\(PluginText.short(k))"
      switch k {
      case "description":
        guard let s = v.string else { throw PluginRefused("\(here): words") }
        count.words += try line(s, here, mostWords).unicodeScalars.count
      case "properties":
        guard case .object(let p) = v, p.count <= 20 else { throw PluginRefused("\(here): an object with up to 20 fields") }
        for (n, x) in p.sorted(by: { $0.key < $1.key }) {
          guard n.wholeMatch(of: /[a-zA-Z0-9_.-]{1,40}/) != nil else { throw PluginRefused("\(here): a field is called with a-z, A-Z, 0-9, _, . and -, up to 40 characters, not \"\(PluginText.short(n))\"") }
          count.rest += n.count
          try schema(x, "\(here).\(n)", deep + 1, &count)
        }
      case _ where !keys.contains(k): throw PluginRefused("\(at): nothing is called \"\(PluginText.short(k))\" here; it has \(keys.joined(separator: ", "))")
      case "items": try schema(v, here, deep + 1, &count)
      case "enum":
        guard let a = v.array, (1...30).contains(a.count), !twice(a) else { throw PluginRefused("\(here): a list of 1 to 30, none twice") }
        for x in a { switch x { case .string(let s): count.rest += try line(s, here, 40).unicodeScalars.count; case .number: count.rest += x.line.count; default: throw PluginRefused("\(here): words or numbers") } }
      case "required":
        let fields: [String] = if case .object(let p)? = o["properties"] { p.keys.sorted() } else { [] }
        guard let a = v.array, !twice(a), a.allSatisfy({ $0.string.map(fields.contains) == true }) else { throw PluginRefused("\(here): names of its fields, none twice; there \(fields.isEmpty ? "is none" : "are \(fields.joined(separator: ", "))")") }
      case "pattern":
        guard let s = v.string, isPattern(try line(s, here, 100)) else { throw PluginRefused("\(here): a regular expression as JavaScript knows it, for example \"^[0-9]+$\"") }
        count.rest += s.unicodeScalars.count
      case "type":
        let all = v.array ?? [v]
        guard !all.isEmpty, !twice(all), all.allSatisfy({ $0.string.map { PluginInput.types[$0] != nil } == true }) else { throw PluginRefused("\(here): one of \(PluginInput.types.keys.sorted().joined(separator: ", ")), or a list of them, none twice") }
      case "additionalProperties": guard case .bool = v else { throw PluginRefused("\(here): true or false") }
      case "minimum", "maximum": guard v.number != nil else { throw PluginRefused("\(here): a number") }
      default: guard let n = v.number, n == n.rounded(), n >= 0 else { throw PluginRefused("\(here): a whole number from 0") }
      }
    }
  }
  private static func twice(_ a: [JSON]) -> Bool { a.indices.contains { i in a[..<i].contains(a[i]) } }
  /// It can be read, and by others than us: what only this Mac's own expressions know (`(?i)`, `a++`) is none
  private static func isPattern(_ s: String) -> Bool {
    guard (try? NSRegularExpression(pattern: s)) != nil else { return false }
    let plain = s.replacing(/\\./, with: "x").replacing(/\[[^\]]*\]/, with: "x")
    return plain.firstMatch(of: /\(\?[^:=!]|[*+?}]\+/) == nil
  }
}

/// The simple mistakes of whoever calls a tool, said before the plugin runs: what is required, of which type, and one of which. `pattern` and the rest are the plugin's own work
public enum PluginInput {
  static let types = ["string": "words are wanted", "integer": "a whole number is wanted", "number": "a number is wanted", "boolean": "true or false is wanted", "array": "a list is wanted", "object": "an object is wanted", "null": "null is wanted"]
  public static func wrong(_ input: JSON, _ schema: JSON) -> String? {
    guard case .object(let o) = input else { return "the input is an object: { … }" }
    for r in schema["required"]?.array ?? [] { if let n = r.string, o[n] == nil { return "\(n) is missing" } }
    guard case .object(let fields)? = schema["properties"] else { return nil }
    for (n, f) in fields.sorted(by: { $0.key < $1.key }) {
      guard let v = o[n] else { continue }
      if let t = f["type"] {
        let all = (t.array ?? [t]).compactMap(\.string)
        if !all.contains(where: { fits(v, $0) }) { return "\(n): \(all.compactMap { types[$0] }.joined(separator: ", or "))" }
      }
      if let e = f["enum"]?.array, !e.contains(v) { return "\(n): one of \(e.map(\.line).joined(separator: ", "))" }
    }
    return nil
  }
  private static func fits(_ v: JSON, _ type: String) -> Bool {
    switch (v, type) { case (.string, "string"), (.number, "number"), (.bool, "boolean"), (.array, "array"), (.object, "object"), (.null, "null"): true; case (.number(let n), "integer"): n == n.rounded(); default: false }
  }
}
