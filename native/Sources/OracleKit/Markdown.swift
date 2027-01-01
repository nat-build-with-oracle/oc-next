import SwiftUI

/// Markdown as blocks. Written for answers that are still being typed: an open code fence or half a table is fine.
public indirect enum Block: Equatable, Sendable {
  public enum Align: Sendable { case left, center, right }
  public struct Item: Equatable, Sendable { public var marker: String; public var done: Bool?; public var blocks: [Block] }
  case heading(Int, String)
  case text(String)
  case list([Item])
  case code(String, String?)
  case table(head: [String], align: [Align], rows: [[String]])
  case quote([Block])
  case rule
}

@MainActor public enum Markdown {
  private static let cache = NSCache<NSString, Box>()
  private final class Box { let blocks: [Block]; init(_ b: [Block]) { blocks = b } }
  /// stranger: somebody else's words, out of a chat that was shared with this device. A table of theirs is cut where one of one's own never is
  public static func blocks(_ s: String, ofStranger stranger: Bool = false) -> [Block] {
    let key = (stranger ? "\u{1}" + s : s) as NSString
    if let hit = cache.object(forKey: key) { return hit.blocks }
    let out = parse(s.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n"), 0, stranger ? (60, 3000) : (2000, 200_000))
    cache.setObject(Box(out), forKey: key)
    return out
  }

  private static func indent(_ l: String) -> Int { l.prefix { $0 == " " || $0 == "\t" }.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) } }
  private static func marker(_ l: String) -> (indent: Int, marker: String, rest: String)? {
    // (one look at the first letter spares most lines the pattern, which is slow)
    guard let c = l.first(where: { $0 != " " && $0 != "\t" }), c.isNumber || "-*+•".contains(c), let m = l.firstMatch(of: /^([ \t]*)([-*+•]|\d{1,4}[.)])[ \t]+(.*)$/) else { return nil }
    return (indent(l), String(m.2), String(m.3))
  }
  private static func cells(_ l: String) -> [String] {
    var t = l.trimmingCharacters(in: .whitespaces)
    if t.hasPrefix("|") { t.removeFirst() }
    if t.hasSuffix("|") && !t.hasSuffix("\\|") { t.removeLast() }
    return t.replacingOccurrences(of: "\\|", with: "\u{1}").components(separatedBy: "|").map { $0.replacingOccurrences(of: "\u{1}", with: "|").trimmingCharacters(in: .whitespaces) }
  }
  private static func isDivider(_ l: String) -> Bool { l.contains("-") && l.contains("|") && l.wholeMatch(of: /[ \t|:\-]+/) != nil }

  /// So deep lists and quotes lie in each other; what lies deeper stays as it was written. (Each level takes a piece of the stack: three thousand signs in one line ended the app, and whose words these are nobody knows)
  private static let deepest = 6
  /// "## Words ##": how deep, and the words. By hand, letter by letter: a pattern tries every place where the words may end, and a line of twelve thousand signs took it four seconds
  private static func heading(_ t: String) -> (Int, String)? {
    let n = t.prefix { $0 == "#" }.count, rest = t.dropFirst(n)
    guard (1...6).contains(n), rest.first?.isWhitespace == true else { return nil }
    let words = rest.drop(while: \.isWhitespace)
    guard !words.isEmpty else { return nil }
    let end = words.lastIndex { $0 != "#" }.map { words[...$0] }, said = end?.lastIndex { !$0.isWhitespace }.map { words[...$0] }
    return (n, String(said ?? words.prefix(1)))
  }

  /// most: so many columns and cells a table has; what follows is read as words. (A line that lacks some is filled up: a wide head over many short lines were eighteen million of them)
  static func parse(_ lines: [String], _ deep: Int = 0, _ most: (columns: Int, cells: Int) = (2000, 200_000)) -> [Block] {
    var out: [Block] = []
    var words: [String] = []
    func close() { if !words.isEmpty { out.append(.text(words.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines))); words = [] } }
    var i = 0
    while i < lines.count {
      let l = lines[i], t = l.trimmingCharacters(in: .whitespaces)
      if t.isEmpty { close(); i += 1; continue }
      // (```words``` in one line is no block)
      if t.hasPrefix("~~~") || (t.hasPrefix("```") && !t.drop { $0 == "`" }.contains("`")) {
        close()
        // four of them hold a block with three inside
        let fence = String(t.prefix { $0 == t.first }), pad = indent(l)
        let lang = t.drop { $0 == fence.first }.trimmingCharacters(in: .whitespaces)
        var body: [String] = []
        i += 1
        while i < lines.count, !lines[i].trimmingCharacters(in: .whitespaces).hasPrefix(fence) { body.append(String(lines[i].dropFirst(min(pad, indent(lines[i]))))); i += 1 }
        i += 1
        out.append(.code(body.joined(separator: "\n"), lang.isEmpty ? nil : lang.split(separator: " ").first.map(String.init)))
        continue
      }
      if t.hasPrefix("#"), let (n, words) = heading(t) { close(); out.append(.heading(n, words)); i += 1; continue }
      if "*-_".contains(t.first!), t.wholeMatch(of: /(\*\s*){3,}|(-\s*){3,}|(_\s*){3,}/) != nil { close(); out.append(.rule); i += 1; continue }
      if deep < deepest, t.hasPrefix(">") {
        close()
        var inner: [String] = []
        while i < lines.count, lines[i].trimmingCharacters(in: .whitespaces).hasPrefix(">") {
          let q = lines[i].trimmingCharacters(in: .whitespaces).dropFirst()
          inner.append(String(q.hasPrefix(" ") ? q.dropFirst() : q))
          i += 1
        }
        out.append(.quote(parse(inner, deep + 1, most)))
        continue
      }
      if t.contains("|"), i + 1 < lines.count, isDivider(lines[i + 1]) {
        close()
        let head = Array(cells(l).prefix(most.columns))
        let align: [Block.Align] = cells(lines[i + 1]).map { $0.hasSuffix(":") ? ($0.hasPrefix(":") ? .center : .right) : .left }
        var rows: [[String]] = []
        i += 2
        while i < lines.count, (rows.count + 2) * head.count <= most.cells, lines[i].contains("|"), !lines[i].trimmingCharacters(in: .whitespaces).isEmpty {
          var r = cells(lines[i])
          while r.count < head.count { r.append("") }
          rows.append(Array(r.prefix(head.count)))
          i += 1
        }
        out.append(.table(head: head, align: head.indices.map { $0 < align.count ? align[$0] : .left }, rows: rows))
        continue
      }
      if deep < deepest, let first = marker(l) {
        close()
        var items: [Block.Item] = []
        while i < lines.count, let m = marker(lines[i]), m.indent < first.indent + 2, m.indent + 2 > first.indent {
          var inner = [m.rest]
          let content = m.indent + m.marker.count + 1
          i += 1
          while i < lines.count {
            let n = lines[i]
            if n.trimmingCharacters(in: .whitespaces).isEmpty {
              // a blank line stays in the item only when what follows is indented under it
              guard i + 1 < lines.count, indent(lines[i + 1]) >= min(content, m.indent + 2), !lines[i + 1].trimmingCharacters(in: .whitespaces).isEmpty else { break }
              inner.append(""); i += 1; continue
            }
            if indent(n) >= m.indent + 2 { inner.append(String(n.dropFirst(min(content, n.prefix { $0 == " " || $0 == "\t" }.count)))); i += 1; continue }
            if marker(n) != nil || n.hasPrefix("#") || n.hasPrefix("```") || n.hasPrefix(">") || n.contains("|") { break }
            inner.append(n); i += 1
          }
          var done: Bool?
          if inner[0].hasPrefix("["), let c = inner[0].firstMatch(of: /^\[([ xX])\]\s+/) { done = c.1 != " "; inner[0] = String(inner[0].dropFirst(c.0.count)) }
          items.append(Block.Item(marker: m.marker.first?.isNumber == true ? m.marker : "•", done: done, blocks: parse(inner, deep + 1, most)))
          // one blank line between items keeps the list together
          if i < lines.count, lines[i].trimmingCharacters(in: .whitespaces).isEmpty, i + 1 < lines.count, let n = marker(lines[i + 1]), n.indent < first.indent + 2, (n.marker.first?.isNumber == true) == (first.marker.first?.isNumber == true) { i += 1 }
        }
        out.append(.list(items))
        continue
      }
      words.append(l)
      i += 1
    }
    close()
    return out
  }

  // ── words inside a block ──
  private static let lines = NSCache<NSString, Line>()
  private final class Line { let s: AttributedString; init(_ s: AttributedString) { self.s = s } }
  /// An answer may quote anybody. What opens in a browser or writes a mail is a link; a file, a program or another app's own
  /// address is not, its words stay.
  private static let opens: Set<String> = ["http", "https", "mailto"]
  /// endings that are file names far more often than countries: "kit.md" and "main.rs" are no addresses
  private static let endings: Set<String> = ["md", "rs", "sh", "py", "js", "ts", "cc", "pl", "so", "ps", "vb", "kt", "go", "gz", "xz", "db", "mm", "hs", "ex", "ml", "mo", "po", "cs", "rb", "am", "la", "tf", "nu", "ph", "sc", "st", "id"]
  private static let names: Set<String> = ["com", "net", "org", "app", "dev", "info", "biz", "xyz", "gov", "edu", "shop", "online", "site", "store", "cloud", "tech", "page", "link", "live"]
  /// the place a link goes to, when its own words name another one: "mybank.com" that opens somewhere else
  private static func elsewhere(_ words: String, _ u: URL) -> String? {
    // (an address that shall deceive somebody stands at the front, where it is read: in more than that nobody searches for one, it took three seconds)
    let t = String(words.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300)).lowercased()
    if u.scheme?.lowercased() == "mailto" {
      let to = u.absoluteString.dropFirst(7).prefix { $0 != "?" }
      return t.contains("@") && t != to.lowercased() ? String(to) : nil
    }
    // (URL writes a Thai or Chinese name down in Latin letters: both sides are compared that way)
    func bare(_ h: String) -> String { let n = URL(string: "http://\(h)")?.host()?.lowercased() ?? h; return n.hasPrefix("www.") ? String(n.dropFirst(4)) : n }
    guard let real = u.host()?.lowercased() else { return nil }
    var said: String?
    if let m = t.firstMatch(of: /(?:[a-z][a-z0-9+.\-]*:\/\/|\bwww\.)([^\s\/:?#]+)/) { said = String(m.1) }
    else if let m = t.wholeMatch(of: /((?:[^\s\/:?#.]+\.)+([^\s\/:?#.\d]{2,}))(?:[\/:?#]\S*)?/), names.contains(String(m.2)) || (m.2.count == 2 && !endings.contains(String(m.2))) { said = String(m.1) }
    // "https://mybank.com@somewhere.else": what stands before the @ is a name to log in with, not the place
    guard let said, said.contains("@") || bare(said) != bare(real) else { return nil }
    return real
  }
  private static func honest(_ a: AttributedString) -> AttributedString {
    guard a.runs[\.link].contains(where: { $0.0 != nil }) else { return a }
    var out = AttributedString()
    for (link, range) in a.runs[\.link] {
      var piece = AttributedString(a[range])
      guard let u = link else { out += piece; continue }
      guard opens.contains(u.scheme?.lowercased() ?? "") else { piece.link = nil; out += piece; continue }
      out += piece
      if let real = elsewhere(String(piece.characters), u) { out += AttributedString(" (\(real))") }
    }
    return out
  }
  /// Where an address ends that stands bare among words. Thai is written without spaces, and "(https://…/40)ครับ" went to the browser with the bracket and the word behind it (Nat, 1 Jan 2027).
  /// A letter of a script without spaces ends it right behind a letter, a digit or a bracket. Behind "/", "_" or "-" it belongs to it, as in wiki/แมว2ตัว, and then only a bracket too many ends it. Then goes what only
  /// closes the sentence. (Café and München are Latin and stay whole)
  static func end(of s: String) -> String.Index {
    var end = s.endIndex, last: Character = "/", isOwn = false, open = 0
    for i in s.indices {
      let c = s[i]
      if hasNoSpaces(c), last.isASCII {
        if isOwn ? open < 0 && (last == ")" || last == "]") : last.isLetter || last.isNumber || last == ")" || last == "]" { end = i; break }
        isOwn = true
      }
      if c == "(" || c == "[" { open += 1 } else if c == ")" || c == "]" { open -= 1 }
      last = c
    }
    while end > s.startIndex {
      let i = s.index(before: end), all = s[..<end]
      switch s[i] {
      case ".", ",", ";", ":", "!", "?", "'", "\"", "*", "…", "”", "’": end = i
      case ")": if all.count(where: { $0 == ")" }) > all.count(where: { $0 == "(" }) { end = i } else { return end }
      case "]": if all.count(where: { $0 == "]" }) > all.count(where: { $0 == "[" }) { end = i } else { return end }
      default: return end
      }
    }
    return end
  }
  /// Thai, Lao, Burmese, Khmer, Japanese and Chinese
  private static let noSpaces: [ClosedRange<UInt32>] = [0x0E00...0x0EFF, 0x1000...0x109F, 0x1780...0x17FF, 0x3040...0x30FF, 0x3400...0x9FFF]
  private static func hasNoSpaces(_ c: Character) -> Bool { c.unicodeScalars.first.map { u in noSpaces.contains { $0.contains(u.value) } } ?? false }
  private static func ended(_ a: AttributedString) -> AttributedString {
    var a = a
    for (link, range) in a.runs[\.link].reversed() {
      guard let link, link.scheme?.hasPrefix("http") == true else { continue }
      let words = String(a[range].characters)
      // (only where the address itself is what one reads: a link with words of its own ends where its writer said)
      guard words.hasPrefix("http://") || words.hasPrefix("https://") || words.hasPrefix("www.") else { continue }
      let end = end(of: words), far = words.distance(from: words.startIndex, to: end)
      guard end < words.endIndex, far > 8, let u = URL(string: (words.hasPrefix("www.") ? "http://" : "") + words[..<end]), (link.absoluteString.removingPercentEncoding ?? "").hasSuffix(words) else { continue }
      let cut = a.characters.index(range.lowerBound, offsetBy: far)
      a[range.lowerBound..<cut].link = u
      a[cut..<range.upperBound].link = nil
    }
    return a
  }
  /// bold, italic, `code` and links, without colours: the view adds them. Bare addresses become links too.
  public static func inline(_ s: String) -> AttributedString {
    if let hit = lines.object(forKey: s as NSString) { return hit.s }
    var a = (try? AttributedString(markdown: s, options: .init(allowsExtendedAttributes: false, interpretedSyntax: .inlineOnlyPreservingWhitespace, failurePolicy: .returnPartiallyParsedIfPossible))) ?? AttributedString(s)
    if s.contains("://") || s.contains("www."), let find = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) {
      let plain = String(a.characters)
      for m in find.matches(in: plain, range: NSRange(plain.startIndex..., in: plain)) {
        guard let u = m.url, u.scheme?.hasPrefix("http") == true, let r = Range(m.range, in: plain), plain[r].contains("://") || plain[r].lowercased().hasPrefix("www."), let ar = Range(r, in: a), a[ar].link == nil else { continue }
        a[ar].link = u
      }
    }
    a = honest(ended(a))
    lines.setObject(Line(a), forKey: s as NSString)
    return a
  }
}

/// very small colouring for code: comments, strings, numbers and the usual words. Enough to read by, in any language.
enum CodeColour {
  enum Kind { case comment, string, number, word }
  private static let words: Set<String> = ["let", "var", "const", "func", "function", "def", "return", "if", "else", "elif", "for", "while", "in", "of", "import", "from", "export", "class", "struct", "enum", "protocol", "extension", "public", "private", "static", "async", "await", "try", "catch", "throw", "throws", "guard", "switch", "case", "default", "new", "true", "false", "nil", "null", "None", "True", "False", "self", "this", "type", "interface", "with", "as", "and", "or", "not", "do", "done", "then", "fi", "echo", "select", "SELECT", "FROM", "WHERE", "fn", "pub", "use", "mut", "impl", "match", "break", "continue", "lambda", "yield", "print"]
  static func spans(_ code: String, _ lang: String?) -> [(Range<String.Index>, Kind)] {
    guard code.count < 20_000, !["text", "txt", "md", "markdown", "diff"].contains(lang ?? "") else { return [] }
    let hash = ["python", "py", "sh", "bash", "zsh", "ruby", "yaml", "yml", "toml", "r", "make", "dockerfile", "nix"].contains(lang ?? "") || lang == nil
    let pattern = "(" + (hash ? "(?m)(?:^|(?<=\\s))#.*$" : "//.*$|/\\*[\\s\\S]*?\\*/") + ")|(\"(?:[^\"\\\\\\n]|\\\\.)*\"|'(?:[^'\\\\\\n]|\\\\.)*'|`[^`]*`)|\\b(\\d[\\d_.]*)\\b|\\b([A-Za-z_]+)\\b"
    guard let re = try? NSRegularExpression(pattern: pattern, options: hash ? [] : [.anchorsMatchLines]) else { return [] }
    return re.matches(in: code, range: NSRange(code.startIndex..., in: code)).compactMap { m in
      guard let r = Range(m.range, in: code) else { return nil }
      if m.range(at: 1).location != NSNotFound { return (r, .comment) }
      if m.range(at: 2).location != NSNotFound { return (r, .string) }
      if m.range(at: 3).location != NSNotFound { return (r, .number) }
      return words.contains(String(code[r])) ? (r, .word) : nil
    }
  }
}
