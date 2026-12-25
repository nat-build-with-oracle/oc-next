import Foundation
import OracleCore

/// the app's own sentences, the same in all three: states, steps, failures, times. Plain words, and what to do next.
@MainActor public enum Say {
  // ── time ──
  /// 0:42 · 12:05 · 1:02:07
  public static func clock(_ seconds: TimeInterval) -> String {
    let s = max(0, Int(seconds))
    return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
  }
  /// 29 วินาที · 3 นาที
  public static func took(_ seconds: TimeInterval) -> String {
    let s = max(1, Int(seconds.rounded()))
    if s < 60 { return L("\(s) วินาที", "\(s) s") }
    if s < 3600 { return L("\(s / 60) นาที", "\(s / 60) min") }
    return L("\(s / 3600) ชม. \(s / 60 % 60) นาที", "\(s / 3600) h \(s / 60 % 60) min")
  }
  private static func format(_ f: String, _ d: Date) -> String {
    let x = DateFormatter()
    x.calendar = Calendar(identifier: .gregorian)
    x.locale = Locale(identifier: Prefs.shared.lang == .th ? "th_TH" : "en_GB")
    x.dateFormat = f
    return x.string(from: d)
  }
  /// for a list: 14:05 today, "เมื่อวาน", the weekday this week, else 21 ธ.ค.
  public static func time(_ d: Date?) -> String {
    guard let d else { return "" }
    let cal = Calendar.current
    if cal.isDateInToday(d) { return format("HH:mm", d) }
    if cal.isDateInYesterday(d) { return L("เมื่อวาน", "Yesterday") }
    return Date.now.timeIntervalSince(d) < 6 * 86400 ? format("EEE", d) : format("d MMM", d)
  }
  /// for a line in a chat: วันนี้ 14:05 · เมื่อวาน 09:12 · 21 ธ.ค. 18:30
  public static func day(_ d: Date) -> String {
    let cal = Calendar.current
    let hour = format("HH:mm", d)
    if cal.isDateInToday(d) { return L("วันนี้ ", "Today ") + hour }
    if cal.isDateInYesterday(d) { return L("เมื่อวาน ", "Yesterday ") + hour }
    return format("d MMM", d) + " " + hour
  }
  /// a time a message gets above it: only when there is one and it is a new day or 15 minutes later than the one before
  public static func stamp(_ m: Message, after before: Message?) -> Date? {
    guard let at = m.at else { return nil }
    guard let last = before?.at else { return at }
    return !Calendar.current.isDate(at, inSameDayAs: last) || at.timeIntervalSince(last) > 900 ? at : nil
  }

  // ── what an oracle does ──
  public struct Tool { public var now: String; public var done: String; public var symbol: String }
  /// "กำลังรัน", "รัน" and an SF Symbol
  public static func tool(_ name: String?) -> Tool {
    switch name ?? "" {
    case "Bash": return Tool(now: L("กำลังรัน", "Running"), done: L("รัน", "Ran"), symbol: "terminal")
    case "Read": return Tool(now: L("กำลังอ่าน", "Reading"), done: L("อ่าน", "Read"), symbol: "doc.text")
    case "Edit", "MultiEdit", "NotebookEdit": return Tool(now: L("กำลังแก้", "Editing"), done: L("แก้", "Edited"), symbol: "pencil")
    case "Write": return Tool(now: L("กำลังเขียน", "Writing"), done: L("เขียน", "Wrote"), symbol: "square.and.pencil")
    case "Grep", "Glob", "ToolSearch": return Tool(now: L("กำลังค้น", "Searching"), done: L("ค้น", "Searched"), symbol: "magnifyingglass")
    case "WebFetch", "WebSearch": return Tool(now: L("กำลังดูเว็บ", "Browsing"), done: L("ดูเว็บ", "Browsed"), symbol: "globe")
    case "Task", "Agent", "Workflow": return Tool(now: L("กำลังให้ผู้ช่วยทำ", "A helper works on"), done: L("ให้ผู้ช่วยทำ", "Had a helper do"), symbol: "person.2")
    case "Skill": return Tool(now: L("กำลังใช้ทักษะ", "Using skill"), done: L("ใช้ทักษะ", "Used skill"), symbol: "sparkles")
    case let n where n.hasPrefix("mcp__"):
      let server = n.split(separator: "_", omittingEmptySubsequences: true).dropFirst().first.map(String.init) ?? "MCP"
      return Tool(now: L("กำลังใช้ \(server)", "Using \(server)"), done: L("ใช้ \(server)", "Used \(server)"), symbol: "puzzlepiece.extension")
    case let n: return Tool(now: L("กำลังใช้ \(n)", "Using \(n)"), done: L("ใช้ \(n)", "Used \(n)"), symbol: "wrench.and.screwdriver")
    }
  }
  /// "กำลังรัน bun test"
  public static func doing(_ d: Doing) -> String {
    switch d.kind {
    case .think: return L("กำลังคิด", "Thinking")
    case .write: return d.detail.map { L("\($0) กำลังตอบ", "\($0) is answering") } ?? L("กำลังตอบ", "Writing")
    case .tool: return [tool(d.tool).now, d.detail ?? ""].filter { !$0.isEmpty }.joined(separator: " ")
    }
  }
  /// one line of the opened steps: words and a symbol
  public static func step(_ s: Step) -> (text: String, symbol: String) {
    switch s.kind {
    case .think: return (L("คิด", "Thought"), "brain")
    case .say: return (Transcript.oneLine(Transcript.plain(s.text ?? "")), "text.bubble")
    case .tool:
      let t = tool(s.tool)
      return ([s.state == .running ? t.now : t.done, s.detail ?? ""].filter { !$0.isEmpty }.joined(separator: " "), t.symbol)
    }
  }
  /// the folded line over an answer: "ทำงาน 29 วินาที · 6 ขั้น" (the time only when it is known)
  public static func folded(_ m: Message) -> String {
    let n = m.steps.count
    let steps = L("\(n) ขั้น", n == 1 ? "1 step" : "\(n) steps")
    return m.took.map { L("ทำงาน \(took($0)) · \(steps)", "Worked \(took($0)) · \(steps)") } ?? L("ทำงาน \(steps)", steps)
  }
  public static func failedSteps(_ m: Message) -> String? {
    let n = m.steps.filter { $0.state == .failed }.count
    return n == 0 ? nil : L("\(n) ผิดพลาด", "\(n) failed")
  }

