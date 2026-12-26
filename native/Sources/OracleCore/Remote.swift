import Foundation

// Pictures that lie on the computer purrbot runs on, for a device that cannot read its disk.
extension OracleStore {
  /// where this device can read a picture: its own file, else a copy fetched from purrbot and kept while there is room
  public func shown(_ a: Attachment) async -> URL? {
    if let l = a.local, !l.isFileURL || FileManager.default.fileExists(atPath: l.path) { return l }
    guard a.isImage, !a.path.isEmpty else { return nil }
    // the same path may hold another picture in another message, or on another computer
    let name = (a.id + a.path).utf8.reduce(UInt64(5381)) { $0 &* 33 &+ UInt64($1) }
    let copy = URL.cachesDirectory.appending(path: "oc-next-\(name).\((a.path as NSString).pathExtension)")
    if FileManager.default.fileExists(atPath: copy.path) { return copy }
    guard let d = try? await api.picture(a.path), !d.isEmpty else { return nil }
    return (try? d.write(to: copy, options: .atomic)) == nil ? nil : copy
  }
}
