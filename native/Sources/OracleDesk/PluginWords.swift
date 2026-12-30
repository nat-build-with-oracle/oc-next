import AppKit
import OracleCore
import OracleKit
import OracleRun
import SwiftUI

// `desk plugin …`: how an agent makes a plugin. (What it asks the app is in PluginAsks.swift.) These need no app and touch nothing of the person's: a new folder, its program, and a run on made-up oracles, in the same
// runner and with the same parts as in the app. Nothing here switches a plugin on or gives it a permission; `--grant` is for a try alone.

@MainActor enum PluginWords {
  static func run(_ a: [String]) -> Int32 {
    var a = a
    let what = a.isEmpty ? "help" : a.removeFirst()
    do {
      switch what {
      case "help", "--help":
        guard a.isEmpty || a == ["guest"] || a == ["menu"] else { throw PluginRefused("there is desk plugin help, desk plugin help menu, and desk plugin help guest") }
        print(a.isEmpty ? PluginHelp.text : a == ["menu"] ? PluginMenuMade.help : GuestHelp.text)
      case "new": try new(a)
      case "build": try build(folder(a, "build"))
      case "check": let f = try folder(a, "check"); if f.pathExtension == "app" { say(try GuestWords.check(app: f)) } else { try check(f) }
      case "wrap": say(try GuestWords.wrap(a, at))
      case "try": try tries(a)
      case let w where PluginAsks.commands.contains(w):
        let d = try PluginAsks.typed(w, a)
        FileHandle.standardOutput.write(d.last == 10 ? d : d + Data([10]))
        return PluginAsks.isNo(d) ? 1 : 0
      default: throw PluginRefused("desk plugin has no \"\(what)\"; it has help, new, build, check, try, \(PluginAsks.commands.joined(separator: ", "))")
      }
      return 0
    } catch {
      say(PluginEnvelope.error(error))
      return 1
    }
  }
  /// (written at once: what it took comes after it, also when both go into one file)
  private static func say(_ j: JSON) { FileHandle.standardOutput.write(j.data + Data([10])) }
  private static func aside(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }
  private static func folder(_ a: [String], _ what: String) throws -> URL {
    guard a.count < 2, a.first?.hasPrefix("-") != true else { throw PluginRefused("desk plugin \(what) [FOLDER]") }
    return at(a.first ?? ".")
  }
  private static func at(_ path: String) -> URL { URL(fileURLWithPath: (path as NSString).expandingTildeInPath).standardizedFileURL }

  private static func new(_ all: [String]) throws {
    var a = all.filter { $0 != "--guest" }, isMenu = false
    let drawsItself = a.count < all.count
    if let i = a.firstIndex(of: "--place") {
      guard i + 1 < a.count, ["oracle", "tile"].contains(a[i + 1]) else { throw PluginRefused("--place: oracle (in the menu of an oracle) or tile") }
      isMenu = a[i + 1] == "oracle"
      a.removeSubrange(i...i + 1)
    }
    guard a.count == 1, let id = a.first, !(isMenu && drawsItself) else { throw PluginRefused("desk plugin new ID [--place oracle | --guest], for example desk plugin new who-waits") }
    guard id.wholeMatch(of: /[a-z][a-z0-9-]{1,23}/) != nil else { throw PluginRefused("ID: a-z, 0-9 and -, 2 to 24 characters, a letter first") }
    let to = at(id)
    guard !FileManager.default.fileExists(atPath: to.path) else { throw PluginRefused("there is a \(id) here already") }
    try FileManager.default.createDirectory(at: to, withIntermediateDirectories: false)
    for (name, words) in drawsItself ? GuestWords.files() : isMenu ? [("plugin.json", PluginMenuMade.manifest), ("plugin.ts", PluginMenuMade.program), ("json.ts", PluginMade.json)] : [("plugin.json", PluginMade.manifest()), ("plugin.ts", PluginMade.program), ("json.ts", PluginMade.json)] { try Data(words.utf8).write(to: to.appending(path: name)) }
    say(.object(["ok": .bool(true), "made": .string(to.path), "next": .string("change plugin.json and plugin.ts\(drawsItself ? " and guest.swift" : ""), then: desk plugin build \(id)")]))
  }

