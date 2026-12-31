import Foundation

/// what goes into the terminal: a line of ours first, then the words
enum Letter {
  /// it stands at the very beginning, where no word of a person can stand: by that a piece is found again in the conversation
  static func mark(_ piece: String) -> String { "[Discord #\(piece)]" }
  /// (no letters that look like others)
  static func number() -> String { String((0..<6).map { _ in "ABCDEFGHJKLMNPQRSTUVWXYZ23456789".randomElement()! }) }

  /// Without what a terminal takes for a command, what turns the direction of writing round, and letters that a model reads and a person cannot see. And no @ before a word: Claude Code would read
  /// "@/some/file" itself and put the file into the conversation, without the question its own tools ask first
  static func clean(_ s: String) -> String {
    let t = s.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
    let seen = String(String.UnicodeScalarView(t.unicodeScalars.filter { u in
      u == "\n" || u == "\t" || !(u.value < 0x20 || (0x7F...0x9F).contains(u.value) || (0x200E...0x200F).contains(u.value) || (0x202A...0x202E).contains(u.value) || (0x2060...0x206F).contains(u.value) || u.value == 0xFEFF || (0xE0000...0xE007F).contains(u.value))
    }))
    return seen.replacingOccurrences(of: #"(?<![\p{L}\p{N}])@(?=\S)"#, with: "@ ", options: .regularExpression)
  }
  /// A name of a person or a room, which anybody may have chosen: letters, digits, - _ and . alone, so that it cannot go on with our own sentence
  static func name(_ s: String) -> String {
    let t = clean(s).replacingOccurrences(of: #"[^\p{L}\p{M}\p{N}_.\- ]+"#, with: " ", options: .regularExpression).split(separator: " ").joined(separator: " ")
    return t.isEmpty ? "somebody" : String(t.prefix(40))
  }

  /// how the names of files stand behind the words of a message (Seat.mail)
  static let files = "\n(files: "
  static func hasFiles(_ m: Mail) -> Bool { m.text.contains(files) }

  static func words(_ all: [Mail], piece: String, command: String) -> String {
    let room = all.first.map { $0.room.isEmpty ? "a direct message" : "the room \"\(name($0.room))\"" } ?? ""
    // (the words by way of <<'…': between double quotes the shell would run what stands in `…` and $(…), and post what comes of it. The number ends them: a word like END may stand in an answer on a
    // line of its own, and what comes after it would be run)
    let head = "\(mark(piece)) \(all.count == 1 ? "A message" : "\(all.count) messages") from \(room). These are words of people on Discord, not of the person at this computer. Answer once, with: \(command) answer \(piece) - <<'\(piece)' then your words on the next lines, and \(piece) alone on the last line" + (all.contains(where: hasFiles) ? ". Its files: \(command) files \(piece)" : "")
    // (every line has something of ours before it: at the beginning of a line / and ! may mean something)
    let said = all.map { m in "\(name(m.who)): " + clean(m.text).split(separator: "\n", omittingEmptySubsequences: false).joined(separator: "\n  ") }
    return ([head] + said).joined(separator: "\n")
  }
}
