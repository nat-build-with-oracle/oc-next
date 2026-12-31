import Foundation

// A transcript as people read it. One turn of an oracle is one message: its answer first, and everything it did on the
// way (thinking, tools, words between two tools) folded into steps. Pure functions, no state.
public enum Transcript {
  /// a report this long is an answer of its own, also when tools ran after it: it is never folded away
  static let longSay = 600

  public static func messages(_ wire: [WireMessage]) -> [Message] {
    var out: [Message] = []
    var turn = TurnFold(id: "")
    var open = false
    func close() {
      if open, let m = turn.message() { out.append(m) }
      open = false
    }
    for m in wire {
      let at = m.at.map { Date(timeIntervalSince1970: $0 / 1000) }
      switch m.role {
      case "assistant":
        if m.model == "<synthetic>" {
          close()
          let said = m.blocks.compactMap(\.text).joined(separator: "\n")
          if said.hasPrefix("No response requested") { continue }
          var f = Message(id: m.uuid ?? UUID().uuidString, author: .oracle, text: "", at: at)
          f.failure = failure(from: said)
          out.append(f)
          continue
        }
        if !open { turn = TurnFold(id: m.uuid ?? UUID().uuidString, at: at); open = true }
        turn.add(m.blocks)
        if let at, m.blocks.contains(where: { $0.type == "text" && $0.text?.isEmpty == false }) { turn.said = at }
      case "user":
        let results = m.blocks.filter { $0.type == "tool_result" }
        if !results.isEmpty { turn.results(results) }
        guard let said = person(m) else { continue }
        close()
        out.append(said)
      // Reach's own: a part of the transcript that was not read ("cut" before the first message, "gap" in between)
      case "note": close(); out.append(Message(id: m.uuid ?? "note", author: .note, text: m.blocks.first?.text ?? ""))
      default: continue
      }
    }
    // nothing came after it: whoever knows the session knows whether it goes on (Conversation.show)
    if open, let m = turn.message(open: true) { out.append(m) }
    return out
  }