  /// One fixed line, in a folder of its own with nothing but the .ts files in it: no setting that lies beside them can make the compiler run something
  private static func build(_ from: URL) throws {
    let names = ((try? FileManager.default.contentsOfDirectory(atPath: from.path)) ?? []).filter { $0.hasSuffix(".ts") }.sorted()
    guard names.contains("plugin.ts") else { throw PluginRefused("there is no plugin.ts in \(from.path). build knows AssemblyScript alone; desk plugin help has the lines for Rust, Zig and C") }
    let box = FileManager.default.temporaryDirectory.appending(path: "desk-plugin-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: box, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: box) }
    for n in names { try Plugin.bytes(from.path + "/" + n, n, most: Plugin.mostSources).write(to: box.appending(path: n)) }
    let p = Process(), out = Pipe()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    p.arguments = ["bunx", "--package", "assemblyscript@0.28.21", "asc", "plugin.ts", "-o", "plugin.wasm", "-O1", "--noAssert", "--debug", "--runtime", "stub", "--use", "abort="]
    (p.currentDirectoryURL, p.standardOutput, p.standardError, p.standardInput) = (box, out, out, FileHandle.nullDevice)
    try p.run()
    let said = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    p.waitUntilExit()
    guard p.terminationStatus != 127 else { throw PluginRefused("bun is not here: https://bun.sh") }
    guard p.terminationStatus == 0, let wasm = try? Plugin.bytes(box.path + "/plugin.wasm", "plugin.wasm", most: Plugin.mostWasm) else { aside(said.split(separator: "\n").filter { !$0.hasPrefix("Resolv") && !$0.hasPrefix("Saved lockfile") }.joined(separator: "\n")); throw PluginRefused("it does not compile") }
    try wasm.write(to: from.appending(path: "plugin.wasm"), options: .atomic)
    let guest = try GuestWords.build(from)
    say(.object(["ok": .bool(true), "made": .string(from.appending(path: "plugin.wasm").path), "bytes": .number(Double(wasm.count))].merging(guest.map { ["guest": .string("guest.swift compiles"), "guest_bytes": .number(Double($0))] } ?? [:]) { a, _ in a }))
  }

  private static func check(_ from: URL) throws {
    let p = try Plugin.read(from), wants = Set(p.about.wants.keys)
    let bare = PluginSeat(p), cost = try bare.look()
    bare.hasIcon = { Symbols.has($0) }
    var left = p.about.left
    if !Symbols.has(p.about.icon) { left.append("icon: no SF Symbol is called \"\(p.about.icon)\", it gets a puzzle piece") }
    for place in p.about.places {
      for granted in wants.isEmpty ? [[]] : [[], wants] {
        bare.granted = granted
        do { left += try Self.looks(bare, place).flatMap(\.left).map { "\(place.rawValue): \($0)" } } catch { throw PluginRefused("its view with \(granted.isEmpty ? "nothing" : "everything it wants") allowed \(error)") }
      }
    }
    // what it looks like with its own made-up numbers, and what of it has no room in which size
    var room: [String] = []
    let full = PluginSeat(p, granted: wants), world = PluginWorld.made(lang: "en")
    full.hasIcon = bare.hasIcon
    do { try full.sample(world) } catch { throw PluginRefused("its sample: \(error)") }
    for place in p.about.places where !p.about.sample.isEmpty && place != .oracle {
      let a: PluginAnswer
      do { a = try full.view(place, world).answer } catch { throw PluginRefused("its view after its sample \(error)") }
      left += a.left.map { "\(place.rawValue): \($0)" }
      if place == .tile, let v = a.view { room = PartsRoom.missing(v) }
    }
    // in the menu of an oracle: the word at the right of its line, and what it offers to send
    var menu: [String: JSON] = [:]
    if p.about.places.contains(.oracle) {
      let a: [PluginAnswer]
      do { a = try Self.looks(full, .oracle) } catch { throw PluginRefused("its view in a menu after its sample \(error)") }
      let says = a[1].view.map { v in v.parts.flatMap { x in if case .say(let t) = x { t } else { [String]() } } } ?? []
      menu = ["menu": .object(["word": (a[0].view?.short(world.now)?.words).map(JSON.string) ?? .null, "says": .array(says.map(JSON.string))])]
      if a[1].view == nil { left.append("oracle: nothing opens there with everything it wants allowed") }
    }
    let guest = try GuestWords.check(p, bare) + menu.map { ($0.key, $0.value) }
    say(.object(["ok": .bool(true), "no_room": .array(room.map(JSON.string)), "careful": .array(p.about.careful.map(JSON.string)), "id": .string(p.id), "hash": .string(p.hash), "bytes": .number(Double(p.wasm.count)), "wants": .array(wants.sorted().map { .string($0.rawValue) }), "places": .array(p.about.places.map { .string($0.rawValue) }),
      "tools": .array(p.about.tools.map { .string($0.name) }), "sources": .array(p.sources.keys.sorted().map(JSON.string)), "left_out": .array(NSOrderedSet(array: left).compactMap { ($0 as? String).map(JSON.string) }), "memory_mb": .number(mb(cost.memory))].merging(guest) { a, _ in a }))
  }

  /// a place as it looks: a tile or a page once, and in the menu of an oracle its line and what opens
  private static func looks(_ s: PluginSeat, _ place: PluginPlace) throws -> [PluginAnswer] {
    let w = PluginWorld.made(lang: "en")
    guard place == .oracle, let m = w.menu(of: "Solis") else { return [try s.view(place, w).answer] }
    return [try s.view(.oracle, m, isRow: true).answer, try s.view(.oracle, m).answer]
  }

  // ── a try ──
  private static func tries(_ a: [String]) throws {
    let known = ["store", "grant", "now", "lang", "with", "look", "width", "shot", "size", "state", "say", "moves", "walk", "oracle"]
    var words: [String] = [], set: [String: String] = [:], rest = a[...]
    while let w = rest.popFirst() {
      guard w.hasPrefix("--") else { words.append(w); continue }
      let k = String(w.dropFirst(2))
      if k == "moves" { set[k] = "on"; continue }
      guard known.contains(k), let v = rest.popFirst() else { throw PluginRefused(known.contains(k) ? "\(w) needs something after it" : "try has no \(w); it has \(known.map { "--" + $0 }.joined(separator: ", "))") }
      set[k] = v
    }
    if let l = set["look"], !["dark", "light"].contains(l) { throw PluginRefused("--look: dark or light") }
    if let w = set["width"], Double(w).map({ (240...2000).contains($0) }) != true { throw PluginRefused("--width: a number from 240 to 2000") }
    if let w = set["walk"], Double(w).map({ (0...1).contains($0) }) != true { throw PluginRefused("--walk: from 0 (its beginning) to 1 (its end)") }
    if let d = set["shot"].map({ at($0).deletingLastPathComponent() }), (try? d.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) != true { throw PluginRefused("--shot: there is no folder \(d.path)") }
    let calls = ["tool", "view", "press"], from = calls.contains(words.first ?? "") ? at(".") : at(words.isEmpty ? "." : words.removeFirst())
    guard let call = words.first, calls.contains(call), words.count >= 2 else { throw PluginRefused("desk plugin try [FOLDER] tool NAME '{…}', or view tile|page|oracle, or press tile PRESS [VALUE]") }
    let p = try Plugin.read(from)
    var world = try world(set)
    var granted: Set<Want> = []
    for g in (set["grant"] ?? "").split(separator: ",") {
      guard let w = Want(rawValue: String(g)), p.about.wants[w] != nil else { throw PluginRefused("--grant: \(p.id) does not want \"\(g)\"; it wants \(p.about.wants.isEmpty ? "nothing" : p.about.wants.keys.sorted().map(\.rawValue).joined(separator: ", "))") }
      granted.insert(w)
    }
    let was = try set["store"].map { try kept(at($0)) } ?? PluginStore(), seat = PluginSeat(p, granted: granted, store: was)
    seat.hasIcon = { Symbols.has($0) }
    if was.store != nil, seat.store.store == nil { aside("the store was emptied: it was written with \(was.under.map(\.rawValue).joined(separator: " and ")) allowed, and --grant does not name that") }
    // (at once after each call, before anything is said of it: whoever reads only the first line ends this program with that. A call that ends badly leaves it as it was)
    func keep() { if let s = set["store"] { try? seat.store.data.write(to: at(s), options: .atomic) } }
    keep()
    if call == "tool" {
      let input: JSON
      do { input = try words.count > 2 ? JSON.read(Data(words[2].utf8)) : .object([:]) } catch { throw PluginRefused("the input is no JSON: \(error)") }
      let (x, cost) = try seat.tool(words[1], input, world)
      keep()
      say(PluginEnvelope.said(p.id, x)); tell(x, cost, .tool)
      if let w = x.say { aside("beside the face: “\(w)”") }
      if let b = x.badge { aside("on its icon: \(b)") }
      return
    }
    guard let place = PluginPlace(rawValue: words[1]) else { throw PluginRefused("no place is called \"\(words[1])\"; there is \(PluginPlace.allCases.filter(PluginPlace.ready.contains).map(\.rawValue).joined(separator: ", "))") }
    if place == .oracle { try menu(p, seat, call, words, set, &world, keep); return }
    if set["oracle"] != nil { throw PluginRefused("--oracle: with view oracle or press oracle") }
    guard let size = set["size"].map(PackSize.init) ?? .some(nil), size != nil || set["size"] == nil else { throw PluginRefused("--size: \(PackSize.allCases.map(\.rawValue).joined(separator: ", "))") }
    if call == "press" {
      guard words.count > 2 else { throw PluginRefused("desk plugin try [FOLDER] press tile PRESS [VALUE]") }
      let (x, cost) = try seat.press(place, words[2], words.count > 3 ? words[3] : "", world, size: size)
      keep()
      say(PluginEnvelope.pressed(p.id, x)); tell(x, cost, .look)
    }
    // (the picture is what the person would see of it, also when it stopped)
    let (x, cost): (PluginAnswer, PluginCost)
    var shot = set["shot"].map(at)
    do { (x, cost) = try seat.view(place, world, size: size) } catch let stop as PluginStop {
      if let shot { try picture(p, set, world, to: shot, place, size) { _ in .stopped(stop.kind) } }
      throw stop
    }
    say(.object(["view": x.view?.json ?? .null].merging(x.guest.map { ["guest": $0] } ?? [:]) { a, _ in a })); tell(x, cost, .look)
    // (one that draws this place by itself has pictures of its own, and beside them that of its parts, as an iPad shows them)
    if let f = shot, p.guestPlaces.contains(place) {
      for s in try GuestWords.pictures(p, x, place, lang: world.lang, look: set["look"], width: set["width"].flatMap(Double.init), moves: set["moves"] != nil, walk: set["walk"].flatMap(Double.init), to: f, says: aside) { aside("picture of the guest: \(s)") }
      shot = at(f.deletingPathExtension().path + "-parts.png")
    }
    if let shot { try picture(p, set, world, to: shot, place, size) { s in (try s == nil || s == size ? x : seat.view(place, world, size: s).answer).view.map(PartsTile.State.shows) ?? (p.about.wants.isEmpty && !p.about.tools.isEmpty && seat.store.store == nil ? .unfed : .nothing) } }
    if place == .tile, let v = x.view { for m in PartsRoom.missing(v) { aside("no room: \(m)") } }
  }
  /// in the menu of one of the made-up oracles: its line, or what opens
  private static func menu(_ p: Plugin, _ seat: PluginSeat, _ call: String, _ words: [String], _ set: [String: String], _ world: inout PluginWorld, _ keep: () -> Void) throws {
    let who = set["oracle"] ?? world.agents.first?.name ?? "", all = world.agents.map(\.name).joined(separator: ", ")
    guard let w = world.menu(of: who) else { throw PluginRefused("--oracle: nobody is called \"\(PluginText.short(who))\"; there are \(all)") }
    world = w
    guard [nil, "row", "open"].contains(set["size"]) else { throw PluginRefused("--size: in the menu of an oracle there is row (the word at the right of its line) and open") }
    if call == "press" {
      guard words.count > 2 else { throw PluginRefused("desk plugin try [FOLDER] press oracle PRESS [VALUE] --oracle \(who)") }
      let (x, cost) = try seat.press(.oracle, words[2], words.count > 3 ? words[3] : "", world)
      keep()
      if let r = x.remind { world.remind = r }
      var said = PluginEnvelope.pressed(p.id, x)
      if case .object(var o) = said, let r = x.remind { o["remind"] = r?.json ?? .null; said = .object(o) }
      say(said); tell(x, cost, .look)
    }
    let isRow = set["size"] == "row", (x, cost) = try seat.view(.oracle, world, isRow: isRow)
    say(isRow ? .object(["view": x.view?.head.map { h in .object((h.ink.map { ["ink": .string($0.rawValue)] } ?? [:]).merging([h.value.word.0: h.value.word.1]) { a, _ in a }) } ?? .null]) : .object(["view": x.view?.json ?? .null])); tell(x, cost, .look)
    if let f = set["shot"].map(at) {
      let line = try isRow ? x.view : seat.view(.oracle, world, isRow: true).answer.view, open = try isRow ? seat.view(.oracle, world).answer.view : x.view
      try MenuStill.picture(p, line, open, world, dark: set["look"].map { [$0 == "dark"] } ?? [true, false], to: f)
      aside("picture: \(f.path), its line and what opens")
    }
  }
  private static func mb(_ n: Int) -> Double { (Double(n) / 1_048_576 * 10).rounded() / 10 }
  private static func tell(_ a: PluginAnswer, _ c: PluginCost, _ l: PluginLimits) {
    for x in a.left { aside("left out: \(x)") }
    aside("took \(c.steps) of \(l.steps) steps, \(mb(c.memory)) of \(l.memory >> 20) MB, \(String(format: "%.1f", c.ms)) ms")
  }
  private static func kept(_ f: URL) throws -> PluginStore {
    guard FileManager.default.fileExists(atPath: f.path) else { return PluginStore() }
    guard let d = try? Plugin.bytes(f.path, f.lastPathComponent, most: PluginStore.most + 4096), let s = try? JSONDecoder().decode(PluginStore.self, from: d) else { throw PluginRefused("--store: \(f.path) is not one of these files: {\"store\": …, \"under\": [\"agents\"]} (under: what it was allowed when it wrote that)") }
    return s
  }

  private static func world(_ set: [String: String]) throws -> PluginWorld {
    let lang = set["lang"] ?? Prefs.shared.lang.rawValue
    guard Lang(rawValue: lang) != nil else { throw PluginRefused("--lang: th or en") }
    var now = Date.now
    if let n = set["now"] {
      let f = DateFormatter()
      (f.calendar, f.locale, f.dateFormat) = (Calendar(identifier: .gregorian), Locale(identifier: "en_US_POSIX"), "yyyy-MM-dd HH:mm")
      guard let d = f.date(from: n) else { throw PluginRefused("--now: like \"2026-12-29 21:30\"") }
      now = d
    }
    var w = PluginWorld.made(lang: lang, now: now)
    guard let f = set["with"] else { return w }
    let j: JSON
    do { j = try JSON.read(Plugin.bytes(at(f).path, f, most: 1 << 20)) } catch { throw PluginRefused("--with: \(error)") }
    let right = "--with: {\"agents\": [{\"id\": \"a1\", \"name\": \"Solis\", \"state\": \"waiting\", \"computer\": \"studio\", \"since\": 1798544040}], \"tasks\": [{\"id\": \"t1\", \"text\": \"…\", \"state\": \"open\"}]}"
    guard case .object(let o) = j, o.keys.allSatisfy({ ["agents", "tasks"].contains($0) }) else { throw PluginRefused(right) }
    if let a = o["agents"] {
      w.agents = try (a.array ?? [.null]).map { x in
        guard let id = x["id"]?.string, let n = x["name"]?.string, let s = x["state"]?.string.flatMap(PluginAgent.State.init) else { throw PluginRefused(right) }
        return PluginAgent(id: id, name: n, state: s, computer: x["computer"]?.string ?? "studio", since: x["since"]?.number.flatMap { Int(exactly: $0.rounded()) })
      }
    }
    if let t = o["tasks"] { w.tasks = try (t.array ?? [.null]).map { x in guard let id = x["id"]?.string, let s = x["text"]?.string else { throw PluginRefused(right) }; return PluginTask(id: id, text: s, state: x["state"]?.string ?? "open") } }
    return w
  }

  /// The real tiles, drawn without a window and without an app: all four sizes, dark and light, as they stand in a window of that width; or the one size, the one look, or the page that is asked for
  private static func picture(_ p: Plugin, _ set: [String: String], _ w: PluginWorld, to: URL, _ place: PluginPlace, _ size: PackSize?, _ state: (PackSize?) throws -> PartsTile.State) throws {
    Prefs.shared.speak(Lang(rawValue: w.lang) ?? .en)
    func agent(_ id: String) -> PartsAgent? { w.agents.first { $0.id == id }.map { PartsAgent(name: $0.name, computer: $0.computer, face: PluginWorld.face(id) ?? Face(emoji: String($0.name.prefix(1)), color: "#4E6470")) } }
    let name = p.about.name.said(w.lang), width = min(2000, max(240, CGFloat(Double(set["width"] ?? "") ?? 760))), inner = width - (width < 600 ? 16 : 48), one = (inner + TileGrid.gap) / CGFloat(TileGrid.columns(inner)) - TileGrid.gap, high = TileGrid.high
    var states: [PackSize?: PartsTile.State] = [:]
    for s in (place == .page ? [nil] : size.map { [$0] } ?? PackSize.allCases as [PackSize?]) { states[s] = try state(s) }
    // (how it stands at other times: fed a moment ago, old, new and without a yes, and the rest of what one may see of it)
    let how = set["state"], known = ["fed", "old", "nothing", "unfed", "stopped", "off", "waits"]
    if let how { guard known.contains(how) else { throw PluginRefused("--state: \(known.joined(separator: ", "))") } }
    let who = w.agents.first.flatMap { agent($0.id) }, by = who.map { PartsFed(face: $0.face, name: $0.name, at: w.now.addingTimeInterval(how == "old" ? -324_240 : how == "fed" ? -20 : -120), say: set["say"]) }
    let fed = how == "waits" || how == "unfed" || p.about.tools.isEmpty || !p.about.wants.isEmpty ? nil : by
    if let one: PartsTile.State = switch how { case "nothing": .nothing; case "unfed": .unfed; case "stopped": .stopped(.trap); case "off": .off(.trap); case "waits": .waits(who?.face, who?.name, onMac: false); default: nil } { for k in states.keys { states[k] = one } }
    func tile(_ s: PackSize) -> some View {
      PartsTile(id: p.id, name: name, icon: p.about.icon, size: s, state: states[s]!, fed: fed, isNews: how == "fed", isOld: how == "old", look: T.parts, now: w.now, agent: agent, does: { _ in }).frame(width: s == .wide ? one * 2 + TileGrid.gap : one, height: s == .tall ? high * 2 + TileGrid.gap : high)
    }
    func round(_ d: CGFloat) -> some View { PartsRound(name: name, icon: p.about.icon, state: states[.round]!, isOld: how == "old", size: d, look: T.parts, now: w.now, agent: agent) }
    var all: AnyView
    if place == .page {
      let s = states[nil]!
      all = AnyView(Group { if case .shows(let x) = s { VStack(alignment: .leading, spacing: 14) { if let h = x.head { PartsHead(h, look: T.parts, now: w.now) }; PartsPage(x, width: width, look: T.parts, now: w.now, agent: agent, does: { _ in }) } } else { Txt(L("รอข้อมูลแรก", "Waits for its first number"), .crew, T.text) } }.frame(width: width, alignment: .leading))
    } else if let size { all = size == .round ? AnyView(round(64)) : AnyView(tile(size)) } else {
      all = AnyView(VStack(alignment: .leading, spacing: TileGrid.gap) {
        tile(.wide)
        HStack(alignment: .top, spacing: TileGrid.gap) { tile(.tall); VStack(spacing: TileGrid.gap) { tile(.small); HStack(spacing: 16) { round(64); round(36) }.frame(width: one, height: high) } }
      })
    }
    all = AnyView(all.padding(20).background(T.page))
    let looks = set["look"].map { [$0 == "dark"] } ?? (size != nil ? [false] : [true, false])
    let drawn = looks.compactMap { Still.png(all, dark: $0) }
    guard drawn.count == looks.count, let d = drawn.count == 1 ? drawn[0] : joined(drawn, isBelow: place == .page) else { throw PluginRefused("no picture: this Mac cannot draw it now") }
    try d.write(to: to, options: .atomic)
    aside("picture: \(to.path)" + (place == .tile && size == nil ? ", in each of the four sizes" : ""))
  }
  /// pictures of one size, side by side, or one under the other
  static func joined(_ all: [Data], isBelow: Bool) -> Data? {
    let some = all.compactMap { NSBitmapImageRep(data: $0)?.cgImage }, wide = some.map(\.width), high = some.map(\.height)
    guard let c = CGContext(data: nil, width: isBelow ? wide.max() ?? 0 : wide.reduce(0, +), height: isBelow ? high.reduce(0, +) : high.max() ?? 0, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    // (it counts from the bottom)
    var x = 0, y = c.height
    for i in some { y -= i.height; c.draw(i, in: CGRect(x: x, y: isBelow ? y : 0, width: i.width, height: i.height)); if !isBelow { x += i.width } }
    return c.makeImage().flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
  }
}
