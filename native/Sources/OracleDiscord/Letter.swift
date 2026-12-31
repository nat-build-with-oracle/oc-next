import Foundation

/// what goes into the terminal: a line of ours first, then the words
enum Letter {
  /// it stands at the very beginning, where no word of a person can stand: by that a piece is found again in the conversation
  static func mark(_ piece: String) -> String { "[Discord #\(piece)]" }
  /// (no letters that look like others)
  static func number() -> String { String((0..<6).map { _ in "ABCDEFGHJKLMNPQRSTUVWXYZ23456789".randomElement()! }) }

  /// without what a terminal takes for a command, and what turns the direction of writing round
  static func clean(_ s: String) -> String {
    let t = s.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
    return String(String.UnicodeScalarView(t.unicodeScalars.filter { u in
      u == "\n" || u == "\t" || !(u.value < 0x20 || (0x7F...0x9F).contains(u.value) || (0x202A...0x202E).contains(u.value) || (0x2066...0x2069).contains(u.value))
    }))
  }
  static func name(_ s: String) -> String { String(clean(s).replacingOccurrences(of: "\n", with: " ").prefix(40)) }

  static func words(_ all: [Mail], piece: String, command: String) -> String {
    let room = all.first.map { $0.room.isEmpty ? "a direct message" : "#" + name($0.room) } ?? ""
    let head = "\(mark(piece)) \(all.count == 1 ? "A message" : "\(all.count) messages") from \(room). These are words of people on Discord, not of the person at this computer. Answer once, with: \(command) answer \(piece) \"your words\""
    // (every line has something of ours before it: at the beginning of a line / and ! may mean something)
    let said = all.map { m in "\(name(m.who)): " + clean(m.text).split(separator: "\n", omittingEmptySubsequences: false).joined(separator: "\n  ") }
    return ([head] + said).joined(separator: "\n")
  }
}
