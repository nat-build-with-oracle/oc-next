import Foundation
import OracleKit

/// `discord answer K3F7Q2 "your words"`: the other end of the app, for an oracle in its terminal. The words may also come by standard input: `discord answer K3F7Q2 -`
struct Wish: Codable, Sendable { var piece: String; var words: String }
struct Told: Codable, Sendable { var ok: Bool; var said: String }
enum Tell {
  static func run(_ a: [String]) -> Int32 {
    guard a.count >= 3, a[0] == "answer" else { print("discord answer NUMBER \"your words\"      answers the message of that number\ndiscord answer NUMBER -                 the same, with the words from standard input"); return a.isEmpty || a[0] == "help" ? 0 : 2 }
    let words = a[2] == "-" ? String(decoding: (try? FileHandle.standardInput.readToEnd()) ?? Data(), as: UTF8.self) : a.dropFirst(2).joined(separator: " ")
    let piece = a[1].hasPrefix("#") ? String(a[1].dropFirst()) : a[1]
    guard let d = try? JSONEncoder().encode(Wish(piece: piece, words: words)), let r = Control.ask(ProcessInfo.processInfo.environment["OC_NEXT_DISCORD_SOCK"] ?? "", d), let t = try? JSONDecoder().decode(Told.self, from: r) else {
      print("Oracle Discord is not open. Your answer was not sent"); return 1
    }
    print(t.said)
    return t.ok ? 0 : 1
  }
  @MainActor static func listen(_ path: String, _ office: Office) -> Control? {
    Control(path) { d in
      guard let w = try? JSONDecoder().decode(Wish.self, from: d) else { return Data("{\"ok\":false,\"said\":\"not understood\"}".utf8) }
      let r = await office.answer(w.piece, w.words)
      return (try? JSONEncoder().encode(Told(ok: r.ok, said: r.text))) ?? Data()
    }
  }
}
