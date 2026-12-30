import Foundation

/// An app in one file, NAME-VERSION.desk: words anybody can read, up to 4 MB. What it knows and what it was allowed never go along. `by` and `version` are only what the file says;
/// the hash is made anew from the bytes, and it is put in like any other: off, until the person says yes
public struct PackFile: Codable, Equatable, Sendable {
  public static let most = 4 << 20, ending = "desk"
  /// 1. kind: "plugin"; one day a set of the screen, or a board
  public var package: Int, kind: String, id: String, version: Int?, by: String?
  /// plugin.json as it is, letter for letter; the program; and its sources by their names
  public var manifest: String, wasm: Data, sources: [String: String]?

  public init(_ p: Plugin, version: Int?, by: String?) {
    (package, kind, id, self.version, self.by) = (1, "plugin", p.id, version, by)
    (manifest, wasm) = (String(decoding: p.manifest, as: UTF8.self), p.wasm)
    let words = p.sources.compactMapValues { String(data: $0, encoding: .utf8) }
    sources = words.isEmpty ? nil : words
  }
  public var name: String { "\(id)\(version.map { "-\($0)" } ?? "").\(Self.ending)" }
  public var data: Data { let e = JSONEncoder(); e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes, .prettyPrinted]; return ((try? e.encode(self)) ?? Data()) + Data([10]) }

  /// What is in the file, looked at like a folder. It throws a PluginRefused that says what is wrong
  public static func read(_ d: Data) throws -> (file: PackFile, plugin: Plugin) {
    guard d.count <= most else { throw PluginRefused("the file is larger than \(most >> 20) MB") }
    guard let j = try? JSON.read(d), let n = j["package"]?.number else { throw PluginRefused("this is no app for Oracle Desk: { \"package\": 1, \"kind\": \"plugin\", … }") }
    guard n == 1, j["kind"] == .string("plugin") else { throw PluginRefused("it needs a newer Oracle One: package \(j["package"]!.line), kind \(j["kind"]?.kind ?? "nothing")") }
    let f: PackFile
    do { f = try JSONDecoder().decode(PackFile.self, from: d) } catch { throw PluginRefused("the file has id, version, by, manifest, wasm (base64) and sources; one of them is missing or something else") }
    return (f, try Plugin(id: f.id, manifest: Data(f.manifest.utf8), wasm: f.wasm, sources: (f.sources ?? [:]).mapValues { Data($0.utf8) }))
  }
  /// out of a file, opened once
  public static func read(_ path: String) throws -> (file: PackFile, plugin: Plugin) { try read(Plugin.bytes(path, (path as NSString).lastPathComponent, most: most)) }
}
