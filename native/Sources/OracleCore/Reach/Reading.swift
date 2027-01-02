import Foundation

// What the accounts print, as the shapes of Wire.swift. Pure functions, no state.
enum Reading {
  private struct Agents: Decodable { var result: Rows? ; struct Rows: Decodable { var agents: [Agent] } }
  private struct Agent: Decodable { var pane_id: String; var name: String?; var agent: String?; var agent_status: String?; var cwd: String?; var terminal_title_stripped: String?; var agent_session: Ses?; struct Ses: Decodable { var kind: String?; var value: String? } }
  private struct Spaces: Decodable { var result: Rows?; struct Rows: Decodable { var workspaces: [Row] }; struct Row: Decodable { var workspace_id: String; var label: String? } }
  private struct Machines: Decodable { var target: String; var enabled: Bool?; var label: String?; var session: String? }

  static func machines(_ d: Data) -> [Account] {
    var seen: Set<String> = []
    return saved(d).map { Account($0.target) }.filter { !$0.isHere && $0.isSafe && seen.insert($0.target).inserted }
  }
  /// the list is JSON over many lines, and what follows it is not
  private static func saved(_ d: Data) -> [Machines] { ((try? JSONDecoder().decode([Machines].self, from: d.range(of: Data("\n@@ALSO\n".utf8)).map { d[..<$0.lowerBound] } ?? d)) ?? []).filter { $0.enabled != false } }
  /// one line of that list, in its order
  struct Listed: Equatable, Sendable { var target: String, session: String, name: String }
  static func listed(_ d: Data) -> [Listed] { saved(d).compactMap { m in let s = m.session ?? "default"; return Scripts.isWord(s) ? Listed(target: m.target, session: s, name: called(m.label ?? "") ?? s) : nil } }
  /// what it says of an account. own: the addresses that lead to this very one
  static func lines(_ all: [Listed], of a: Account, own: Set<Account>) -> [String: AccountState.Line]? {
    guard !all.isEmpty else { return nil }
    return Dictionary(all.enumerated().filter { _, m in let to = Account(m.target); return to == a || a.isHere && own.contains(to) }.map { ($1.session, AccountState.Line(at: $0, name: $1.name)) }, uniquingKeysWith: { x, _ in x })
  }
  /// Two herdr sessions that belong together under different names: agents of `far` on `target`, whose folder has `folder` in it, belong to
  /// `session` as well. herdr-peers keeps them in ~/.config/herdr/peers-also.tsv, and so ⌘J reaches the same agents here as in the terminal
  struct Also: Codable, Equatable, Sendable { var session: String; var target: String; var far: String; var folder: String }
  static func also(_ d: Data) -> [Also] {
    let all = saved(d)
    return String(decoding: d, as: UTF8.self).components(separatedBy: "@@ALSO\n").dropFirst().joined().split(separator: "\n").compactMap { l in
      let f = l.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
      guard f.count > 2, !l.hasPrefix("#"), !f[2].isEmpty, let m = all.first(where: { $0.label == f[1] }) else { return nil }
      return Also(session: f[0], target: m.target, far: m.session ?? "default", folder: f[2])
    }
  }
  /// who answered, and the bodies there
  /// a picture in ~/.config/oc-next/avatars of some account. at: when it was put there, seconds since epoch
  struct Own: Equatable, Sendable {
    var file: String, size: Int, at: Double
    /// not a picture but a name: what the oracle calls itself, out of "solis-oracle.name"
    var called: String?
    /// not a picture but a mission: "solis-oracle.json"
    var isMission: Bool { file.lowercased().hasSuffix(".json") }
    /// whose it is: "solis-oracle"
    var name: String { (file as NSString).deletingPathExtension.lowercased() }
  }
  /// a name somebody gave itself: one line, forty letters at most, nothing that turns or hides what stands beside it. nil: none
  static func called(_ s: String) -> String? {
    let n = String(String.UnicodeScalarView(s.unicodeScalars.filter { ![.control, .format, .privateUse, .surrogate, .lineSeparator, .paragraphSeparator].contains($0.properties.generalCategory) })).trimmingCharacters(in: .whitespacesAndNewlines)
    return n.contains(where: { $0.isLetter || $0.isNumber }) ? String(n.prefix(40)) : nil
  }
  static func look(_ d: Data, _ account: Account) -> (user: String, host: String, bodies: [Body], sessions: [String], pictures: [Own], folders: [String: String])? {
    var user = "", host = "", at = "", isFiles = false, sessions: [String] = [], pictures: [Own] = []
    var out: [Body] = [], files: [String: (Double, Double)] = [:], folders: [String: String] = [:], lies: [String: String] = [:]
    /// those of this herdr session of whom it does not say which conversation they have
    var mute: [String: (Agent, Int)] = [:]
    /// those whose own file says that their last turn is over
    var rests: Set<String> = []
    func takes(_ a: Agent, _ s: String, _ seat: Int) {
      let kind = AgentKind.of(a.agent ?? "")
      var b = Body(id: s, session: s, account: account, user: user, host: host, hsession: at, pane: a.pane_id, name: a.name, title: kind.title(a.terminal_title_stripped ?? "", in: a.cwd ?? ""), agent: kind.id, status: kind.status(a.agent_status ?? "unknown", a.terminal_title_stripped ?? ""), cwd: a.cwd ?? "")
      b.seat = seat
      out.append(b)
    }
    for line in String(decoding: d, as: UTF8.self).split(separator: "\n") {
      if line.hasPrefix("@@WHO ") { let w = line.split(separator: " "); if w.count > 2 { (user, host) = (String(w[1]), account.called ?? String(w[2]).lowercased()) }; continue }
      if line.hasPrefix("@@IN ") { at = String(line.dropFirst(5)); mute = [:]; if Scripts.isWord(at) { sessions.append(at) }; continue }
      if line == "@@FILES" { isFiles = true; continue }
      if line.hasPrefix("@@RESTS ") { rests.insert(String(line.dropFirst(8))); continue }
      if line.hasPrefix("@@TALKS ") { let w = line.split(separator: " ").map(String.init); if w.count == 3, Scripts.isSession(w[2]), let (a, seat) = mute[w[1]] { mute[w[1]] = nil; takes(a, w[2], seat) }; continue }
      if line.hasPrefix("@@SPACES ") {
        for w in (try? JSONDecoder().decode(Spaces.self, from: Data(line.dropFirst(9).utf8)))?.result?.workspaces ?? [] {
          let own = out.indices.filter { out[$0].hsession == at && out[$0].pane.hasPrefix(w.workspace_id + ":") }
          if own.count > 1, let n = called(w.label ?? "") { for i in own { out[i].room = n } }
        }
        continue
      }
      if line.hasPrefix("@@OWN ") {
        let w = line.split(separator: " ", maxSplits: 3).map(String.init)
        if w.count == 4, let size = Int(w[1]), let time = Double(w[2]), Scripts.isWord(w[3]) { pictures.append(Own(file: w[3], size: size, at: time)) }
        continue
      }
      if line.hasPrefix("@@CALLED ") {
        let w = line.split(separator: " ", maxSplits: 3).map(String.init)
        if w.count == 4, let time = Double(w[1]), Scripts.isWord(w[2]), let n = called(w[3]) { pictures.append(Own(file: w[2], size: 0, at: time, called: n)) }
        continue
      }
      if isFiles {
        // (behind them the folder of Claude Code in which it lies, or of omp the whole path)
        let w = line.split(separator: " ", maxSplits: 3).map(String.init)
        if w.count > 2, let size = Double(w[1]), let time = Double(w[2]) { files[w[0]] = (size, time * 1000); if w.count > 3 { if w[3].hasPrefix("/") { lies[w[0]] = w[3] } else { folders[w[0]] = w[3] } } }
      } else if let rows = try? JSONDecoder().decode(Agents.self, from: Data(line.utf8)).result?.agents, Scripts.isWord(at) {
        for (i, a) in rows.enumerated() where Scripts.isWord(a.pane_id) {
          // an agent without a conversation (a shell, another tool) has nothing to read here. (Of one that only herdr cannot name the next line may say it)
          if let s = session(a.agent_session?.value) { takes(a, s, i + 1) } else { mute[a.pane_id] = (a, i + 1) }
        }
      }
    }
    guard !user.isEmpty else { return nil }
    for i in out.indices { if let f = files[out[i].session] { (out[i].size, out[i].changed) = f }; out[i].file = lies[out[i].session]; if out[i].status == "working", rests.contains(out[i].session) { out[i].status = "idle" } }
    return (user, host, out, sessions, pictures, folders)
  }
  /// Claude Code and Codex are told by the id of their conversation, and omp by its file: ".../2027-01-02T09-53-14-622Z_01a2d5d1-517e-70b4-983d-3fc7f6333ad0.jsonl"
  private static func session(_ told: String?) -> String? {
    guard let told, !Scripts.isSession(told) else { return told }
    guard told.hasPrefix("/"), told.hasSuffix(".jsonl") else { return nil }
    let s = String(told.dropLast(6).suffix(36))
    return Scripts.isSession(s) ? s : nil
  }
  static func kind(_ d: Data) -> AccountState.Kind? {
    let s = String(decoding: d, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    if s.hasPrefix("chassis") {
      switch Int(s.dropFirst(7).trimmingCharacters(in: .whitespaces)) ?? 0 {
      case 8, 9, 10, 14, 30, 31, 32: return .laptop
      case 17, 22, 23, 25, 28, 29: return .server
      default: return .pc
      }
    }
    for (word, k) in [("MacBook", AccountState.Kind.laptop), ("mini", .mini), ("Studio", .studio), ("iMac", .imac), ("Mac Pro", .macpro)] where s.contains(word) { return k }
    return nil
  }
  /// One conversation open twice: each gets an id of its own, and says so. The order does not depend on who answered first
  static func apart(_ all: [Body]) -> [Body] {
    let many = Dictionary(grouping: all, by: \.session).filter { $0.value.count > 1 }
    guard !many.isEmpty else { return all }
    return all.map { b in
      guard let same = many[b.session] else { return b }
      var b = b
      b.isTwin = true
      let first = same.min { ($0.place, $0.pane) < ($1.place, $1.pane) }!
      if (b.place, b.pane) != (first.place, first.pane) { b.id = "\(b.session)@\(b.place)/\(b.pane)" }
      return b
    }
  }

  /// The end of a transcript. cut: there is more before it. old: the person's last words, from further up, when this part has none.
  /// nil: the same as at `had`
  /// more: only what came after `had`
  static func transcript(_ d: Data, had: String?) throws -> (messages: [WireMessage], etag: String?, cut: Bool, old: WireMessage?, more: Bool)? {
    var tag: String?, cut = false, isOld = false, more = false
    var out: [WireMessage] = [], old: WireMessage?
    for line in d.split(separator: 10) {
      if line.starts(with: Data("@@".utf8)) {
        let s = String(decoding: line, as: UTF8.self)
        if s == "@@NONE" { throw PurrError(status: 404, message: "no transcript") }
        if s.hasPrefix("@@AT ") { tag = String(s.dropFirst(5)); if tag == had { return nil } }
        if s == "@@OLD" { isOld = true }
        if s == "@@MORE" { more = true }
        if s == "@@CUT" { (cut, isOld) = (true, false) }
        continue
      }
      for m in messages(Data(line)) { if isOld { old = m.lean } else { out.append(m.lean) } }
    }
    guard tag != nil else { throw PurrError.noConnection }
    return (out, tag, cut, old, more)
  }
  /// the person's own words, and not another agent's or Claude Code's
  static func isPerson(_ m: WireMessage) -> Bool {
    guard m.role == "user", let p = Transcript.person(m), p.author == .me else { return false }
    return Transcript.hand(p.text).by == .person
  }
  /// what oracles are called and how they look, as `Scripts.looks` prints it
  struct Look: Codable, Equatable, Sendable { var id: String; var cwd: String?; var name: String?; var color: String?; var emoji: String?; var file: String?; var tag: String? }
  static func looks(_ d: Data) -> [Look] { d.split(separator: 10).compactMap { try? JSONDecoder().decode(Look.self, from: Data($0)) } }
  nonisolated(unsafe) private static let time: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f }()

