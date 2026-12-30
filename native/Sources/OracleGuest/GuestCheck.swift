import Foundation
import MachO
import OracleCore
import Security

// macOS takes in any extension, also one without a sandbox. So we look at each before macOS is told of it: it has to be of the one shape that GuestMaker makes, with the walls and
// nothing that opens one. The same look tells an agent (`desk plugin check`) what would be refused, and how to mend it.

/// what a guest is behind. The sandbox of the App Store, and out of that taken again what it leaves open: opening links and files in other programs, starting programs, the clipboard,
/// the keychain files. The text goes into its signature, so it holds from the first moment
public enum GuestWalls {
  static let less = ["(deny lsopen)", "(deny process-exec* process-fork)", "(deny mach-lookup (global-name \"com.apple.pasteboard.1\"))", "(deny file-read* (home-subpath \"/Library/Keychains\"))"]
  static let entitlements: [String: Any] = ["com.apple.security.app-sandbox": true, "com.apple.security.temporary-exception.sbpl": less]
  /// for a picture, which is drawn by a plain program: as much the same as a plain program can have. It stands behind them from its first moment; path: the only program that begins there
  static func picture(home: String, path: String) -> String { "(version 1)(allow default)(deny network*)(deny file-write*)(deny appleevent-send)(deny file-read-data (subpath \"\(home)\"))" + less[0...2].joined() + "(allow process-exec (literal \"\(path)\"))" }
}

/// names of one guest in one host. Every host has a point of its own, so a guest of the Lab is none of Oracle Desk's
public struct GuestName: Equatable, Sendable {
  public let id: String, host: String
  public init(_ id: String, host: String) { (self.id, self.host) = (id, host) }
  public var point: String { host + ".guest" }
  var app: String { "\(point).\(id)" }
  public var view: String { app + ".view" }
}

public enum GuestCheck {
  public struct Found: Sendable { public var cdhash = "", wrong: [String] = [] }
  static let mostBuilt = 8 << 20
  /// (the shell is a script, so its signature lies beside it, and not in it)
  private static let files: Set<String> = Set(["Contents/Info.plist", "Contents/MacOS/shell"] + ["CodeResources", "CodeDirectory", "CodeRequirements", "CodeSignature"].map { "Contents/_CodeSignature/" + $0 }), inner = "Contents/Extensions/View.appex/"
  private static let own: Set<String> = ["Contents/Info.plist", "Contents/MacOS/view", "Contents/_CodeSignature/CodeResources"]

