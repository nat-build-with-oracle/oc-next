import Foundation
import OracleCore

// Makes a guest out of its guest.swift: compiled with our kit round it, put into a bundle that we write ourselves, and signed. Everything but the one program comes from here, so
// there is no other shape to refuse. The compiler reads the source and runs nothing of it. Signed ad hoc, always: what an agent wrote never gets the person's own certificate.

public struct GuestMade: Equatable, Sendable { public var app: URL, cdhash: String }

public enum GuestMaker {
  static let shell = Data("#!/bin/sh\nexit 0\n".utf8)

  /// the compiler of this Mac and its SDK; nil: there is none, and then no guest. (/usr/bin/swiftc is there on every Mac, and opens a window that offers to load it)
  public static let compiler: (swiftc: String, sdk: String)? = {
    // (for a check: as on a Mac without one)
    if ProcessInfo.processInfo.environment["OC_NEXT_SWIFTC"] == "none" { return nil }
    guard let r = try? run("/usr/bin/xcode-select", ["-p"], time: 10), r.code == 0 else { return nil }
    let dev = String(decoding: r.out, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    let has = { (all: [String]) in all.map { dev + $0 }.first { FileManager.default.fileExists(atPath: $0) } }
    guard let s = has(["/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc", "/usr/bin/swiftc"]), let k = has(["/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk", "/SDKs/MacOSX.sdk"]) else { return nil }
    return (s, k)
  }()

  /// the bytes of the program that macOS will start. Its warnings and mistakes come out as the compiler says them
  public static func compile(_ source: Data) throws -> Data { try build([("GuestKit.swift", Data(GuestKit.kit.utf8)), ("Shell.swift", Data(GuestKit.shell.utf8)), (Plugin.guestSource, source)], ["-application-extension", "-Xlinker", "-e", "-Xlinker", "_NSExtensionMain"]) }
  private static func build(_ files: [(String, Data)], _ more: [String]) throws -> Data {
    guard let c = compiler else { throw PluginRefused("there is no Swift compiler on this Mac, and only what is compiled here is shown: xcode-select --install") }
    return try box { dir in
      for (n, d) in files { try d.write(to: dir.appending(path: n)) }
      #if arch(arm64)
      let cpu = "arm64"
      #else
      let cpu = "x86_64"
      #endif
      let r = try run(c.swiftc, ["-sdk", c.sdk, "-O", "-whole-module-optimization", "-swift-version", "5", "-parse-as-library", "-target", "\(cpu)-apple-macos26.0", "-module-name", "OracleGuestView", "-gnone", "-file-prefix-map", dir.path + "=."] + more + files.map(\.0) + ["-o", "view"], at: dir, time: 180)
      guard r.code == 0 else {
        let said = String(decoding: r.out, as: UTF8.self).replacingOccurrences(of: dir.path + "/", with: ""), lines = said.split(separator: "\n").map(String.init)
        throw PluginRefused(r.code == run.late ? "guest.swift took more than three minutes to compile" : "guest.swift does not compile:\n" + (lines.isEmpty ? "?" : lines.prefix(40).joined(separator: "\n")))
      }
      return try Data(contentsOf: dir.appending(path: "view"))
    }
  }

  /// the bundle, in `folder`: the app that holds it is called after the plugin, because macOS shows this name beside its switch
  public static func wrap(_ program: Data, _ n: GuestName, name: String, in folder: URL) throws -> GuestMade {
    let wrong = GuestCheck.binary(program)
    guard wrong.isEmpty else { throw PluginRefused(wrong.joined(separator: "\n")) }
    let fm = FileManager.default, plain = Plugin.plain(name, or: n.id), app = folder.appending(path: plain + ".app")
    try? fm.removeItem(at: folder)
    let view = app.appending(path: "Contents/Extensions/View.appex"), p = GuestCheck.plist(n, plain)
    for (at, info, exe, bytes) in [(view, p.view, "view", program), (app, p.app, "shell", shell)] {
      try fm.createDirectory(at: at.appending(path: "Contents/MacOS"), withIntermediateDirectories: true)
      try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: at.appending(path: "Contents/Info.plist"))
      let f = at.appending(path: "Contents/MacOS/" + exe)
      try bytes.write(to: f)
      try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: f.path)
    }
    try sign(view, GuestWalls.entitlements); try sign(app, nil)
    let f = GuestCheck.app(app, n)
    guard f.wrong.isEmpty else { throw PluginRefused(f.wrong.joined(separator: "\n")) }
    return GuestMade(app: app, cdhash: f.cdhash)
  }
  private static func sign(_ at: URL, _ rights: [String: Any]?) throws {
    try box { dir in
      let f = dir.appending(path: "walls.plist")
      if let rights { try PropertyListSerialization.data(fromPropertyList: rights, format: .xml, options: 0).write(to: f) }
      let r = try run("/usr/bin/codesign", ["--force", "--sign", "-", "--options", "runtime", "--timestamp=none"] + (rights == nil ? [] : ["--entitlements", f.path]) + [at.path], time: 60)
      guard r.code == 0 else { throw PluginRefused("it could not be signed: " + String(decoding: r.out, as: UTF8.self)) }
    }
  }

  // ── a picture of it, for the one who writes it ──
  /// walk: 0 to 1, so far its first scroll view is moved before the picture
  public struct Shot: Sendable { public var place = "page", lang = "en", dark = false, moves = false, width = 760.0, height = 480.0, walk: Double?; public init() {} }
  /// a program that draws guest.swift, compiled once for as many pictures as one wants
  public static func painter(_ source: Data) throws -> Data { try build([("GuestKit.swift", Data(GuestKit.kit.utf8)), ("Picture.swift", Data(GuestKit.picture.utf8)), (Plugin.guestSource, source)], []) }
  /// the PNG, and what it said meanwhile: its own print, and a value that does not fit
  public static func paint(_ painter: Data, _ value: JSON, _ s: Shot) throws -> (png: Data, said: String) {
    struct Handed: Encodable { var place: String, lang: String, moves: Bool, value: Data }
    struct Asked: Encodable { var handed: Handed, width: Double, height: Double, dark: Bool, walk: Double? }
    return try box { dir in
      let f = dir.appending(path: "painter")
      try painter.write(to: f)
      try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: f.path)
      let asked = try JSONEncoder().encode(Asked(handed: Handed(place: s.place, lang: s.lang, moves: s.moves, value: value.data), width: s.width, height: s.height, dark: s.dark, walk: s.walk))
      // (the walls want the way as the kernel knows it: /private/var/…)
      let path = realpath(f.path, nil).map { p in defer { free(p) }; return String(cString: p) } ?? f.path
      let r = try run("/usr/bin/sandbox-exec", ["-p", GuestWalls.picture(home: NSHomeDirectory(), path: path), path], input: asked, time: 30, aside: dir.appending(path: "said"))
      // (what comes out of a program of somebody else goes to a terminal: plain letters, and an end)
      let said = r.said.split(separator: "\n").prefix(20).map { PluginText.short(String($0), most: 600) }.joined(separator: "\n")
      guard r.code == 0, !r.out.isEmpty else {
        throw PluginRefused((r.code == run.late ? "drawing it took more than 30 s: is there a loop without an end?" : r.code < 0 ? "it crashed while it was drawn (signal \(-r.code): often an index that is not there, or ! on nil)" : "it ended while it was drawn (\(r.code))") + (said.isEmpty ? "" : "\n" + said))
      }
      return (r.out, said)
    }
  }

  // ── small things ──
  private static func box<T>(_ go: (URL) throws -> T) throws -> T {
    let dir = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appending(path: "oc-guest-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    defer { try? FileManager.default.removeItem(at: dir) }
    return try go(dir)
  }
  static let run = Run()
  /// A program of the system, with nothing of our environment but the path, and never for ever. aside: a file for what it writes as mistakes; without one that belongs to its
  /// answer. code: below 0 the signal that ended it
  struct Run: Sendable {
    let late: Int32 = -99
    func callAsFunction(_ exe: String, _ args: [String], at: URL? = nil, input: Data? = nil, time: Double, aside: URL? = nil) throws -> (code: Int32, out: Data, said: String) {
      let p = Process(), out = Pipe(), give = Pipe()
      if let aside { try Data().write(to: aside) }
      (p.executableURL, p.arguments, p.standardOutput, p.standardError, p.standardInput) = (URL(fileURLWithPath: exe), args, out, try aside.map { try FileHandle(forWritingTo: $0) } ?? out, input == nil ? FileHandle.nullDevice : give)
      if let at { p.currentDirectoryURL = at }
      let env = ProcessInfo.processInfo.environment
      p.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": NSHomeDirectory(), "TMPDIR": env["TMPDIR"] ?? "/tmp", "LANG": "en_US.UTF-8"].merging(env.filter { $0.key == "TZ" }) { $1 }
      try p.run()
      let isLate = Flag(), stop = DispatchWorkItem { isLate.up(); kill(p.processIdentifier, SIGKILL) }
      DispatchQueue.global().asyncAfter(deadline: .now() + time, execute: stop)
      if let input { DispatchQueue.global().async { try? give.fileHandleForWriting.write(contentsOf: input); try? give.fileHandleForWriting.close() } }
      let d = out.fileHandleForReading.readDataToEndOfFile()
      p.waitUntilExit()
      stop.cancel()
      let said = aside.flatMap { try? FileHandle(forReadingFrom: $0) }.flatMap { try? $0.read(upToCount: 64 << 10) } ?? Data()
      return (isLate.isUp ? late : p.terminationReason == .uncaughtSignal ? -p.terminationStatus : p.terminationStatus, d, String(decoding: said, as: UTF8.self))
    }
  }
  private final class Flag: @unchecked Sendable { private let lock = NSLock(); private var on = false; func up() { lock.withLock { on = true } }; var isUp: Bool { lock.withLock { on } } }
}