  // ── a row of the list ──
  public enum Tone: Sendable { case needs, failed, working, draft, plain }
  /// the second line of a row and what kind of line it is. The app colours the tone.
  public static func line(_ c: Chat) -> (text: String, tone: Tone) {
    if let a = c.asks.first { return (ask(a), .needs) }
    if c.state == .needsYou { return (L("รอคุณตอบ", "Waiting for you"), .needs) }
    if case .working(let d, _) = c.state { return (doing(d), .working) }
    if let d = c.draft { return (L("ร่าง: ", "Draft: ") + d, .draft) }
    if c.state == .failed || c.last?.failed == true { return (failure(Transcript.failure(from: c.last?.text ?? ""), c.name).title, .failed) }
    guard let l = c.last else { return (c.about ?? "", .plain) }
    let who = l.author == .me ? L("คุณ: ", "You: ") : l.name.map { "\($0): " } ?? ""
    return (who + l.text, .plain)
  }
  /// "ขอรัน git push origin main" · "ให้เลือก: เริ่มจากงานไหนก่อนดี"
  public static func ask(_ a: Ask) -> String {
    switch a.kind {
    case .approval(let tool, let detail, _, _): return [askVerb(tool), detail].filter { !$0.isEmpty }.joined(separator: " ")
    case .menu(let q, _): return L("ให้เลือก: ", "Pick one: ") + Transcript.oneLine(q, 80)
    }
  }
  /// the words over a part of a request; the command and the file need none
  public static func part(_ kind: AskPart.Kind) -> String? {
    switch kind {
    case .main, .file: return nil
    case .before: return L("เดิม", "Before")
    case .after: return L("แก้เป็น", "After")
    case .removed: return L("ลบออก", "Removed")
    case .content: return L("เนื้อหา", "Content")
    case .more: return L("และตั้งค่าไว้ว่า", "Also set")
    }
  }
  /// a file without the chat's folder, which the card names already; one outside of it with its whole path
  public static func path(_ p: String, in folder: String?) -> String {
    if let folder, !folder.isEmpty, p.hasPrefix(folder + "/") { return String(p.dropFirst(folder.count + 1)) }
    return (p as NSString).abbreviatingWithTildeInPath
  }
  /// "ขอรัน", "ขอแก้ไฟล์"
  public static func askVerb(_ tool: String) -> String {
    switch tool {
    case "Bash": return L("ขอรัน", "Wants to run")
    case "Edit", "MultiEdit", "NotebookEdit": return L("ขอแก้ไฟล์", "Wants to edit")
    case "Write": return L("ขอเขียนไฟล์", "Wants to write")
    case "Read": return L("ขออ่าน", "Wants to read")
    case "WebFetch", "WebSearch": return L("ขอเปิดเว็บ", "Wants to open")
    default: return L("ขอใช้ \(toolName(tool))", "Wants to use \(toolName(tool))")
    }
  }
  /// the title of an approval card: "Homekeeper ขอรันคำสั่งนี้"
  public static func askTitle(_ tool: String, _ name: String) -> String {
    switch tool {
    case "Bash": return L("\(name) ขอรันคำสั่งนี้", "\(name) wants to run this")
    case "Edit", "MultiEdit", "NotebookEdit", "Write": return L("\(name) ขอแก้ไฟล์นี้", "\(name) wants to change this file")
    default: return L("\(name) ขอใช้ \(toolName(tool))", "\(name) wants to use \(toolName(tool))")
    }
  }
  /// "mcp__shop__stock_low" reads "stock low (shop)"
  public static func toolName(_ tool: String) -> String {
    let p = tool.components(separatedBy: "__")
    guard p.count > 2, p[0] == "mcp" else { return tool }
    return p.dropFirst(2).joined(separator: " ").replacingOccurrences(of: "_", with: " ") + " (\(p[1]))"
  }
  public static func state(_ c: Chat) -> String {
    switch c.state {
    case .needsYou: return L("รอคุณตอบ", "Waiting for you")
    case .failed: return L("ตอบไม่ได้", "Could not answer")
    case .working(let d, _): return doing(d)
    case .awake: return L("ตื่นอยู่", "Awake")
    case .asleep: return L("หลับ พิมพ์เพื่อปลุก", "Asleep, type to wake")
    }
  }

