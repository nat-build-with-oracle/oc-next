import Foundation

/// Who really wrote a message that stands in a transcript as the person's. Agents write to each other through the same line (`herdr agent
/// prompt`), and a transcript has no word for it: only how such a message begins tells.
public enum Hand: Equatable, Sendable {
  case person
  /// another oracle, and the computer it named: "Homekeeper", "garden"
  case oracle(String, at: String)
  /// a command that ran in a pane of its own and reports back
  case pane(String, code: Int)
  /// the text of a skill that somebody called by its name
  case skill(String)
  /// a friend whom the person let into this chat, by the name that the person gave them (ShareWords.marked)
  case guest(String)
}

extension Transcript {
  /// whose words these are, and the words without the mark that says so
  public static func hand(_ text: String) -> (by: Hand, words: String) {
    if text.hasPrefix("[") {
      if let g = ShareWords.unmarked(text) { return (.guest(g.name), g.words) }
      // "[⌘J from studio home w1:p1 → session] …": typed by the person in another terminal, and handed on
      if let m = text.prefixMatch(of: /\[⌘[^\]\n]{1,120}\]\s*/) { return (.person, String(text[m.range.upperBound...])) }
      // "[garden: Homekeeper Oracle, w4:p1] …" · "[attic/kim:river] …". A computer's name is written small; "[Image: …]" is something else
      if let m = text.prefixMatch(of: /\[([a-z][A-Za-z0-9]{0,24})([\/._-][A-Za-z0-9._\/-]{1,24})?\s*:\s*([^\]\n]{1,90})\]\s*/), let name = sender(String(m.3)) { return (.oracle(name, at: String(m.1)), String(text[m.range.upperBound...])) }
    } else if text.hasPrefix("PANE ") {
      if let m = text.prefixMatch(of: /PANE \w+:\w+ \(?([^\n]{0,160}?)\)? ?rc=(-?\d+)( in [\d.]+ ?m?s)?\s*/) { return (.pane(String(m.1), code: Int(m.2) ?? 0), String(text[m.range.upperBound...])) }
    } else if text.hasPrefix("Base directory for this skill: ") {
      if let m = text.prefixMatch(of: /Base directory for this skill: (\S+)\s*/) { return (.skill((String(m.1) as NSString).lastPathComponent), String(text[m.range.upperBound...])) }
    }
    return (.person, text)
  }
  /// Words that went to several chats at once say so: "[⌘J from studio home w1:p1 → session] …" is "session". nil: only to this one
  public static func scope(_ text: String) -> String? { text.hasPrefix("[⌘") ? text.prefixMatch(of: /\[⌘[^\]\n]{1,100}→ ([^\]\n]{1,60})\]/).map { String($0.1) } : nil }
  /// "Homekeeper Oracle, w4:p1" is Homekeeper; "river-3d" is River 3d
  private static func sender(_ s: String) -> String? {
    let name = s.replacing(/[,(]?\s*\bw\w+:p\w+.*$/, with: "").split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
    guard name.contains(where: \.isLetter) else { return nil }
    return name.contains(" ") ? OracleStore.short(name) : OracleStore.title(name)
  }
}
