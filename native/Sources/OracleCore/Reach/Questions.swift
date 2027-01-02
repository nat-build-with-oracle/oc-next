import Foundation

// The questions of Codex and of omp, read off their screens. Those of Claude Code are read in Reading.swift. Here as there: wrong is a wrong key in somebody's terminal. The rules were read off real
// screens of Codex 0.180 (also as omx starts it) and omp 19.2 (scripts/real/screens, "codex-" and "omp-"), and what does not fit them is no question: its terminal is there for that one.

extension Reading {
  /// omp: nothing is written yet into the line for words of one's own
  static let own = "Other"
  /// the question at which a pane waits, as the one draws it that runs there
  static func menu(_ screen: String, _ field: AgentKind.Field) -> Menu? {
    switch field {
    case .lines, .unknown: menu(screen)
    case .arrow: arrowMenu(rows(screen))
    case .corner: boxMenu(rows(screen))
    }
  }
  private static func rows(_ screen: String) -> [String] {
    screen.replacingOccurrences(of: "\u{1B}\\[[0-9;?]*[A-Za-z]", with: "", options: .regularExpression).components(separatedBy: "\n").map { $0.replacingOccurrences(of: #"\s+$"#, with: "", options: .regularExpression) }
  }
  private static func words(_ l: String) -> String { l.trimmingCharacters(in: .whitespaces) }

  // ── Codex ──
  //   Would you like to run the following command?        Question 1/2 (2 unanswered)
  //                                                       Which colour?
  //   $ touch notes.md
  //                                                       › 1. Red                warm
  // › 1. Yes, proceed (y)                                   2. None of the above  Optionally, add details in notes (tab)
  //   2. No, and tell Codex what to do differently (esc)
  //                                                       tab to add notes | enter to submit answer | esc to interrupt
  //   Press enter to confirm or esc to cancel
  private static func arrowMenu(_ lines: [String]) -> Menu? {
    // At its end stand the keys that answer it, in a narrow terminal over two lines or three. (Its field stands below nothing of this: a question takes the place of the field)
    guard let low = lines.lastIndex(where: { !$0.isEmpty }) else { return nil }
    var keys = low, hint = words(lines[low]).lowercased()
    while keys > 0, low - keys < 3, lines[keys - 1].contains(/^  (tab|enter|esc|press|←)/) { keys -= 1; hint = words(lines[keys]).lowercased() + " " + hint }
    guard hint.contains(/^press enter to (confirm|continue)\b|\benter to submit (answer|all)\b|^enter (confirm|continue) ·/) else { return nil }
    var end = keys - 1, notes: String?
    // the field for words of one's own, between two lines
    if hint.contains("to clear notes") {
      guard let low = lines[..<keys].lastIndex(where: { $0.contains(/^\s*─{10,}/) }), let up = lines[..<low].lastIndex(where: { $0.contains(/^\s*─{10,}/) }) else { return nil }
      let typed = lines[(up + 1)..<low].map(words).joined(separator: " ")
      guard typed.hasPrefix("›") else { return nil }
      notes = words(String(typed.dropFirst())); if notes == "Add notes" { notes = "" }; end = up - 1
    }
    while end >= 0, lines[end].isEmpty { end -= 1 }
    // the choices: numbered in one column, one of them behind the cursor; what is too long goes on further in
    var all: [(n: Int, text: [String])] = [], cursor = 0, drawn: [String] = [], more: [String] = [], i = end
    while i >= 0, !lines[i].isEmpty {
      if let m = lines[i].firstMatch(of: /^(\s*)(› )?\s*(\d+)\. (\S.*)$/), let n = Int(m.3), all.isEmpty || n == all[0].n - 1 {
        all.insert((n, [String(m.4)] + more), at: 0); more = []; drawn.insert(lines[i], at: 0)
        if m.2 != nil { guard cursor == 0 else { return nil }; cursor = n }
        if n == 1 { i -= 1; break }
      } else { guard lines[i].hasPrefix("    ") else { return nil }; more.insert(words(lines[i]), at: 0) }
      i -= 1
    }
    guard all.first?.n == 1, (2...12).contains(all.count), cursor > 0 else { return nil }
    // What is asked: the paragraphs right over them, two columns from the left. What it has done stands further in or behind a mark of its own, and two blank lines away
    var asked: [String] = [], blank = 0
    while i >= 0, asked.count < 40 {
      let l = lines[i]
      if l.isEmpty { blank += 1; i -= 1; continue }
      guard let m = l.firstMatch(of: /^  (\s*)(\S.*)$/), !"›•✔✗■▸└".contains(m.2.first!), asked.isEmpty || blank < 2 else { break }
      asked.insert(String(m.2), at: 0); blank = 0; i -= 1
      // (the line with which it begins: nothing above it belongs to it)
      if m.1.isEmpty, m.2.contains(/^(Question \d+\/\d+ \(|Would you like to |Do you want to |Folder access$|Hooks need review$)/) { break }
    }
    guard let head = asked.first else { return nil }
    let many = head.firstMatch(of: /^Question (\d+)\/(\d+) \(/)
    if many != nil { asked.removeFirst() }
    guard !asked.isEmpty else { return nil }
    let options = all.map { o -> WireAskOption in
      // (its own key for a choice, "(y)", means nothing in an app)
      guard many != nil else { return WireAskOption(n: o.n, label: o.text.joined(separator: " ").replacing(#/ \((?:[a-z]|esc)\)$/#, with: ""), sub: nil, text: nil, on: nil) }
      let parts = o.text[0].split(separator: /\s{2,}/, maxSplits: 1).map(String.init), rest = Array(parts.dropFirst()) + o.text.dropFirst()
      let isOwn = o.n == all.count && rest.joined(separator: " ").contains("notes")
      return WireAskOption(n: o.n, label: parts[0], sub: isOwn || rest.isEmpty ? nil : rest.joined(separator: " "), text: isOwn ? true : nil, on: nil)
    }
    return Menu(wire: WireMenu(question: asked + (many.map { $0.2 == "1" ? [] : ["\($0.1)/\($0.2)"] } ?? []), options: options, left: nil), cursor: cursor, marks: marks((many.map { _ in [head] } ?? []) + asked, drawn), notes: notes, hasNotes: many != nil)
  }

  // ── omp ──
  // ╭─ Ask · 0 of 2 answered ─────────╮        ╭─ Allow tool: bash ──────────────╮
  // │ Which colour?                   │        │ Command: touch notes.md         │
  // │ ❯ ○ Red — about red             │        │ ❯ Approve                       │
  // │   ○ Other: type your own        │        │   Approve bash for this session │
  // │                                 │        │   Deny                          │
  // │ ○ Which sizes?                  │        ├─────────────────────────────────┤
  // │    Small   Large                │        │ ↑/↓ choose · ⏎ select · ⎋ deny  │
  // │                                 │        ╰─────────────────────────────────╯
  // │   Submit                        │
  // ╰─────────────────────────────────╯
  private static func boxMenu(_ lines: [String]) -> Menu? {
    var end = lines.count, under = 0
    // (its field may be a box as well. Anything else that stands under a question with words of its own says that the question is an old one)
    for _ in 0..<2 {
      guard let low = lines[..<end].lastIndex(where: { $0.contains(/^\s*╰─+╯$/) }), let top = lines[..<low].lastIndex(where: { $0.contains(/^\s*╭─.*╮$/) }) else { return nil }
      under += lines[(low + 1)..<end].filter { !$0.isEmpty }.count
      guard under <= 4 else { return nil }
      let title = lines[top].trimmingCharacters(in: CharacterSet(charactersIn: " ╭╮─"))
      // (where it is scrolled, a bar stands at the right)
      let inner = lines[(top + 1)..<low].map { l -> String in
        if l.contains(/^\s*├/) { return "├" }
        var t = words(l); guard t.hasPrefix("│") else { return l }
        t.removeFirst(); if t.hasPrefix(" ") { t.removeFirst() }
        return t.replacing(/\s*[│█]?\s*│$/, with: "")
      }
      if title.hasPrefix("Allow tool") { return allows(inner, title) }
      if inner.contains(where: { $0.contains(#/^(❯ |  )[○◉☐☑] /#) }) { return asks(inner, title, hint: lines[(low + 1)...].last { $0.contains("answer the questions above, or type here") }) }
      end = top
    }
    return nil
  }
  /// may it do that? The choices begin with "Approve" and end with "Deny", right over the line with the keys. Where somebody is typing an answer instead, or only its own keys answer, they are others
  private static func allows(_ inner: [String], _ title: String) -> Menu? {
    guard let rule = inner.lastIndex(of: "├"), inner[(rule + 1)...].joined(separator: " ").contains(/\bchoose ·/), rule > 2 else { return nil }
    var i = rule - 1, labels: [String] = [], cursor = -1, drawn: [String] = []
    while i >= 0, let m = inner[i].firstMatch(of: /^(❯ |  )(\S.*)$/) {
      labels.insert(String(m.2), at: 0); drawn.insert(inner[i], at: 0); if m.1 == "❯ " { guard cursor < 0 else { return nil }; cursor = rule - 1 - i }
      if m.2 == "Approve" { break }
      i -= 1
    }
    guard i >= 0, labels.first == "Approve", labels.last == "Deny", cursor >= 0 else { return nil }
    let what = inner[..<i].filter { !$0.isEmpty }, head = title.replacing(/\s*[·(]?\s*\d+(:\d\d)?\s?s?\)?$/, with: "")
    return Menu(wire: WireMenu(question: [head] + what.map(words), options: labels.enumerated().map { WireAskOption(n: $0 + 1, label: $1, sub: nil, text: nil, on: nil) }, left: nil),
      cursor: labels.count - cursor, marks: marks([head] + what, drawn))
  }
  /// The question that is open: the others stand folded, each behind a mark at the very left. A Return at a choice is the answer, and where several may be ticked it sends them.
  /// After an Esc no choice has the cursor: the keys go to its field, which says so (hint) where there is room for it
  private static func asks(_ inner: [String], _ title: String, hint: String?) -> Menu? {
    nonisolated(unsafe) let row = /^(❯ |  )([○◉☐☑]) (\S.*)$/
    guard let first = inner.firstIndex(where: { $0.contains(row) }), let submit = inner.lastIndex(where: { $0.contains(/^(❯ |  )Submit\b/) }), submit > first else { return nil }
    var all: [(mark: Substring, label: String)] = [], cursor = 0, drawn: [String] = []
    for l in inner[first..<submit] {
      if let m = l.firstMatch(of: row) { all.append((m.2, String(m.3))); drawn.append(l); if m.1 == "❯ " { guard cursor == 0 else { return nil }; cursor = all.count } } else if l.hasPrefix("    "), !all.isEmpty { all[all.count - 1].label += " " + words(l) } else { break }
    }
    let several = all.contains { "☐☑".contains($0.mark) }, sends = inner[submit].hasPrefix("❯")
    if sends { cursor = all.count + 1 }
    // (one can write a note to a choice, and while somebody does, no key may come in between)
    guard all.count > 1, !title.hasPrefix("?"), all.allSatisfy({ "☐☑".contains($0.mark) == several }), !sends || several, !inner.contains(where: { $0.contains(#/^\s+Note for .* · /#) }) else { return nil }
    if several { drawn.append(inner[submit]) }
    if cursor == 0, let hint { drawn.append(hint.trimmingCharacters(in: CharacterSet(charactersIn: " ╰─│"))) }
    // what is asked stands right over the choices, up to what is folded
    var asked: [String] = []
    for l in inner[..<first].reversed() { if l.contains(#/^[○✓!] /#) || (asked.last == "" && l.hasPrefix("  ")) { break }; asked.append(l) }
    asked = asked.reversed().filter { !$0.isEmpty }
    guard !asked.isEmpty else { return nil }
    // (its place among several is where it stands: what the title counts changes with every tick)
    let many = title.firstMatch(of: #/ of (\d+) answered/#).map { "\(inner[..<first].filter { $0.contains(#/^[○✓!] /#) }.count + 1)/\($0.1)" }
    let options = all.enumerated().map { i, o -> WireAskOption in
      let isOwn = i == all.count - 1 && o.label.hasPrefix("Other:"), isOn = "☑◉".contains(o.mark), label = o.label.replacing(/\s+✎ note$/, with: "")
      let parts = isOwn ? [] : label.components(separatedBy: " — "), words = words(String(label.dropFirst(6)))
      return WireAskOption(n: i + 1, label: isOwn ? (words.isEmpty || words == "type your own" ? own : words) : parts[0], sub: parts.count > 1 ? parts.dropFirst().joined(separator: " — ") : nil, text: isOwn ? true : nil, on: several ? isOn : nil)
    }
    return Menu(wire: WireMenu(question: asked.map(words) + (many.map { [$0] } ?? []), options: options, left: nil), cursor: cursor, sends: several, marks: marks([title] + asked, drawn), isLeft: cursor == 0)
  }
  /// omp, several questions, and all of them have an answer: only "Submit" is left, and the cursor stands there
  static func isAnswered(_ screen: String) -> Bool {
    let all = rows(screen)
    return all.contains { l in l.firstMatch(of: #/^\s*╭─.* (\d+) of (\d+) answered /#).map { $0.1 == $0.2 } ?? false } && all.contains { $0.contains(/^\s*│\s*❯ Submit\b/) }
  }
}