  /// "2026-12-29T13:31:17.350Z", as both agents write it, in ms. nil: written in another way. (The formatter takes longer than all the rest of a line)
  static func ms(_ s: String) -> Double? {
    var s = s
    return s.withUTF8 { b -> Double? in
      guard b.count == 24, b[4] == 45, b[7] == 45, b[10] == 84, b[13] == 58, b[16] == 58, b[19] == 46, b[23] == 90 else { return nil }
      func n(_ i: Int, _ k: Int) -> Int? { var v = 0; for j in i..<(i + k) { guard (48...57).contains(b[j]) else { return nil }; v = v * 10 + Int(b[j] - 48) }; return v }
      guard let y = n(0, 4), let m = n(5, 2), let d = n(8, 2), let h = n(11, 2), let min = n(14, 2), let sec = n(17, 2), let f = n(20, 3), (1...12).contains(m), (1...31).contains(d), h < 24, min < 60, sec < 61 else { return nil }
      // days since 1970: a year begins in March here, so that the odd day is its last one
      let a = m > 2 ? y : y - 1, era = a / 400, of = a - era * 400, day = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1
      let days = era * 146_097 + of * 365 + of / 4 - of / 100 + day - 719_468
      return Double(((days * 24 + h) * 60 + min) * 60 + sec) * 1000 + Double(f)
    }
  }
  /// One line of what an agent writes down. Mostly that is one message. What omp writes of an answer that somebody stopped is two here: as far as it came, and that it was stopped
  static func messages(_ line: Data) -> [WireMessage] {
    guard let m = message(line) else { return [] }
    return m.role == "assistant" && m.isStopped ? (m.blocks.isEmpty ? [] : [m]) + [WireMessage(role: "user", uuid: m.uuid.map { $0 + "-stopped" }, at: m.at, blocks: [WireBlock(type: "text", text: "[Request interrupted by user]")])] : [m]
  }
  /// one line of Claude Code's JSONL, or of another's
  static func message(_ line: Data) -> WireMessage? {
    guard let o = try? JSONSerialization.jsonObject(with: line) as? [String: Any], o["isSidechain"] as? Bool != true, o["isMeta"] as? Bool != true else { return nil }
    let at = (o["timestamp"] as? String).flatMap { s in ms(s) ?? time.date(from: s).map { $0.timeIntervalSince1970 * 1000 } }, id = o["uuid"] as? String
    if let kind = o["type"] as? String, kind == "response_item" || kind == "event_msg", let p = o["payload"] as? [String: Any] { return codex(p, at) }
    // words typed while it worked: they never become a message of their own
    if let a = o["attachment"] as? [String: Any] {
      guard a["type"] as? String == "queued_command", a["commandMode"] as? String == "prompt", let p = a["prompt"] else { return nil }
      return WireMessage(role: "user", uuid: id, at: at, blocks: blocks(p))
    }
    if o["type"] as? String == "message", let m = o["message"] as? [String: Any] { return omp(m, o["id"] as? String, at) }
    guard let role = o["type"] as? String, role == "user" || role == "assistant", let m = o["message"] as? [String: Any], let c = m["content"] else { return nil }
    return WireMessage(role: role, uuid: id, model: m["model"] as? String, effort: o["effort"] as? String, at: at, blocks: blocks(c))
  }
  /// one line of Codex's, told the way Claude Code tells it: who said it, what it ran, and what came back
  private static func codex(_ p: [String: Any], _ at: Double?) -> WireMessage? {
    let kind = p["type"] as? String ?? "", call = p["call_id"] as? String, id = p["id"] as? String ?? "\(kind)-\(call ?? "\(at ?? 0)")"
    func words(_ c: Any?) -> String { c as? String ?? (c as? [[String: Any]])?.compactMap { $0["text"] as? String }.joined(separator: "\n") ?? "" }
    switch kind {
    case "message":
      guard let role = p["role"] as? String, role == "user" || role == "assistant" else { return nil }
      // what Codex itself puts before the person's words: the rules of the folder, where it runs, the marks round a picture
      func isNote(_ s: String) -> Bool { let s = s.trimmingCharacters(in: .whitespacesAndNewlines); return s.isEmpty || s.hasPrefix("# AGENTS.md instructions") || (s.hasPrefix("<") && s.hasSuffix(">")) }
      let all = (p["content"] as? [[String: Any]] ?? []).compactMap { b -> WireBlock? in
        if b["type"] as? String == "input_image" { return WireBlock(type: "image") }
        return (b["text"] as? String).flatMap { role == "user" && isNote($0) ? nil : WireBlock(type: "text", text: $0) }
      }
      return all.isEmpty ? nil : WireMessage(role: role, uuid: id, at: at, blocks: all)
    case "custom_tool_call", "function_call", "local_shell_call":
      let (name, input) = tool(p)
      return WireMessage(role: "assistant", uuid: id, at: at, blocks: [WireBlock(type: "tool_use", id: call ?? id, name: name, input: json(input))])
    case "custom_tool_call_output", "function_call_output":
      return WireMessage(role: "user", uuid: id, at: at, blocks: [WireBlock(type: "tool_result", text: words(p["output"]), toolUseId: call)])
    case "turn_aborted": return WireMessage(role: "user", uuid: id, at: at, blocks: [WireBlock(type: "text", text: "[Request interrupted by user]")])
    default: return nil
    }
  }
  /// One message of omp's. What it puts there itself (synthetic, or said by another agent) is not for reading
  private static func omp(_ m: [String: Any], _ id: String?, _ at: Double?) -> WireMessage? {
    let c = m["content"]
    switch m["role"] as? String {
    case "user":
      guard m["synthetic"] as? Bool != true, m["attribution"] as? String != "agent", let c else { return nil }
      return WireMessage(role: "user", uuid: id, at: at, blocks: blocks(c))
    case "assistant":
      // (why there was no answer: a limit, a login. Claude Code writes that down as a line of its own, too)
      if m["stopReason"] as? String == "error", let why = m["errorMessage"] as? String { return WireMessage(role: "assistant", uuid: id, model: "<synthetic>", at: at, blocks: [WireBlock(type: "text", text: why)]) }
      var out = WireMessage(role: "assistant", uuid: id, model: m["model"] as? String, at: at, blocks: (c as? [[String: Any]] ?? []).flatMap { b -> [WireBlock] in
        guard b["type"] as? String == "toolCall" else { return blocks([b]) }
        let (name, input) = ompTool(b["name"] as? String ?? "", b["arguments"] as? [String: Any] ?? [:])
        return [WireBlock(type: "tool_use", id: b["id"] as? String, name: name, input: json(input))]
      })
      out.isStopped = m["stopReason"] as? String == "aborted"
      return out.blocks.isEmpty && !out.isStopped ? nil : out
    case "toolResult":
      let all = c as? [[String: Any]] ?? []
      return WireMessage(role: "user", uuid: id, at: at, blocks: [WireBlock(type: "tool_result", text: all.compactMap { $0["text"] as? String }.joined(separator: "\n"), toolUseId: m["toolCallId"] as? String, isError: m["isError"] as? Bool)])
    default: return nil
    }
  }
  /// by the names that Claude Code has for the same. ("_i" is what omp says to the person while it runs)
  private static func ompTool(_ name: String, _ a: [String: Any]) -> (String, [String: Any]) {
    let file = a["path"] ?? (a["input"] as? String).flatMap { $0.firstMatch(of: /(?m)^(?:\[|@@:open |\*\*\* (?:Update|Add|Delete) File: )([^\]#\n]+)/).map { String($0.1) } } ?? ""
    switch name {
    case "bash": return ("Bash", ["command": a["command"] ?? "", "description": a["_i"] ?? ""])
    case "read": return ("Read", ["file_path": file])
    case "write": return ("Write", ["file_path": file, "content": a["content"] ?? ""])
    case "edit": return ("Edit", ["file_path": file, "old_string": a["old_string"] ?? "", "new_string": a["new_string"] ?? a["input"] ?? json(a["edits"] ?? "").line])
    case "grep": return ("Grep", a)
    case "glob", "find": return ("Glob", ["pattern": a["path"] ?? a["pattern"] ?? ""])
    case "web_search": return ("WebSearch", a)
    case "task": return ("Task", ["description": a["name"] ?? a["agent"] ?? "", "prompt": a["task"] ?? json(a["tasks"] ?? "").line])
    case "ask": return ("AskUserQuestion", asked(a))
    default: return (name, a.filter { $0.key != "_i" })
    }
  }
  /// A question as Claude Code writes it. Codex and omp have the same under nearly the same names; a later omp writes one form in HTML: its words without the marks
  private static func asked(_ a: [String: Any]) -> [String: Any] {
    if let form = a["html"] as? String { return ["questions": [["question": form.replacing(/<[^>]*>/, with: " ").replacing(/\s+/, with: " ").trimmingCharacters(in: .whitespaces)]]] }
    return ["questions": (a["questions"] as? [[String: Any]] ?? []).map { q in ["question": q["question"] ?? "", "header": q["header"] ?? q["id"] ?? "", "multiSelect": q["multi"] ?? q["multiSelect"] ?? false, "options": (q["options"] as? [Any] ?? []).map { o in o as? [String: Any] ?? ["label": o] }] as [String: Any] }]
  }
  /// by the names that Claude Code has for the same
  private static func tool(_ p: [String: Any]) -> (String, [String: Any]) {
    let name = p["name"] as? String ?? "shell", raw = p["arguments"] as? String ?? p["input"] as? String ?? "", action = p["action"] as? [String: Any]
    let args = action ?? (try? JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any]) ?? [:]
    func command(_ v: Any?) -> String? { v as? String ?? (v as? [String]).map { $0.count > 2 && ["-lc", "-c"].contains($0[1]) ? $0[2] : $0.joined(separator: " ") } }
    switch name {
    case "exec":
      // a few lines of a program that calls its tools: the command in it is what one wants to read
      if let m = raw.firstMatch(of: /cmd:\s*"((?:[^"\\]|\\.)*)"/), let s = try? JSONDecoder().decode(String.self, from: Data("\"\(m.1)\"".utf8)) { return ("Bash", ["command": s]) }
      return ("Bash", ["command": raw.split(separator: "\n").first { !$0.hasPrefix("//") }.map(String.init) ?? raw])
    case "shell", "shell_command", "exec_command": return ("Bash", ["command": command(args["command"] ?? args["cmd"]) ?? raw])
    case "apply_patch": return ("Edit", ["file_path": raw.firstMatch(of: /\*\*\* (?:Update|Add|Delete) File: ([^\n]+)/).map { String($0.1) } ?? "", "new_string": raw])
    case "view_image": return ("Read", ["file_path": args["path"] ?? ""])
    case "request_user_input": return ("AskUserQuestion", asked(args))
    case "spawn_agent": return ("Task", ["description": args["task_name"] ?? args["agent_type"] ?? "", "prompt": args["message"] ?? ""])
    default: return (name, args.isEmpty ? ["input": raw] : args)
    }
  }
  private static func blocks(_ c: Any) -> [WireBlock] {
    if let s = c as? String { return [WireBlock(type: "text", text: s)] }
    return (c as? [[String: Any]] ?? []).compactMap { b in
      switch b["type"] as? String {
      case "text": return WireBlock(type: "text", text: b["text"] as? String)
      case "thinking": return WireBlock(type: "thinking", text: b["thinking"] as? String)
      case "tool_use": return WireBlock(type: "tool_use", id: b["id"] as? String, name: b["name"] as? String, input: b["input"].map(json))
      case "tool_result":
        let said = b["content"] as? String ?? (b["content"] as? [[String: Any]])?.compactMap { $0["text"] as? String }.joined(separator: "\n")
        let shots = (b["content"] as? [[String: Any]] ?? []).filter { $0["type"] as? String == "image" }.compactMap(shot).map { WireImage(src: $0) }
        return WireBlock(type: "tool_result", text: said, toolUseId: b["tool_use_id"] as? String, isError: b["is_error"] as? Bool, images: shots.isEmpty ? nil : shots)
      case "image": return WireBlock(type: "image", src: shot(b))
      case "document": return WireBlock(type: "document")
      default: return nil
      }
    }
  }
  /// a picture's letters are left out on the way (Scripts.transcript): where they stand is told
  private static func shot(_ b: [String: Any]) -> String? {
    let s = b["source"] as? [String: Any], kind = (s?["media_type"] as? String)?.split(separator: "/").last.map(String.init) ?? "png"
    return (s?["shot"] as? String).map { "shot:\($0).\(kind == "jpeg" ? "jpg" : kind)" }
  }
  private static func json(_ v: Any) -> JSON {
    switch v {
    case let s as String: return .string(s)
    // JSONSerialization gives true and 1 as the same class
    case let n as NSNumber: return CFGetTypeID(n) == CFBooleanGetTypeID() ? .bool(n.boolValue) : .number(n.doubleValue)
    case let o as [String: Any]: return .object(o.mapValues(json))
    case let a as [Any]: return .array(a.map(json))
    default: return .null
    }
  }

  /// cursor: the number it stands at, one more than the last for the line under the boxes that sends them. sends: there is such a line. marks: by which lines, as they are drawn, one sees that
  /// this question stands there, where the cursor is, and what is ticked (Scripts.alone). hasNotes: words of one's own go into a field that Tab opens (Codex); notes: it is open, and that stands in it.
  /// isLeft: no choice has the cursor, for the keys go to the field under the question (omp, after an Esc), until an Up gives them back
  struct Menu { var wire: WireMenu; var cursor: Int; var sends = false; var marks: [String] = []; var notes: String?; var hasNotes = false; var isLeft = false }
  /// The last lines of what is asked, and the choices. (What counts down is another line every second)
  static func marks(_ asked: some Sequence<String>, _ rows: [String]) -> [String] {
    let still = asked.prefix { !$0.contains("⚠") }.map { $0.trimmingCharacters(in: .whitespaces) }.filter { l in !l.isEmpty && l.firstMatch(of: /\d:\d\d/) == nil && l.contains { $0.isLetter || $0.isNumber } }
    return still.suffix(12) + rows.map { $0.trimmingCharacters(in: .whitespaces) }
  }
  nonisolated(unsafe) private static let option = /^(\s*(?:(❯|›|>)\s*)?)(\d+)\.\s+(.+)$/, box = /^\[(.)\]\s+(.+)$/
  /// where a line begins, behind the cursor
  private static func start(_ l: String) -> Int { l.firstIndex { !$0.isWhitespace && !"❯›>".contains($0) }.map { l.distance(from: l.startIndex, to: $0) } ?? -1 }
  /// The menu a pane waits at, read off its screen. Wrong here is a wrong key in somebody's terminal, so the rules were read off real screens of Claude Code 2.1.358
  /// (scripts/real/screens), and what does not fit them is no menu. purrbot has the same ones (server/herdr/ask-menu.ts): a rule that changes here changes there
  static func menu(_ screen: String) -> Menu? {
    let plain = screen.replacingOccurrences(of: "\u{1B}\\[[0-9;?]*[A-Za-z]", with: "", options: .regularExpression)
    var lines = plain.components(separatedBy: "\n").map { $0.replacingOccurrences(of: #"\s+$"#, with: "", options: .regularExpression) }
    func isRule(_ l: String) -> Bool { l.range(of: #"^\s*[─━]{20,}"#, options: .regularExpression) != nil }
    // A chat that has a name has a line under its question, too, with that name in it: right under the keys that answer it, and nowhere else (2.1.358)
    if let end = lines.lastIndex(where: { !$0.isEmpty }), isRule(lines[end]), let keys = lines[..<end].lastIndex(where: { !$0.isEmpty }),
      lines[keys].range(of: #"\b(esc to cancel|enter to (confirm|continue|select))\b"#, options: [.regularExpression, .caseInsensitive]) != nil { lines.removeSubrange(end...) }
    let rule = lines.lastIndex(where: isRule)
    let block = lines[(rule.map { $0 + 1 } ?? 0)...].filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    // the question may have a line "1. …" of its own: the choices are those that hold the cursor
    for first in block.indices where block[first].firstMatch(of: option)?.3 == "1" {
      guard let c = choices(block, from: first) else { continue }
      let told = question(Array(block[..<first]), isReview: block[first].contains("Submit answers"))
      return Menu(wire: WireMenu(question: told.lines, options: c.options, left: told.left), cursor: c.cursor, sends: c.sends, marks: marks(block[..<first], c.drawn))
    }
    return plainMenu(Array(lines[(rule.map { $0 + 1 } ?? 0)...]))
  }
  /// (what Codex and omp ask is known by the keys under it in any case)
  static func showsQuestion(_ screen: String, _ f: AgentKind.Field) -> Bool { switch f { case .lines, .unknown: showsQuestion(screen); case .arrow, .corner: menu(screen, f) != nil } }
  /// for one that is said to rest: besides the choices the keys that answer them have to stand in the last lines
  static func showsQuestion(_ screen: String) -> Bool {
    let end = screen.replacingOccurrences(of: "\u{1B}\\[[0-9;?]*[A-Za-z]", with: "", options: .regularExpression).components(separatedBy: "\n").filter { !$0.allSatisfy(\.isWhitespace) }.suffix(4)
    return end.contains { $0.range(of: #"\b(esc to cancel|enter to (confirm|continue|select))\b"#, options: [.regularExpression, .caseInsensitive]) != nil } && menu(screen) != nil
  }
  /// A few of Claude Code's own questions have no numbers: may it trust this folder, may it run without asking. They end with the keys that answer them, and right over
  /// those stand a few lines that begin in one column, one of them behind the cursor. Anything else is no question: a list one can scroll in, or words that happen to look so
  private static func plainMenu(_ lines: [String]) -> Menu? {
    func isBlank(_ l: String) -> Bool { l.allSatisfy(\.isWhitespace) }
    guard let keys = lines.lastIndex(where: { !isBlank($0) }), lines[keys].range(of: #"^\s*enter to (confirm|continue|select)\b"#, options: [.regularExpression, .caseInsensitive]) != nil,
      let end = lines[..<keys].lastIndex(where: { !isBlank($0) }) else { return nil }
    let first = lines[..<end].lastIndex(where: isBlank).map { $0 + 1 } ?? 0
    var rows: [(label: String, sub: [String])] = [], cursor = 0, column = -1, drawn: [String] = []
    for l in lines[first...end] {
      let marked = l.prefixMatch(of: /\s*[❯›>]\s/) != nil, at = start(l), words = l.trimmingCharacters(in: CharacterSet(charactersIn: "❯›> \t"))
      if column < 0 { column = at }
      // (what is said about a choice stands further in; what stands further out belongs to something else)
      if at > column, !marked, !rows.isEmpty { rows[rows.count - 1].sub.append(words); continue }
      guard at == column, !"↑↓".contains(words.first ?? "↑") else { return nil }
      rows.append((words, [])); drawn.append(l)
      if marked { guard cursor == 0 else { return nil }; cursor = rows.count }
    }
    guard (2...9).contains(rows.count), cursor > 0 else { return nil }
    let told = question(lines[..<first].filter { !isBlank($0) }, isReview: false)
    guard !told.lines.isEmpty else { return nil }
    return Menu(wire: WireMenu(question: told.lines, options: rows.enumerated().map { i, r in WireAskOption(n: i + 1, label: r.label, sub: r.sub.isEmpty ? nil : r.sub.joined(separator: " "), text: nil, on: nil) }, left: told.left), cursor: cursor, marks: marks(lines[..<first], drawn))
  }
  /// The choices that begin at this line. nil: fewer than two, or no cursor among them, and then nobody can say which way to go
  private static func choices(_ block: [String], from first: Int) -> (options: [WireAskOption], cursor: Int, sends: Bool, drawn: [String])? {
    guard let column = block[first].firstMatch(of: option)?.1.count else { return nil }
    var rows: [(label: String, at: Int, tick: Substring?, words: String, sub: [String])] = [], cursor = 0, sends = false, drawn: [String] = []
    for i in first..<block.count {
      let l = block[i], marked = l.prefixMatch(of: /\s*[❯›>]/) != nil
      // every number stands in the same column (10 begins one to the left of 9): what is said about a choice may begin with "2. ", and stands further in
      if let m = l.firstMatch(of: option), m.1.count == column || m.1.count + m.3.count - 1 == column {
        guard Int(m.3) == rows.count + 1 else { break }
        let label = String(m.4), b = label.firstMatch(of: box)
        rows.append((label, l.count - label.count, b?.1, b.map { String($0.2) } ?? label, [])); drawn.append(l)
        if marked { cursor = rows.count }
        continue
      }
      // the keys under a menu stand left of its numbers; "esc to cancel" in the words of a choice is a word
      guard start(l) >= column, let last = rows.last else { break }
      // "Submit", or "Next" when more questions follow: where the boxes begin, under the last one. What belongs to a box stands further in
      if last.tick != nil, start(l) == last.at, (i + 1 < block.count ? start(block[i + 1]) : -1) < column {
        sends = true; drawn.append(l)
        if marked { cursor = rows.count + 1 }
        break
      }
      rows[rows.count - 1].sub.append(l.trimmingCharacters(in: .whitespaces))
    }
    guard rows.count > 1, cursor > 0 else { return nil }
    let several = sends && rows.allSatisfy { $0.tick != nil }
    let options = rows.enumerated().map { i, r in
      // the last box is always the one for words of one's own. It says nothing about itself: once words are typed they are its label, over as many lines as they take
      let own = several && i == rows.count - 1, sub = r.sub.joined(separator: " "), label = (several ? r.words : r.label) + (own && !sub.isEmpty ? " " + sub : "")
      return WireAskOption(n: i + 1, label: label, sub: own || sub.isEmpty ? nil : sub, text: own || label.lowercased().hasPrefix("type something") ? true : nil, on: several ? r.tick != " " : nil)
    }
    return (options, cursor, several, drawn)
  }
  /// what stands over the choices, without its frame and its clock. isReview: the answers are listed before they are sent
  private static func question(_ above: [String], isReview: Bool) -> (lines: [String], left: Int?) {
    let told = WireMenu.clock(above.map { $0.trimmingCharacters(in: .whitespaces) }) { above[$0].trimmingCharacters(in: .whitespaces).hasPrefix("│") }
    var lines = told.lines.map { $0.replacingOccurrences(of: #"^\s*│\s?"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty && !$0.allSatisfy { "─━╌┄┈═▔▁ ".contains($0) } }
    // Claude Code's own first line: the question's short name, which the question says again; or one name for each of several questions, with a
    // tick when it is answered. Those stand under the question here, and not at all when the answers are listed before they are sent.
    // (while it plans, the file of its plan is named over that)
    let at = lines.first?.hasPrefix("Planning: ") == true ? 1 : 0
    if lines.count > at + 1, lines[at].hasPrefix("Ask") {
      let head = lines[at], parts = head.dropFirst(3).components(separatedBy: "  ").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }, isMany = parts.count > 2 && parts.last == "Submit"
      if head.hasPrefix("Ask · ") || isMany { lines.removeFirst(at + 1) }
      if isMany, !isReview { lines.append(parts.dropLast().map { $0.hasSuffix("✔") ? "✓ " + $0.dropLast().trimmingCharacters(in: .whitespaces) : $0 }.joined(separator: " · ")) }
    }
    return (lines, told.left)
  }
  static func way(_ from: Int, _ to: Int) -> [String] { Array(repeating: to > from ? "Down" : "Up", count: abs(to - from)) }
  /// every box as it is wanted, but the one for words of one's own; and where the cursor stands then
  static func ticks(_ m: Menu, _ wanted: Set<Int>) -> (keys: [String], end: Int) {
    var at = m.cursor, out: [String] = []
    for o in m.wire.options where o.on != nil && o.text != true && o.on != wanted.contains(o.n) { out += way(at, o.n) + ["Space"]; at = o.n }
    return (out, at)
  }
  /// empties the line for words of one's own, wherever the cursor is in them: ctrl+u takes out one line as they are wrapped, and not all
  static func wipe(_ words: String) -> [String] { let n = 3 + words.count / 20; return Array(repeating: "ctrl+k", count: n) + Array(repeating: "ctrl+u", count: n) }
  /// for a check: a screen as it is read
  static func told(_ m: Menu?) -> String {
    guard let m else { return "MENU none" }
    let all = m.wire.options.map { o in "\(o.n)\(o.on.map { $0 ? "[x]" : "[ ]" } ?? "") \(o.label)\(o.text == true ? " (words)" : "")\(o.sub.map { " -- \($0)" } ?? "")" }
    return "MENU at \(m.isLeft ? "no choice" : "\(m.cursor)")\(m.sends ? " sends" : "")\(m.notes.map { " notes '\($0)'" } ?? "")\(m.wire.left.map { " left \($0)" } ?? "") ? \((m.wire.question ?? []).joined(separator: " / ")) ? " + all.joined(separator: " | ")
  }
  /// its last word is a question nobody has answered yet
  static func asks(_ all: [WireMessage]) -> Bool {
    guard let i = all.lastIndex(where: { $0.role == "assistant" }), let q = all[i].blocks.last(where: { $0.type == "tool_use" }), q.name == "AskUserQuestion" else { return false }
    return !all[i...].contains { $0.blocks.contains { $0.type == "tool_result" && $0.toolUseId == q.id } }
  }
}

extension JSON {
  /// no word of it longer than a step shows
  fileprivate var lean: JSON {
    switch self {
    case .string(let s): .string(s.cut(4000))
    case .array(let a): .array(a.map(\.lean))
    case .object(let o): .object(o.mapValues(\.lean))
    default: self
    }
  }
  fileprivate var weight: Int {
    switch self {
    case .string(let s): s.utf8.count + 16
    case .array(let a): a.reduce(16) { $0 + $1.weight }
    case .object(let o): o.reduce(16) { $0 + $1.key.utf8.count + $1.value.weight }
    default: 16
    }
  }
}
extension WireMessage {
  /// a step shows the first 4000 letters of what it was given and of what came of it (TurnFold): the rest is neither kept nor sent to a device
  var lean: WireMessage {
    var m = self
    for i in m.blocks.indices where m.blocks[i].type != "text" {
      m.blocks[i].text = m.blocks[i].text?.cut(4000)
      if let v = m.blocks[i].input { m.blocks[i].input = v.lean }
    }
    return m
  }
  /// how much of the memory it takes, about
  var weight: Int { blocks.reduce(200) { $0 + 200 + ($1.text?.utf8.count ?? 0) + ($1.input?.weight ?? 0) } }
}
