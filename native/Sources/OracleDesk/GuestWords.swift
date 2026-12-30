import AppKit
import OracleCore
import OracleGuest
import OracleKit
import OracleRun
import SwiftUI

// `desk plugin …` for the native face of a plugin: made, compiled, looked at and drawn exactly as the app does it, but without the app. Nothing here tells macOS of anything.

@MainActor enum GuestWords {
  /// beside what `new` writes: the same tile, and a page that draws itself
  static func files() -> [(String, String)] {
    let m = PluginMade.manifest().replacingOccurrences(of: #""places": ["tile"]"#, with: #""places": ["tile", "page"]"#)
    // (plugin.ts of `new`, with a press more, and what it hands over)
    var p = PluginMade.program.replacingOccurrences(of: #"J.obj().set("view", "#, with: #"page.set("view", "#)
    func put(_ words: String, before: String) { p = p.replacingOccurrences(of: before, with: words + "\n" + before) }
    put(#"    if (q.at("press").s == "in") return J.obj().set("store", J.obj().set("from", q.at("now")).set("until", J.num(q.at("now").n + parseInt(q.at("value").s) * 60)).put("what", ""))"#, before: #"    return J.obj().set("store", J.obj().set("from", q.at("now")).set("until", J.num(at("#)
    put("""
        // "guest": all that guest.swift is handed. "presses": what it may say with a value of its own
        const given = J.obj().put("what", kept.at("what").s), page = J.obj().set("guest", given).set("presses", J.list([J.str("in")]))
        if (isSet) given.set("until", kept.at("until"))
      """, before: "  // the view: the most important first")
    return [("plugin.json", m), ("plugin.ts", p), ("json.ts", PluginMade.json), (Plugin.guestSource, GuestKit.example)]
  }
  /// Is guest.swift a program: the app compiles it again by itself, so nothing of it is kept. nil: there is no guest
  static func build(_ from: URL) throws -> Int? {
    guard let s = try source(from) else { return nil }
    let d = try GuestMaker.compile(s)
    let wrong = GuestCheck.binary(d)
    guard wrong.isEmpty else { throw PluginRefused(wrong.joined(separator: "\n")) }
    return d.count
  }
  static func source(_ from: URL) throws -> Data? {
    FileManager.default.fileExists(atPath: from.appending(path: Plugin.guestSource).path) ? try Plugin.bytes(from.path + "/" + Plugin.guestSource, Plugin.guestSource, most: Plugin.mostGuest) : nil
  }

  /// Everything the app would refuse about it: made the same way, into a folder that is gone again. And what is allowed but will do nothing
  static func check(_ p: Plugin, _ seat: PluginSeat) throws -> [(String, JSON)] {
    guard let g = p.guest else { return [] }
    let made = try inBox { dir in try GuestMaker.wrap(try GuestMaker.compile(g), GuestName(p.id, host: "dev.oc.check"), name: p.guestName, in: dir) }
    var careful = GuestCheck.careful(String(decoding: g, as: UTF8.self)) + (p.about.guest ?? []).filter { !Plugin.guestsIn.contains($0) }.map { "\($0.rawValue): a guest draws a page alone so far. There your parts stand" }
    for place in p.guestPlaces {
      seat.granted = Set(p.about.wants.keys)
      let a = try seat.view(place, .made(lang: "en")).answer
      if a.guest == nil { careful.append("\(place.rawValue): plugin.ts gives no \"guest\" beside \"view\", so there is nothing to hand over and the closed parts stand there") }
      if a.view == nil { careful.append("\(place.rawValue): \"view\" is null. An iPad, an iPhone and a Mac where nobody has pressed the switch show the parts") }
    }
    return [("guest", .object(["places": .array(p.guestPlaces.map { .string($0.rawValue) }), "program": .string(String(made.cdhash.prefix(12))), "lines": .number(Double(g.split(separator: 10, omittingEmptySubsequences: false).count)), "careful": .array(careful.map(JSON.string))]))]
  }
  /// `desk plugin check SOMETHING.app`: a bundle that somebody else has made. host: whose guest it wants to be
  static func check(app: URL) throws -> JSON {
    let i = NSDictionary(contentsOf: app.appending(path: "Contents/Info.plist")) as? [String: Any], id = i?["CFBundleIdentifier"] as? String ?? "", parts = id.components(separatedBy: ".guest.")
    guard parts.count == 2 else { throw PluginRefused("it is no guest: it is called \(PluginText.short(id, most: 100)), and a guest HOST.guest.ID. desk plugin build makes one") }
    let f = GuestCheck.app(app, GuestName(parts[1], host: parts[0]))
    guard f.wrong.isEmpty else { throw PluginRefused(f.wrong.joined(separator: "\n")) }
    return .object(["ok": .bool(true), "id": .string(parts[1]), "host": .string(parts[0]), "program": .string(f.cdhash)])
  }
  /// `desk plugin wrap FOLDER HOST DIR`: the bundle as an app of that id makes it, for looking at it
  static func wrap(_ a: [String], _ at: (String) -> URL) throws -> JSON {
    guard a.count == 3, let g = try source(at(a[0])) else { throw PluginRefused("desk plugin wrap FOLDER HOST DIR: a folder with a guest.swift, the bundle id of the app it is for, and a new folder for it") }
    let p = try Plugin.read(at(a[0])), to = at(a[2])
    guard !FileManager.default.fileExists(atPath: to.path) else { throw PluginRefused("there is a \(to.lastPathComponent) already") }
    let m = try GuestMaker.wrap(GuestMaker.compile(g), GuestName(p.id, host: a[1]), name: p.guestName, in: to)
    return .object(["ok": .bool(true), "made": .string(m.app.path), "program": .string(m.cdhash)])
  }

  /// Its own view, drawn without a window: as wide as asked, or in both widths and both looks when nobody asked for one
  /// says: what it printed, and a value that did not fit, once
  static func pictures(_ p: Plugin, _ a: PluginAnswer, _ place: PluginPlace, lang: String, look: String?, width: Double?, moves: Bool, walk: Double?, to: URL, says: (String) -> Void) throws -> [String] {
    guard let g = p.guest else { return [] }
    guard let v = a.guest else { throw PluginRefused("its view gives no \"guest\", so there is nothing to draw") }
    let painter = try GuestMaker.painter(g), base = to.deletingPathExtension().path
    // (the page beside its edges, as in a window of 760 and one of 1440)
    let widths: [Double] = width.map { [$0] } ?? [760, 1440], dark: [Bool] = look.map { [$0 == "dark"] } ?? [true, false]
    var out: [String] = [], said: Set<String> = []
    for w in widths { for d in dark {
      var s = GuestMaker.Shot()
      let inner = Double(PluginTiles.inside(w))
      (s.place, s.lang, s.dark, s.moves, s.walk, s.width, s.height) = (place.rawValue, lang, d, moves, walk, inner, Double(PackPage.high(inner)))
      let f = widths.count * dark.count == 1 ? to.path : "\(base)-\(Int(w))-\(d ? "dark" : "light").png"
      let r = try GuestMaker.paint(painter, v, s)
      try r.png.write(to: URL(fileURLWithPath: f), options: .atomic)
      for l in r.said.split(separator: "\n").map(String.init) where said.insert(l).inserted { says("guest.swift says: " + l) }
      out.append(f)
    } }
    return out
  }
  private static func inBox<T>(_ go: (URL) throws -> T) throws -> T {
    let dir = FileManager.default.temporaryDirectory.appending(path: "desk-guest-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: dir) }
    return try go(dir)
  }
}