  static func plist(_ n: GuestName, _ name: String) -> (app: [String: Any], view: [String: Any]) {
    let both: [String: Any] = ["CFBundleName": name, "CFBundleDisplayName": name, "CFBundleVersion": "1", "CFBundleShortVersionString": "1", "CFBundleInfoDictionaryVersion": "6.0", "LSMinimumSystemVersion": "26.0"]
    return (both.merging(["CFBundleIdentifier": n.app, "CFBundleExecutable": "shell", "CFBundlePackageType": "APPL", "LSUIElement": true]) { $1 },
      both.merging(["CFBundleIdentifier": n.view, "CFBundleExecutable": "view", "CFBundlePackageType": "XPC!", "EXAppExtensionAttributes": ["EXExtensionPointIdentifier": n.point]]) { $1 })
  }
  /// a whole guest: the shell, that only holds it, and the extension
  public static func app(_ app: URL, _ n: GuestName) -> Found {
    var out = Found()
    let all = shape(app, &out)
    for x in all.subtracting(files).filter({ !$0.hasPrefix(inner) }).sorted() { out.wrong.append(x.hasSuffix(".appex/Contents/Info.plist") ? "\(x): a second extension. A guest has one view" : x.contains("Frameworks/") ? "\(x): a library of its own. Only what macOS has can be used" : "\(x): does not belong there. Only guest.swift is taken") }
    for x in files.subtracting(all).sorted() { out.wrong.append("\(x) is missing. Let desk plugin build make it") }
    guard out.wrong.isEmpty else { return out }
    let name = info(app)["CFBundleName"] as? String ?? ""
    if !(info(app) as NSDictionary).isEqual(to: plist(n, name).app) { out.wrong.append("Contents/Info.plist says something else than ours for \(n.app)") }
    // a script of two lines that does nothing: nobody opens it, macOS only wants an app round an extension
    if (try? Data(contentsOf: app.appending(path: "Contents/MacOS/shell"))) != GuestMaker.shell { out.wrong.append("Contents/MacOS/shell is not ours. The app round a guest does nothing") }
    _ = signature(app, "the app round it", [:], &out)
    let v = view(app.appending(path: "Contents/Extensions/View.appex"), n, name)
    return Found(cdhash: v.cdhash, wrong: out.wrong + v.wrong)
  }
  /// the extension alone, as it also lies in the bundle of a host itself
  public static func view(_ appex: URL, _ n: GuestName, _ name: String? = nil) -> Found {
    var out = Found()
    let all = shape(appex, &out)
    for x in all.subtracting(own).sorted() { out.wrong.append(x.contains("Frameworks/") || x.hasSuffix(".dylib") ? "\(x): a library of its own. Only what macOS has can be used" : "\(x): does not belong there. Only guest.swift is taken") }
    for x in own.subtracting(all).sorted() { out.wrong.append("\(x) is missing. Let desk plugin build make it") }
    guard out.wrong.isEmpty else { return out }
    let i = info(appex), point = (i["EXAppExtensionAttributes"] as? [String: Any])?["EXExtensionPointIdentifier"] as? String ?? "none"
    if point != n.point { out.wrong.append("it is made for \(point), and this app has \(n.point)") }
    else if !(i as NSDictionary).isEqual(to: plist(n, name ?? i["CFBundleName"] as? String ?? "").view) { out.wrong.append("View.appex/Contents/Info.plist says something else than ours for \(n.view)") }
    out.wrong += binary((try? Data(contentsOf: appex.appending(path: "Contents/MacOS/view"))) ?? Data())
    out.cdhash = signature(appex, "the extension", GuestWalls.entitlements, &out)
    return out
  }

