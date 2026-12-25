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
      case "user":
        let results = m.blocks.filter { $0.type == "tool_result" }
        if !results.isEmpty { turn.results(results) }
        guard let said = person(m) else { continue }
        close()
        out.append(said)
      default: continue
      }
    }
    close()
    return out
  }

  /// what a person typed, or nil for the transcript's own notes and tool results
  static func person(_ m: WireMessage) -> Message? {
    let id = m.uuid ?? UUID().uuidString
    let at = m.at.map { Date(timeIntervalSince1970: $0 / 1000) }
    var files: [Attachment] = m.blocks.filter { $0.type == "image" }.enumerated().map { i, b in
      Attachment(id: "\(id)-\(i)", name: "image", path: "", mediaType: "image/png", local: b.src.flatMap(URL.init(string:)))
    }
    var text = m.blocks.filter { $0.type == "text" }.compactMap(\.text).joined(separator: "\n\n")
    if let c = between(text, "<command-name>", "</command-name>") {
      text = [c, between(text, "<command-args>", "</command-args>") ?? ""].filter { !$0.isEmpty }.joined(separator: " ")
    }
    for tag in ["system-reminder", "local-command-stdout", "local-command-caveat", "task-notification", "command-message"] { text = strip(text, tag) }
    text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if text.hasPrefix("[Request interrupted by user") { return Message(id: id, author: .note, text: "stopped", at: at) }
    if text.hasPrefix("This session is being continued from a previous conversation") { return Message(id: id, author: .note, text: "summary", at: at) }
    if text.hasPrefix("<") && text.contains("</") { return nil }
    if let r = text.range(of: #"\n*\(attached: ([^)]+)\)$"#, options: .regularExpression) {
      let list = text[r].drop { $0 != ":" }.dropFirst().dropLast()
      for (i, p) in list.split(separator: ",").enumerated() {
        let path = p.trimmingCharacters(in: .whitespaces)
        files.append(Attachment(id: "\(id)-f\(i)", name: (path as NSString).lastPathComponent, path: path, mediaType: mediaType(path), local: URL(fileURLWithPath: path)))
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
    if text.isEmpty && files.isEmpty { return nil }
    var out = Message(id: id, author: .me, text: text, at: at)
    out.files = files
    return out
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

  /// the newest line someone can read, for a list
  public static func last(_ messages: [Message]) -> LastLine? {
    guard let m = messages.last(where: { $0.author != .note }) else { return nil }
    if let f = m.failure { return LastLine(id: m.id, author: .oracle, name: m.name, text: oneLine(f.detail), failed: true) }
    let words = m.text.isEmpty ? (m.files.first?.name ?? m.steps.last?.detail ?? "") : m.text
    return LastLine(id: m.id + "·\(m.text.count)", author: m.author, name: m.name, text: oneLine(plain(words)))
  }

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
    let t = s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    return t.count > max ? String(t.prefix(max - 1)) + "…" : t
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
    default: said = file ?? input?["query"]?.string ?? input?["description"]?.string ?? input?["name"]?.string
    }
    return oneLine(said ?? "", 120)
  }

  /// a tool that waits for a yes: its short line, all it was given, and whether the line already says it all
  public static func approval(_ id: String, _ tool: String, _ input: JSON?, at: Date) -> Ask {
    let line = detail(tool, input), parts = parts(tool, input)
    let full = tool == "Bash" ? (input?["command"]?.string ?? "") : (input?.line ?? "")
    let whole = tool == "Bash" && parts.count == 1 && !full.isEmpty && line == full.trimmingCharacters(in: .whitespacesAndNewlines) && line.count <= 80
    return Ask(id: id, kind: .approval(tool: tool, detail: line, input: full, whole: whole), at: at, parts: parts)
  }
  /// What a tool was given, by its own fields. Never by searching in the joined text: the words of a file may look like a
  /// field ("file_path: …"), and then a card would name the wrong file. What has no place of its own comes last.
  public static func parts(_ tool: String, _ input: JSON?) -> [AskPart] {
    var out: [AskPart] = []
    func add(_ kind: AskPart.Kind, _ text: String?) { if let text, !text.isEmpty { out.append(AskPart(id: out.count, kind: kind, text: text)) } }
    guard case .object(var left)? = input else { add(.main, input?.line); return out }
    func take(_ field: String) -> String? { left.removeValue(forKey: field)?.line }
    func change(_ old: String?, _ new: String?) { if new?.isEmpty == false { add(.before, old); add(.after, new) } else { add(.removed, old) } }
    switch tool {
    case "Bash":
      add(.main, take("command"))
      // what it says about the command, and how long that may take, decide nothing
      _ = take("description")
      _ = take("timeout")
    case "Write": add(.file, take("file_path")); add(.content, take("content"))
    case "Edit": add(.file, take("file_path")); change(take("old_string"), take("new_string"))
    case "NotebookEdit": add(.file, take("notebook_path")); add(.content, take("new_source"))
    case "MultiEdit":
      add(.file, take("file_path"))
      if case .array(let edits)? = left["edits"] {
        left["edits"] = nil
        for case .object(var e) in edits {
          change(e.removeValue(forKey: "old_string")?.line, e.removeValue(forKey: "new_string")?.line)
          add(.more, JSON.object(e.filter { $0.value != .bool(false) }).line)
        }
      }
    case "WebFetch": add(.main, take("url"))
    default: break
    }
    add(out.isEmpty ? .main : .more, JSON.object(left.filter { $0.value != .bool(false) && $0.value != .null }).line)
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
