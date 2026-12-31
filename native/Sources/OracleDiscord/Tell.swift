import Foundation
import OracleKit

/// `discord answer K3F7Q2 "your words"`: the other end of the app, for an oracle in its terminal. The words may also come by standard input: `discord answer K3F7Q2 -`
struct Wish: Codable, Sendable { var does: String; var piece: String; var words = "" }
struct Told: Codable, Sendable { var ok: Bool; var said: String }
enum Tell {
  static func run(_ a: [String]) -> Int32 {
    guard a.count >= 3 && ["answer", "more"].contains(a[0]) || a.count == 2 && a[0] == "files" else {
      print("discord answer NUMBER - <<'NUMBER'      answers the message of that number, once: your words on the next lines, NUMBER alone on the last one\ndiscord more NUMBER - <<'NUMBER'        adds something to an answer that went out\ndiscord files NUMBER                    fetches the files that came with it, and says where they lie\ndiscord answer NUMBER 'your words'      for a few plain words")
      return a.isEmpty || a[0] == "help" ? 0 : 2
    }
    let words = a.count == 2 ? "" : a[2] == "-" ? String(decoding: (try? FileHandle.standardInput.readToEnd()) ?? Data(), as: UTF8.self) : a.dropFirst(2).joined(separator: " ")
    let piece = a[1].hasPrefix("#") ? String(a[1].dropFirst()) : a[1], door = ProcessInfo.processInfo.environment["OC_NEXT_DISCORD_SOCK"] ?? ""
    guard let d = try? JSONEncoder().encode(Wish(does: a[0], piece: piece, words: words)) else { return 1 }
    guard let r = Control.ask(door, d) else {
      if a[0] == "files" { print("Oracle Discord is not open: try again later"); return 1 }
      return keep(d, piece, beside: door)
    }
    // (it went in, and what came of it nobody knows: said once more it might stand there twice)
    guard let t = try? JSONDecoder().decode(Told.self, from: r) else { print("Oracle Discord ended while it was at it. Look into Discord before you answer again"); return 1 }
    print(t.said)
    return t.ok ? 0 : 1
  }
  /// the app is closed: the answer lies beside it, and goes out when it is open again (Office.late)
  private static func keep(_ d: Data, _ piece: String, beside door: String) -> Int32 {
    // (said now: afterwards nobody would hear it)
    if let w = try? JSONDecoder().decode(Wish.self, from: d), let no = Letter.refuses(w.words) { print(no); return 1 }
    let f = URL(fileURLWithPath: door).deletingLastPathComponent().appending(path: "answers")
    guard !door.isEmpty, piece.range(of: "^[A-Za-z0-9]{4,12}$", options: .regularExpression) != nil, (try? FileManager.default.createDirectory(at: f, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])) != nil,
      FileManager.default.createFile(atPath: f.appending(path: "\(Int(Date.now.timeIntervalSince1970 * 1000))-\(piece).json").path, contents: d, attributes: [.posixPermissions: 0o600]) else { print("Oracle Discord is not open. Your answer was not sent"); return 1 }
    print("Oracle Discord is not open. Your answer is written down and goes out when it is open again; do not send it again")
    return 0
  }
  @MainActor static func listen(_ path: String, _ office: Office) -> Control? {
    // (an answer has a few thousand letters. More than this is a file that went the wrong way)
    Control(path, most: 200_000) { d in
      guard let w = try? JSONDecoder().decode(Wish.self, from: d) else { return Data("{\"ok\":false,\"said\":\"not understood\"}".utf8) }
      let r = w.does == "files" ? await office.files(w.piece) : await office.answer(w.piece, w.words, more: w.does == "more")
      return (try? JSONEncoder().encode(Told(ok: r.ok, said: r.text))) ?? Data()
    }
  }
}