  /// every file in it, as a path. A link leads somewhere else than what was looked at
  private static func shape(_ root: URL, _ out: inout Found) -> Set<String> {
    var all: Set<String> = []
    let base = root.standardizedFileURL.path + "/"
    func walk(_ at: String) {
      var s = stat()
      guard lstat(base + at, &s) == 0 else { return }
      switch s.st_mode & S_IFMT {
      case S_IFDIR: for x in (try? FileManager.default.contentsOfDirectory(atPath: base + at)) ?? [] { walk(at.isEmpty ? x : at + "/" + x) }
      case S_IFREG: all.insert(at)
      default: out.wrong.append("\(at): a link. Everything has to lie in it as a file")
      }
    }
    walk("")
    return all
  }
  private static func info(_ bundle: URL) -> [String: Any] { ((try? Data(contentsOf: bundle.appending(path: "Contents/Info.plist"))).flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) }) as? [String: Any] ?? [:] }

  private static func signature(_ at: URL, _ what: String, _ may: [String: Any], _ out: inout Found) -> String {
    var c: SecStaticCode?, i: CFDictionary?
    guard SecStaticCodeCreateWithPath(at as CFURL, [], &c) == errSecSuccess, let c, SecStaticCodeCheckValidity(c, SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate | kSecCSCheckNestedCode), nil) == errSecSuccess,
      SecCodeCopySigningInformation(c, SecCSFlags(rawValue: kSecCSSigningInformation), &i) == errSecSuccess, let d = i as? [String: Any] else { out.wrong.append("the signature of \(what) does not fit its files. Build it anew"); return "" }
    let has = d[kSecCodeInfoEntitlementsDict as String] as? [String: Any] ?? [:]
    if !(has as NSDictionary).isEqual(to: may) {
      let more = Set(has.keys).subtracting(may.keys).sorted()
      out.wrong.append(has["com.apple.security.app-sandbox"] as? Bool != true && !may.isEmpty ? "\(what) has no sandbox: it could read keys. Build it with desk plugin build, not by hand"
        : more.isEmpty ? "\(what) does not have the walls we give it. Build it with desk plugin build" : "\(what) wants more than the sandbox: \(more.joined(separator: ", ")). A guest reaches nothing. Let plugin.ts have the data, and hand it over as \"guest\"")
    }
    return (d[kSecCodeInfoUnique as String] as? Data ?? Data()).map { String(format: "%02x", $0) }.joined()
  }

  /// A program for this kind of processor that uses only libraries of macOS. Read from its first bytes; macOS reads them the same way
  public static func binary(_ d: Data) -> [String] {
    guard d.count <= mostBuilt else { return ["the program is larger than \(mostBuilt >> 20) MB"] }
    #if arch(arm64)
    let cpu = CPU_TYPE_ARM64
    #else
    let cpu = CPU_TYPE_X86_64
    #endif
    func u32(_ at: Int) -> UInt32 { at >= 0 && at + 4 <= d.count ? d.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: at, as: UInt32.self) } : 0 }
    guard u32(0) == MH_MAGIC_64, Int32(bitPattern: u32(4)) == cpu, u32(12) == UInt32(MH_EXECUTE) else { return ["it is no program for this Mac. Build it on such a Mac"] }
    var at = 32, wrong: [String] = []
    for _ in 0..<min(400, Int(u32(16))) {
      let cmd = u32(at), size = Int(u32(at + 4))
      guard size >= 8, at + size <= d.count else { return ["its load commands are broken"] }
      func words(_ off: Int) -> String { off < size ? String(decoding: d[(d.startIndex + at + off)..<(d.startIndex + at + size)].prefix { $0 != 0 }, as: UTF8.self) : "" }
      switch cmd {
      case UInt32(LC_LOAD_DYLIB), UInt32(LC_LOAD_WEAK_DYLIB), UInt32(LC_REEXPORT_DYLIB), UInt32(LC_LAZY_LOAD_DYLIB), UInt32(LC_LOAD_UPWARD_DYLIB):
        let p = words(Int(u32(at + 8)))
        if !p.hasPrefix("/usr/lib/") && !p.hasPrefix("/System/Library/Frameworks/") || p.contains("..") { wrong.append("it uses \(PluginText.short(p, most: 120)). Only the public frameworks of macOS can be used") }
      case UInt32(LC_RPATH): let p = words(Int(u32(at + 8))); if p != "/usr/lib/swift" { wrong.append("it looks for libraries in \(PluginText.short(p, most: 120))") }
      case UInt32(LC_DYLD_ENVIRONMENT): wrong.append("it changes how its libraries are found")
      default: break
      }
      at += size
    }
    return wrong
  }

  /// Words in the source that will not do anything behind the walls, or that eat the battery. No wall by itself: only so that nobody looks for the reason for an hour
  public static func careful(_ source: String) -> [String] {
    let hints: [(String, String)] = [
      (#"\bURLSession\b|\bNWConnection\b|\bAsyncImage\b|\bWKWebView\b"#, "there is no network. An agent brings the data with a tool, and plugin.ts hands it over as \"guest\""),
      (#"\bFileManager\b|\bcontentsOf(File)?:"#, "it can read no file of the person's. What it is to know stands in desk.read"),
      (#"\bNSWorkspace\b"#, "it opens nothing by itself. desk.link(\"https://…\") asks the person, desk.open(id) opens an oracle"),
      (#"\bNSPasteboard\b"#, "there is no clipboard"),
      (#"\bNSWindow\b|\bNSPanel\b|\bNSAlert\b|\.(sheet|popover|alert|confirmationDialog|contextMenu|fileImporter)\b|\bMenu\s*[({]|\bPicker\s*\("#, "every window of its own is closed, also menus and popovers. Draw it inside your place"),
      (#"repeatForever|\bTimer\b|CADisplayLink|CVDisplayLink|\bwhile\s+true\b"#, "moving for ever takes the battery. Move only while desk.moves; above a tenth of a processor core for ten seconds untouched, it is stopped"),
      (#"@main\b"#, "the app has the @main. Write struct Guest: View"),
    ]
    var all = hints.compactMap { w, why in source.range(of: w, options: .regularExpression).map { "\(source[$0].trimmingCharacters(in: .whitespacesAndNewlines)): \(why)" } }
    if source.range(of: #"TimelineView\(\s*\.animation(?!\([^)]*paused)"#, options: .regularExpression) != nil { all.append("TimelineView(.animation): add paused: !desk.moves, else it runs for ever") }
    return all
  }
}
