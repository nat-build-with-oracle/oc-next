import Foundation

/// The words of a friend on their way into a chat, and the mark by which everybody knows them again
public enum ShareWords {
  /// as long as a person writes
  public static let most = 4000
  static func isHidden(_ u: Unicode.Scalar) -> Bool {
    switch u.value { case 0x0A: false; case 0..<0x20, 0x7F..<0xA0, 0xAD, 0x061C, 0x180E, 0x200B, 0x200E, 0x200F, 0x2028...0x202E, 0x2060...0x206F, 0xFEFF, 0xFFF9...0xFFFB, 0xE0000...0xE01EF: true; default: false }
  }
  /// A letter carries four marks at most (Thai has two): with hundreds of them it becomes a tower that is drawn over everything above it
  public static func flat(_ t: String) -> String {
    var n = 0
    return String(String.UnicodeScalarView(t.unicodeScalars.filter { u in
      // (nearly every letter that is written is none: these need no look into the tables)
      if u.value < 0x300 { n = 0; return true }
      switch u.properties.generalCategory { case .nonspacingMark, .enclosingMark: n += 1; default: n = 0 }
      return n <= 4
    }))
  }
  /// without what cannot be seen. nil: nothing is left, or it is too long
  public static func clean(_ words: String) -> String? {
    var t = words
    for end in ["\r\n", "\r", "\u{85}", "\u{2028}", "\u{2029}"] { t = t.replacing(end, with: "\n") }
    t = flat(String(String.UnicodeScalarView(t.unicodeScalars.compactMap { $0 == "\t" ? " " : isHidden($0) ? nil : $0 }))).trimmingCharacters(in: .whitespacesAndNewlines)
    return t.isEmpty || t.unicodeScalars.count > most ? nil : t
  }
  /// a name out of a stranger's hand, for the eyes
  public static func short(_ t: String, _ n: Int = 40) -> String { String((clean(t) ?? "").replacing("\n", with: " ").prefix(n)) }
  /// The first letter is ours, so no "!" and no "/" of theirs stands at the start; every line of theirs begins with ">", so none can pass for ours.
  /// "@/a/file" would bring a file of this computer along: a space stands behind such an @. And one stands at the end, because the last word may have opened a menu under the field ("@", ":"), or be a "\", and Return would then
  /// not send: the words stayed there, and the next ones of the person went out behind them, as the friend's (1 Jan 2027, Claude Code 2.1.358)
  public static func marked(_ words: String, by name: String) -> String? {
    clean(words).map { "[guest: \(self.name(name))] (invited by link, not your owner)\n" + apart($0).split(separator: "\n", omittingEmptySubsequences: false).map { "> \($0)" }.joined(separator: "\n") + " " }
  }
  private static func apart(_ t: String) -> String {
    var out = "", was: Character = " "
    for c in t { if was == "@", out.dropLast().last.map({ !$0.isLetter && !$0.isNumber }) ?? true, !c.isWhitespace { out.append(" ") }; out.append(c); was = c }
    return out
  }
  /// the words of such a message again. nil: it is none
  public static func unmarked(_ said: String) -> (name: String, words: String)? {
    guard let m = said.prefixMatch(of: /\[guest: ([^\]\n]{1,40})\] \(invited by link, not your owner\)\n/) else { return nil }
    let lines = said[m.range.upperBound...].split(separator: "\n", omittingEmptySubsequences: false)
    // (the transcript trims the end of a line)
    guard lines.allSatisfy({ $0.hasPrefix(">") }) else { return nil }
    return (String(m.1), lines.map { $0.hasPrefix("> ") ? $0.dropFirst(2) : $0.dropFirst() }.joined(separator: "\n"))
  }
  /// whoever shares writes it. Letters, figures and spaces
  public static func name(_ s: String) -> String { let t = String(flat(s).filter { $0.isLetter || $0.isNumber || $0 == " " }.prefix(24)).trimmingCharacters(in: .whitespaces); return t.isEmpty ? "Friend" : t }
}