  // ── when something did not work ──
  /// the line above the text field. What purrbot said itself is shown as it said it
  public static func problem(_ s: String) -> String {
    switch s {
    case "no connection": return L("ต่อ purrbot ไม่ติด กำลังลองใหม่ให้เอง", "No connection to purrbot. It keeps trying by itself.")
    case PurrError.unpaired: return L("purrbot ไม่รู้จักเครื่องนี้ สั่ง purrbot pair บนคอมที่มันทำงานอยู่ แล้วจับคู่ใหม่", "purrbot does not know this device. Run purrbot pair on its computer and pair again.")
    case "no folder": return L("ยังไม่รู้ว่า oracle นี้อยู่โฟลเดอร์ไหน", "The folder of this oracle is not known")
    case "not in a team": return L("มอบงานได้เฉพาะ oracle ที่อยู่ในทีม", "Only an oracle in a team can take a task")
    default: return s
    }
  }

  // ── when there is no answer ──
  public enum Fix: Sendable { case retry, model, none }
  public struct Trouble { public var title: String; public var why: String; public var fix: Fix; public var symbol: String }
  public static func failure(_ f: Failure, _ name: String) -> Trouble {
    switch f.kind {
    case .limit where f.isOver: return Trouble(title: L("ตอนนั้นโควตาหมด", "The usage limit was reached then"), why: L("ใช้ได้อีกครั้งแล้ว ส่งใหม่ได้เลย", "It is open again. Send once more."), fix: .retry, symbol: "hourglass")
    case .limit:
      let when = f.resetDate.map { L("ใช้ได้อีกครั้ง \(day($0))", "Opens again \(day($0))") } ?? f.resets.map { L("ใช้ได้อีกครั้ง \($0)", "Opens again \($0)") } ?? L("ลองใหม่ภายหลัง", "Try again later")
      return Trouble(title: L("โควตาหมดแล้ว", "Usage limit reached"), why: L("\(when) ข้อความของคุณยังไม่ได้เริ่มทำ", "\(when). Your message has not been started."), fix: .model, symbol: "hourglass")
    case .login: return Trouble(title: L("ต้องล็อกอินใหม่", "Needs a new login"), why: L("เปิดเทอร์มินัลแล้วพิมพ์ claude /login จากนั้นส่งอีกครั้ง", "Open a terminal, run claude /login, then send again."), fix: .retry, symbol: "person.badge.key")
    case .model: return Trouble(title: L("ใช้โมเดลนี้ไม่ได้", "This model is not available"), why: L("เลือกโมเดลอื่นแล้วส่งอีกครั้ง", "Pick another model and send again."), fix: .model, symbol: "cpu")
    case .stopped: return Trouble(title: L("คุณหยุดไว้", "You stopped this"), why: L("ส่งข้อความใหม่เพื่อทำต่อ", "Send a message to go on."), fix: .retry, symbol: "stop.circle")
    case .offline: return Trouble(title: L("ต่อไม่ติด", "No connection"), why: L("กำลังต่อใหม่ให้เอง", "Reconnecting by itself."), fix: .retry, symbol: "wifi.slash")
    case .other: return Trouble(title: L("ตอบไม่สำเร็จ", "No answer"), why: Transcript.oneLine(f.detail.isEmpty ? L("ไม่มีรายละเอียด", "No details") : f.detail, 160), fix: .retry, symbol: "exclamationmark.triangle")
    }
  }
  /// a line in a chat that nobody said
  public static func note(_ m: Message) -> String {
    switch m.text {
    case "stopped": return L("คุณหยุดคำตอบนี้", "You stopped this answer")
    case "no answer": return m.name.map { L("\($0) ไม่ได้ตอบ", "\($0) did not answer") } ?? L("ไม่ได้ตอบ", "No answer")
    case "summary": return L("ย่อบทสนทนาก่อนหน้านี้แล้ว คุยต่อได้เลย", "The older part was summarised. Carry on.")
    default: return m.text
    }
  }

