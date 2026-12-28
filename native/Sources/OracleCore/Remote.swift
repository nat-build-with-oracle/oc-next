import CryptoKit
import Foundation

// Pictures that lie on the computer purrbot runs on, for a device that cannot read its disk.
extension OracleStore {
  /// where this device can read a picture: its own file, else a copy fetched from purrbot and kept while there is room
  public func shown(_ a: Attachment) async -> URL? {
    if let l = a.local, !l.isFileURL || FileManager.default.fileExists(atPath: l.path) { return l }
    guard a.isImage, !a.path.isEmpty else { return nil }
    // the same path may hold another picture in another message, or on another computer
    let name = (a.id + a.path).utf8.reduce(UInt64(5381)) { $0 &* 33 &+ UInt64($1) }, end = (a.path as NSString).pathExtension
    let copy = URL.cachesDirectory.appending(path: "oc-next-\(name).\(end)"), changes = a.path.hasPrefix("disk:")
    if !changes, FileManager.default.fileExists(atPath: copy.path) { return copy }
    guard let d = try? await api.picture(a.path), !d.isEmpty else { return nil }
    return await Task.detached {
      // a file on a disk may be another picture by now: each has a name of its own
      let to = changes ? URL.cachesDirectory.appending(path: "oc-next-\(name)-\(SHA256.hash(data: d).prefix(6).map { String($0, radix: 16) }.joined()).\(end)") : copy
      return (try? d.write(to: to, options: .atomic)) == nil ? nil : to
    }.value
  }
  /// What there is to see of a step: the pictures that came back, or else those whose paths it names, a file it wrote or a command made. Asked only
  /// when somebody opens the step
  public func pictures(of s: Step, in chat: ChatID?) -> [Attachment] {
    guard s.pictures.isEmpty else { return s.pictures }
    guard api is any Reaching, let chat, chat.hasPrefix("s:"), s.kind == .tool, s.state == .ok || s.state == .failed else { return [] }
    return Transcript.picturePaths([s.input, s.text].compactMap { $0 }.joined(separator: "\n")).enumerated().map { n, p in
      Attachment(id: "\(s.id)-d\(n)", name: (p as NSString).lastPathComponent, path: "disk:\(chat.dropFirst(2))|\(p)", mediaType: Transcript.mediaType(p))
    }
  }
}

extension Transcript {
  /// whole paths of pictures in a text, each once and no more than six. ("$D/a.png" is none: nobody knows here what D was)
  static func picturePaths(_ s: String) -> [String] {
    var seen: Set<String> = []
    return Array(s.matches(of: /(?:^|[\s"'`=(\[,>])((?:~\/|\/(?!\/))[^\s"'`<>|;:,()\[\]$*?{}]+\.(?:png|jpe?g|gif|webp))(?![A-Za-z0-9_\/.-])/.ignoresCase()).map { String($0.1) }.filter { seen.insert($0).inserted }.prefix(6))
  }
}
