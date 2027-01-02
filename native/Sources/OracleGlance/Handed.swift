import Foundation

/// What was shared out of another app lies here until the app takes it in: a folder for each time, with its files, and with its words in `words`. (ios/ShareIn, OracleDesk/HandedIn.swift)
public enum HandedFiles {
  /// as many as a message takes
  public static let most = 10
  public static let words = "-words.txt"
  /// the folder that the app and its little programs have in common. nil: this app was made without one
  public static let group: URL? = {
    #if os(iOS)
    // (one group for all apps of ours, because each has to be entered by hand at Apple's; and in it a folder for each app)
    guard let g = Bundle.main.object(forInfoDictionaryKey: "OCGroup") as? String, let app = Bundle.main.object(forInfoDictionaryKey: "OCHost") as? String, !app.isEmpty else { return nil }
    return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: g)?.appending(path: "apps/\(app)")
    #else
    nil
    #endif
  }()
  public static var folder: URL? { group?.appending(path: "handed") }
  public struct One: Sendable { public var files: [URL], words: String }
  /// Takes everything out of there, the oldest first. What is still being written stays
  public static func takes(_ from: URL, into: URL) -> One? {
    let f = FileManager.default, all = ((try? f.contentsOfDirectory(at: from, includingPropertiesForKeys: [.creationDateKey])) ?? []).filter { $0.pathExtension != "part" }
    func at(_ u: URL) -> Date { (try? u.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? .distantPast }
    var files: [URL] = [], said: [String] = []
    for d in all.sorted(by: { at($0) < at($1) }) {
      let to = into.appending(path: "handed-" + UUID().uuidString)
      guard (try? f.moveItem(at: d, to: to)) != nil else { continue }
      for u in ((try? f.contentsOfDirectory(at: to, includingPropertiesForKeys: nil)) ?? []).sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
        if u.lastPathComponent == words { if let s = try? String(contentsOf: u, encoding: .utf8) { said.append(s) } } else { files.append(u) }
      }
    }
    return files.isEmpty && said.isEmpty ? nil : One(files: files, words: said.joined(separator: "\n\n"))
  }
}