  // ── the text field ──
  /// what the empty field says
  public static func placeholder(_ c: Chat, busy: Bool) -> String {
    if !c.asks.isEmpty { return L("ตอบด้านบนก่อน หรือพิมพ์รอไว้", "Answer above first, or type ahead") }
    if busy { return L("พิมพ์ต่อได้เลย จะส่งให้เมื่อว่าง", "Keep typing, it goes out when ready") }
    if c.kind == .group { return L("พิมพ์ถึงทุกคน หรือ @ชื่อ", "Message everyone, or @name") }
    if c.kind == .topic, c.name.isEmpty { return L("พิมพ์ข้อความแรกของเรื่องนี้", "Write the first message of this topic") }
    return c.state == .asleep ? L("พิมพ์เพื่อปลุก \(name(c))", "Type to wake \(name(c))") : L("พิมพ์ถึง \(name(c))", "Message \(name(c))")
  }

  // ── small things ──
  /// the agents that run now and are nobody's chat yet
  public static var runningHere: String {
    #if os(macOS)
    L("กำลังรันบนเครื่องนี้", "Running on this Mac")
    #else
    L("กำลังรันบนคอมของคุณ", "Running on your computer")
    #endif
  }
  public static func starters(_ c: Chat) -> [String] {
    c.kind == .group ? [L("ทุกคนทำอะไรอยู่บ้าง", "What is everyone doing?"), L("ช่วยกันคิดเรื่องนี้หน่อย", "Help me think about this")]
      : [L("ตอนนี้ทำอะไรค้างอยู่บ้าง", "What are you in the middle of?"), L("สรุปงานล่าสุดให้หน่อย", "Summarise your latest work"), L("ช่วยอะไรได้บ้าง", "What can you help with?")]
  }
  /// a topic that has no name yet
  public static func name(_ c: Chat) -> String { c.name.isEmpty ? L("เรื่องใหม่", "New topic") : c.name }
  /// "claude-opus-5-6" as people say it
  public static func model(_ id: String?) -> String {
    guard let id else { return L("ค่าเริ่มต้น", "Default") }
    let p = id.replacingOccurrences(of: "claude-", with: "").split(separator: "-").map(String.init)
    guard let n = p.first else { return id }
    let v = p.dropFirst().prefix { Int($0) != nil && $0.count < 4 }.joined(separator: ".")
    return (n.prefix(1).uppercased() + n.dropFirst()) + (v.isEmpty ? "" : " " + v)
  }
  public static func thousands(_ n: Int?) -> String { n.map { $0 >= 1_000_000 ? String(format: "%.1fM", Double($0) / 1_000_000) : "\($0 / 1000)K" } ?? "" }
  public static func job(_ s: Job.State) -> String {
    switch s { case .todo: return L("รอทำ", "To do"); case .doing: return L("กำลังทำ", "Doing"); case .done: return L("เสร็จ", "Done"); case .failed: return L("ไม่สำเร็จ", "Failed") }
  }
}

extension Failure {
  /// a limit whose day has passed: it is open again
  public var isOver: Bool { kind == .limit && (time.map { $0.date < .now } ?? false) }
  /// when a limit opens again; nil when that is not known or has passed
  public var resetDate: Date? { time.flatMap { $0.date > .now ? $0.date : nil } }
  /// "Dec 28 at 2am", "2:30pm" as a date
  private var time: (date: Date, dated: Bool)? {
    guard let r = resets?.replacingOccurrences(of: " at ", with: " ") else { return nil }
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    for (pattern, dated) in [("MMM d h:mma", true), ("MMM d ha", true), ("MMM d", true), ("h:mma", false), ("ha", false)] {
      f.dateFormat = pattern
      guard let d = f.date(from: r) else { continue }
      let cal = Calendar(identifier: .gregorian)
      var c = cal.dateComponents([.month, .day, .hour, .minute], from: d)
      let today = cal.dateComponents([.year, .month, .day], from: .now)
      c.year = today.year
      if !dated { c.month = today.month; c.day = today.day }
      guard let out = cal.date(from: c) else { return nil }
      if !dated { return (out > .now ? out : cal.date(byAdding: .day, value: 1, to: out) ?? out, false) }
      // a day long ago is next year's ("Jan 2" read in December); a few weeks ago is over
      return (out.timeIntervalSinceNow < -180 * 86400 ? cal.date(byAdding: .year, value: 1, to: out) ?? out : out, true)
    }
    return nil
  }
}