  /// what a person typed, or nil for the transcript's own notes and tool results
  static func person(_ m: WireMessage) -> Message? {
    let id = m.uuid ?? UUID().uuidString
    let at = m.at.map { Date(timeIntervalSince1970: $0 / 1000) }
    var files: [Attachment] = m.blocks.filter { $0.type == "image" }.enumerated().map { i, b in
      // Oracle One tells where it stands in the transcript, and fetches it when it is looked at
      if let s = b.src, s.hasPrefix("shot:") { return Attachment(id: "\(id)-\(i)", name: "image", path: s, mediaType: mediaType(s)) }
      // purrbot sends no bytes of a very large one: then it stands there by its name, like any file
      return Attachment(id: "\(id)-\(i)", name: "image", path: "", mediaType: b.src == nil ? "" : "image/png", local: b.src.flatMap(URL.init(string:)))
    }
    // of a PDF purrbot tells only that there was one
    files += m.blocks.filter { $0.type == "document" }.indices.map { Attachment(id: "\(id)-d\($0)", name: "PDF", path: "", mediaType: "application/pdf") }
    var text = m.blocks.filter { $0.type == "text" }.compactMap(\.text).joined(separator: "\n\n")
    if let c = between(text, "<command-name>", "</command-name>") {
      text = [c, between(text, "<command-args>", "</command-args>") ?? ""].filter { !$0.isEmpty }.joined(separator: " ")
    }
    for tag in ["system-reminder", "local-command-stdout", "local-command-caveat", "task-notification", "command-message"] { text = strip(text, tag) }
    // what somebody pasted into a terminal stands between two tags
    if text.contains("<pasted_content") { text = text.replacingOccurrences(of: #"</?pasted_content[^>\n]*>"#, with: "", options: .regularExpression) }
    text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if text.hasPrefix("[Request interrupted by user") { return Message(id: id, author: .note, text: "stopped", at: at) }
    if text.hasPrefix("This session is being continued from a previous conversation") { return Message(id: id, author: .note, text: "summary", at: at) }
    // Claude Code's own notes are tags from one end to the other. A person may begin with one: "<Button disabled> is not grey, why?"
    let tag = "([a-z]+([-_][a-z]+)+|channel)"
    if text.hasPrefix("<"), text.range(of: "^<\(tag)[ >][\\s\\S]*</\(tag)>$", options: .regularExpression) != nil { return nil }
    files += named(in: &text, id)
    text = marks(text, files.contains { $0.isImage || $0.name == "image" })
    if text.isEmpty && files.isEmpty { return nil }
    var out = Message(id: id, author: .me, text: text, at: at)
    out.files = files
    return out
  }

  /// "[Image #7] what is this": Claude Code's own marks for pictures, numbered through the whole session. In front of the words they go, for the
  /// pictures stand there; between the words they count the pictures of this message
  static func marks(_ s: String, _ hasPictures: Bool) -> String {
    guard hasPictures, s.contains("[Image #") else { return s }
    let bare = s.replacingOccurrences(of: #"^(\[Image #\d+\]\s*)+"#, with: "", options: .regularExpression)
    guard bare.contains("[Image #") else { return bare }
    var out = "", rest = s[...], n = 0
    while let r = rest.range(of: #"\[Image #\d+\]"#, options: .regularExpression) { n += 1; out += rest[..<r.lowerBound] + "(\(n))"; rest = rest[r.upperBound...] }
    return out + rest
  }
  /// what the agent is told when there are files and no words
  static let noWords = "(see the attached files)"
  /// takes the files off the end of what was said
  static func named(in text: inout String, _ id: String) -> [Attachment] {
    var files: [Attachment] = []
    // this app writes it for a chat in a pane and for a group: "(attached: <path>, <path>)"
    if let r = text.range(of: #"\n*\(attached: ([^)]+)\)$"#, options: .regularExpression) {
      let list = text[r].drop { $0 != ":" }.dropFirst().dropLast()
      for (i, p) in list.split(separator: ",").enumerated() {
        let path = p.trimmingCharacters(in: .whitespaces)
        files.append(Attachment(id: "\(id)-f\(i)", name: staged((path as NSString).lastPathComponent), path: path, mediaType: mediaType(path), local: URL(fileURLWithPath: path)))
      }
      text.removeSubrange(r)
    }
    // purrbot names what is not a picture or a PDF at the end of the prompt: "Attached files: <path> (<name>), ..."
    if let r = text.range(of: #"\n*Attached files: .+$"#, options: .regularExpression) {
      let list = text[r].drop { $0 != ":" }.dropFirst()
      for (i, one) in list.components(separatedBy: "), ").enumerated() {
        let path = (one.range(of: " (", options: .backwards).map { String(one[..<$0.lowerBound]) } ?? one).trimmingCharacters(in: .whitespaces)
        guard path.hasPrefix("/") else { continue }
        files.append(Attachment(id: "\(id)-a\(i)", name: staged((path as NSString).lastPathComponent), path: path, mediaType: mediaType(path), local: URL(fileURLWithPath: path)))
      }
      text.removeSubrange(r)
    }
    if text == noWords { text = "" }
    return files
  }

  /// a file's own name: purrbot stages an upload as "<time>-<5 letters>-<name>"
  static func staged(_ name: String) -> String { name.replacingOccurrences(of: #"^\d{14}-[a-z0-9]{5}-"#, with: "", options: .regularExpression) }

  /// why there was no answer, from what Claude Code wrote
  public static func failure(from said: String) -> Failure {
    let low = said.lowercased()
    if low.contains("limit") {
      let resets = said.range(of: #"resets? (at )?"#, options: [.regularExpression, .caseInsensitive]).map { String(said[$0.upperBound...]) }?
        .split(whereSeparator: { "\n·(".contains($0) }).first.map { $0.trimmingCharacters(in: .whitespaces) }
      return Failure(kind: .limit, detail: said, resets: resets)
    }
    if low.contains("log in") || low.contains("login") || low.contains("logged in") || low.contains("oauth") || low.contains("api key") || low.contains("401") { return Failure(kind: .login, detail: said) }
    if low.contains("model") && (low.contains("not exist") || low.contains("not available") || low.contains("access")) { return Failure(kind: .model, detail: said) }
    if low.contains("interrupted") || low.contains("aborted") { return Failure(kind: .stopped, detail: said) }
    return Failure(kind: .other, detail: said)
  }

  /// what purrbot writes for a speaker in a group who ended without a word
  static let noAnswer = "(no answer)"
  /// purrbot's word for a no, and the beginning of one with a reason (`answer`)
  static let refused = "The human said no"
  /// What stands in the place of a result when a tool was not allowed to run: a no here or on purrbot's page, a request that waited too
  /// long or whose turn was stopped, a no in the terminal, a rule of Claude Code
  static func isRefusal(_ s: String) -> Bool {
    [refused, "No answer in 15 minutes", "The turn was stopped", "The user doesn't want to ", "Permission to use ", "Permission for this ", "Claude requested permissions to "].contains { s.hasPrefix($0) }
  }
  static func reason(_ s: String) -> String { let opening = "could not answer: "; return s.hasPrefix(opening) ? String(s.dropFirst(opening.count)) : s }
  /// The words a speaker of a group had written when a person stopped them. purrbot calls that a failure and puts them behind its own.
  static func soFar(_ s: String) -> String {
    let t = reason(s)
    if t == noAnswer || t == "the turn failed" { return "" }
    // the engine's own word for the Stop
    return t.count < 120 && failure(from: t).kind == .stopped ? "" : t
  }

  /// the newest line someone can read, for a list
  public static func last(_ messages: [Message]) -> LastLine? {
    guard let m = messages.last(where: { $0.author != .note }) else { return nil }
    if let f = m.failure { return LastLine(id: m.id, author: .oracle, name: m.name, text: oneLine(f.detail), failed: true) }
    // "You: [garden: Homekeeper] …" would be a lie: that was another oracle
    if m.author == .me {
      let (by, words) = hand(m.text), id = m.id + "·\(m.text.count)"
      switch by {
      case .oracle(let name, _), .guest(let name): return LastLine(id: id, author: .oracle, name: name, text: oneLine(plain(words)))
      case .pane(let name, let code): return LastLine(id: id, author: .oracle, name: name, text: code == 0 ? "OK" : "rc=\(code)")
      case .skill(let name): return LastLine(id: id, author: .me, text: "/" + name)
      case .person: if words != m.text { return LastLine(id: id, author: .me, text: oneLine(plain(words))) }
      }
    }
    return LastLine(id: m.id + "·\(m.text.count)", author: m.author, name: m.name, text: line(m))
  }
  /// a message in one line: its words, else its first file, else what it did last
  static func line(_ m: Message) -> String { oneLine(plain(m.text.isEmpty ? (m.files.first?.name ?? m.steps.last?.detail ?? "") : m.text)) }

  /// Markdown without its marks, for one line of a list
  public static func plain(_ s: String) -> String {
    // code and tables say nothing in one line: a list shows the words around them
    var t = s.replacingOccurrences(of: #"```[\s\S]*?(```|$)"#, with: " ", options: .regularExpression)
    t = t.replacingOccurrences(of: #"(?m)^\s*\|.*\|\s*$"#, with: "", options: .regularExpression)
    t = t.replacingOccurrences(of: #"!?\[([^\]]*)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
    t = t.replacingOccurrences(of: #"(?m)^\s{0,3}(#{1,6}|>|[-*+]|\d+\.)\s+"#, with: "", options: .regularExpression)
    t = t.replacingOccurrences(of: #"[*_`|]{1,3}"#, with: "", options: .regularExpression)
    return t.trimmingCharacters(in: .whitespacesAndNewlines)
  }
  public static func oneLine(_ s: String, _ max: Int = 160) -> String {
    // (a talk of hours has thousands of steps, and most of them are one plain line: nothing to look for there)
    var last = UInt8(32), plain = true
    for b in s.utf8 { if b >= 0x80 || b < 32 || (b == 32 && last == 32) { plain = false; break }; last = b }
    let t = (plain ? s : s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)).trimmingCharacters(in: .whitespaces)
    return t.utf8.count > max && t.count > max ? String(t.prefix(max - 1)) + "…" : t
  }

  /// one short line for a tool call: the command, the file, the search words
  public static func detail(_ tool: String, _ input: JSON?) -> String {
    let file = (input?["file_path"] ?? input?["notebook_path"] ?? input?["path"])?.string
    let said: String?
    switch tool {
    case "Bash": said = input?["command"]?.string
    case "Read", "Edit", "Write", "MultiEdit", "NotebookEdit": said = file.map { ($0 as NSString).lastPathComponent }
    case "Grep", "Glob": said = input?["pattern"]?.string
    case "WebFetch": said = input?["url"]?.string.flatMap { URL(string: $0)?.host() }
    case "WebSearch", "ToolSearch": said = input?["query"]?.string
    case "Task", "Agent": said = input?["description"]?.string
    case "Skill": said = input?["skill"]?.string
    case "AskUserQuestion": said = input?["questions"]?.array?.first?["question"]?.string
    default: said = file ?? input?["query"]?.string ?? input?["description"]?.string ?? input?["name"]?.string
    }
    return oneLine(bare(said ?? "", command: tool != "AskUserQuestion"), 120)
  }

  /// a tool that waits for a yes: its short line, all it was given, and whether the line already says it all
  public static func approval(_ id: String, _ tool: String, _ input: JSON?, at: Date) -> Ask {
    let line = detail(tool, input), parts = parts(tool, input)
    let given = tool == "Bash" ? (input?["command"]?.string ?? "") : (input?.line ?? ""), full = bare(given, command: tool == "Bash")
    // a command with a hidden character in it is looked at in full, however short it is
    let whole = tool == "Bash" && parts.count == 1 && !full.isEmpty && full == given && line == full.trimmingCharacters(in: .whitespacesAndNewlines) && line.count <= 80
    var ask = Ask(id: id, kind: .approval(tool: tool, detail: line, input: full, whole: whole), at: at, parts: parts)
    ask.request = id
    return ask
  }

  /// An oracle asks something itself (Claude Code's AskUserQuestion). purrbot knows only yes and no for that, and a yes would
  /// bring the oracle no answer. So it is shown as what it is, one question after the other, and what the person says goes
  /// back as the reason of a no: that the oracle reads. nil: another tool, or everything it asked has its answer.
  static func question(_ id: String, _ tool: String, _ input: JSON?, at: Date, after n: Int, own: (_ several: Bool) -> String) -> Ask? {
    guard tool == "AskUserQuestion", let all = input?["questions"]?.array, all.indices.contains(n), let text = all[n]["question"]?.string, !text.isEmpty else { return nil }
    var options = (all[n]["options"]?.array ?? []).enumerated().compactMap { i, o in (o["label"]?.string ?? o.string).map { AskOption(id: i + 1, label: bare($0), sub: o["description"]?.string.map { bare($0) }) } }
    options.append(AskOption(id: (options.last?.id ?? 0) + 1, label: own(all[n]["multiSelect"] == .bool(true)), takesText: true))
    var ask = Ask(id: n == 0 ? id : "\(id)·\(n)", kind: .menu(question: (all.count > 1 ? "\(n + 1)/\(all.count) · " : "") + bare(text), options: options), at: at)
    ask.request = id
    return ask
  }

  /// one question and what the person said to it, as the oracle reads it; all of them; and none
  static func reply(_ ask: Ask, _ n: Int, _ text: String?) -> String {
    guard case .menu(let question, let options) = ask.kind else { return text ?? "" }
    return "\(question)\nAnswer: \(text ?? options.first { $0.id == n }?.label ?? "")"
  }
  static func answers(_ said: [String]) -> String { "The person answered in the app. This is not a refusal: go on with the answer.\n\n" + said.joined(separator: "\n\n") }
  static let unanswered = "The person did not want to answer this question."
  static let restOpen = "The person left the other questions open."

  /// Characters that draw nothing, or that turn the line around, let a command look like another one. Where a person decides by
  /// reading they are written out: ⟨U+202E⟩. A command has no use for the odd spaces either: a shell takes them for a letter.
  /// (In other words they are common: Thai text has them where a line may break.)
  public static func bare(_ s: String, command: Bool = false) -> String {
    if s.utf8.allSatisfy({ (0x20..<0x7F).contains($0) || $0 == 0x9 || $0 == 0xA }) { return s }
    let all = Array(s.unicodeScalars)
    func hidden(_ i: Int) -> Bool {
      switch all[i].value {
      case 0x9, 0xA: return false
      case 0xD: return !(all.indices.contains(i + 1) && all[i + 1].value == 0xA)
      case 0...0x1F, 0x7F...0x9F, 0xAD, 0x61C, 0x180E, 0x200E, 0x200F, 0x2028...0x202E, 0x2060...0x206F, 0xFEFF, 0xFFF9...0xFFFB, 0xE0000...0xE007F: return true
      // it holds an emoji together
      case 0x200D: return command && !(i > 0 && (all[i - 1].value == 0xFE0F || (all[i - 1].value > 0xFF && all[i - 1].properties.isEmoji) || all[i - 1].properties.isEmojiModifier))
      case 0xA0, 0x34F, 0x115F, 0x1160, 0x1680, 0x17B4, 0x17B5, 0x2000...0x200A, 0x200B, 0x200C, 0x202F, 0x205F, 0x2800, 0x3000, 0x3164, 0xFFA0, 0xE0100...0xE01EF: return command
      default: return command && all[i].properties.generalCategory == .format
      }
    }
    guard all.indices.contains(where: hidden) else { return s }
    var out = String.UnicodeScalarView()
    for i in all.indices { if hidden(i) { out.append(contentsOf: "⟨U+\(String(format: "%04X", all[i].value))⟩".unicodeScalars) } else { out.append(all[i]) } }
    return String(out)
  }
  /// What a tool was given, by its own fields. Never by searching in the joined text: the words of a file may look like a
  /// field ("file_path: …"), and then a card would name the wrong file. What has no place of its own comes last.
  public static func parts(_ tool: String, _ input: JSON?) -> [AskPart] {
    var out: [AskPart] = []
    func add(_ kind: AskPart.Kind, _ text: String?, command: Bool = false) { if let text, !text.isEmpty { out.append(AskPart(id: out.count, kind: kind, text: bare(text, command: command || kind == .file))) } }
    guard case .object(var left)? = input else { add(.main, input?.line); return out }
    // what is there and empty stays behind, and is said at the end: an empty file is a change too
    func take(_ field: String) -> String? { guard let t = left[field]?.line, !t.isEmpty else { return nil }; left[field] = nil; return t }
    /// old words and new ones. That one of the two is empty shows by itself
    func change(_ from: inout [String: JSON]) {
      let old = from["old_string"]?.line ?? "", new = from["new_string"]?.line ?? ""
      guard !old.isEmpty || !new.isEmpty else { return }
      from["old_string"] = nil
      from["new_string"] = nil
      if new.isEmpty { add(.removed, old) } else { add(.before, old); add(.after, new) }
    }
    /// switches that are off, and off is how they always are. Any other field is shown, also one that is off or empty
    func rest(_ all: [String: JSON], _ usual: [String]) -> String { all.isEmpty ? "" : JSON.object(all.filter { !(usual.contains($0.key) && $0.value == .bool(false)) }).line }
    var usual: [String] = []
    switch tool {
    case "Bash":
      add(.main, take("command"), command: true)
      usual = ["run_in_background", "dangerouslyDisableSandbox"]
      // what it says about the command, and how long that may take, decide nothing
      _ = take("description")
      _ = take("timeout")
    case "Write": add(.file, take("file_path")); add(.content, take("content"))
    case "Edit": add(.file, take("file_path")); change(&left); usual = ["replace_all"]
    case "NotebookEdit": add(.file, take("notebook_path")); add(.content, take("new_source"))
    case "MultiEdit":
      add(.file, take("file_path"))
      if case .array(let edits)? = left["edits"] {
        left["edits"] = nil
        for case .object(var e) in edits {
          change(&e)
          add(.more, rest(e, ["replace_all"]))
        }
      }
    case "WebFetch": add(.main, take("url"), command: true)
    default: break
    }
    add(out.isEmpty ? .main : .more, rest(left, usual))
    return out
  }

  static func between(_ s: String, _ a: String, _ b: String) -> String? {
    guard let x = s.range(of: a), let y = s.range(of: b, range: x.upperBound..<s.endIndex) else { return nil }
    return s[x.upperBound..<y.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
  }
  static func strip(_ s: String, _ tag: String) -> String {
    s.contains("<\(tag)") ? s.replacingOccurrences(of: "<\(tag)[^>]*>[\\s\\S]*?</\(tag)>", with: "", options: .regularExpression) : s
  }
  public static func mediaType(_ name: String) -> String {
    switch (name as NSString).pathExtension.lowercased() {
    case "png": return "image/png"
    case "jpg", "jpeg": return "image/jpeg"
    case "gif": return "image/gif"
    case "webp": return "image/webp"
    case "heic": return "image/heic"
    case "pdf": return "application/pdf"
    case "md", "txt", "log", "csv", "json", "swift", "ts", "tsx", "js", "py", "sh", "toml", "yaml", "yml": return "text/plain"
    default: return "application/octet-stream"
    }
  }
}
