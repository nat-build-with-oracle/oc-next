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
  /// เพิ่งขอ · รอมา 3 นาที: in whole minutes, for words that are written anew once a minute (`.periodic(from: ask.at, by: 60)`)
  public static func waits(_ since: Date, _ now: Date) -> String {
    let s = now.timeIntervalSince(since)
    return s < 60 ? L("เพิ่งขอ", "just now") : L("รอมา \(took(s))", "waiting \(took(s))")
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
    // a chat in which nothing was said yet has no time
    if let d, d.timeIntervalSince1970 <= 0 { return "" }
    guard let d else { return "" }
    let cal = Calendar.current
    // shortly after midnight the evening before is still told by its hour
    if cal.isDateInToday(d) || (0..<6 * 3600).contains(Date.now.timeIntervalSince(d)) { return format("HH:mm", d) }
    if cal.isDateInYesterday(d) { return L("เมื่อวาน", "Yesterday") }
    return Date.now.timeIntervalSince(d) < 6 * 86400 ? format("EEE", d) : format("d MMM", d)
  }
  /// for a line in a chat: วันนี้ 14:05 · เมื่อวาน 09:12 · 21 ธ.ค. 18:30
  public static func hour(_ d: Date) -> String { format("HH:mm", d) }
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
    case "AskUserQuestion": return Tool(now: L("กำลังถามคุณ", "Asking you"), done: L("ถามคุณ", "Asked you"), symbol: "questionmark.bubble")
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
  /// "Editing Fence.swift · 2/5"
  public static func glance(_ g: Glance) -> String { [doing(g.doing), g.of.map { "\(g.done ?? 0)/\($0)" }].compactMap { $0 }.joined(separator: " · ") }
  /// one line of the opened steps: words and a symbol
  public static func step(_ s: Step) -> (text: String, symbol: String) {
    switch s.kind {
    case .think: return (L("คิด", "Thought"), "brain")
    case .say: return (Transcript.oneLine(Transcript.plain(s.text ?? "")), "text.bubble")
    case .tool:
      if s.state == .denied { return (L("ไม่อนุญาต: ", "Not allowed: ") + wanted(s), "hand.raised") }
      let t = tool(s.tool)
      return ([s.state == .running ? t.now : t.done, s.detail ?? ""].filter { !$0.isEmpty }.joined(separator: " "), t.symbol)
    }
  }
  /// the heading over what came back from a step; `result` is the look's own word for it
  public static func outcome(_ s: Step, _ result: String) -> String {
    switch s.state { case .failed: L("ผิดพลาด", "Error"); case .denied: L("oracle ได้คำตอบว่า", "What the oracle was told"); default: result }
  }
  /// what it asked to do, without a word that says it was done
  private static func wanted(_ s: Step) -> String {
    let tool = s.tool ?? "", name = tool.hasPrefix("mcp__") ? tool.components(separatedBy: "__").dropFirst().joined(separator: " ") : tool
    return [name == "Bash" && s.detail != nil ? "" : name, s.detail ?? ""].filter { !$0.isEmpty }.joined(separator: " ")
  }
  /// the folded line over an answer: "ทำงาน 29 วินาที · 6 ขั้น" (the time only when it is known). What was not allowed is no fault, so it
  /// stands here and not under `failedSteps`
  public static func folded(_ m: Message) -> String {
    let n = m.steps.count, no = m.steps.filter { $0.state == .denied }.count
    let steps = L("\(n) ขั้น", n == 1 ? "1 step" : "\(n) steps") + (no == 0 ? "" : L(" · ไม่อนุญาต \(no)", " · \(no) not allowed"))
    return m.took.map { L("ทำงาน \(took($0)) · \(steps)", "Worked \(took($0)) · \(steps)") } ?? L("ทำงาน \(steps)", steps)
  }
  /// the row "who does it" of a new task while nobody is picked, and the line under it
  public static var noWorker: String { L("เลือกว่าให้ใครทำ", "Choose who does it") }
  public static var whoCan: String { L("รับงานได้เฉพาะ oracle ที่อยู่ในทีม", "Only oracles in a team can take a task") }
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
    return (who + (l.author == .me && l.text == "image" ? L("รูป", "Picture") : l.text), .plain)
  }
  /// "ขอรัน git push origin main" · "ให้เลือก: เริ่มจากงานไหนก่อนดี"
  public static func ask(_ a: Ask) -> String {
    switch a.kind {
    case .approval(let tool, let detail, _, _): return by(a) + [askVerb(tool), detail].filter { !$0.isEmpty }.joined(separator: " ")
    case .menu(let q, _): return by(a) + L("ให้เลือก: ", a.boxes.isEmpty ? "Pick one: " : "Pick: ") + Transcript.oneLine(q, 80)
    }
  }
  /// "Pulse: " for one of a group, "งาน สรุปบิล: " for a task; nothing when it is the chat itself that asks
  static func by(_ a: Ask) -> String { a.from.map { "\($0): " } ?? a.job.map { L("งาน \(Transcript.oneLine($0, 40)): ", "Task \(Transcript.oneLine($0, 40)): ") } ?? "" }
  /// who asks, for the title of a card: the chat itself, the one of a group, or an oracle at work on a task
  public static func asker(_ a: Ask, _ c: Chat, called: String? = nil) -> String { (a.from ?? called ?? speaker(c)) + (a.job.map { L(" (งาน \(Transcript.oneLine($0, 40)))", " (task \(Transcript.oneLine($0, 40)))") } ?? "") }
  /// The button for "and do not ask again". purrbot remembers the tool by its name and nothing else: a yes to one command is
  /// from then on a yes to every command. So the words say what is let through, and never only "allow this for the chat".
  public static func always(_ a: Ask, short: Bool = false) -> String {
    guard case .approval(let tool, _, _, _) = a.kind else { return "" }
    let here = a.job != nil ? L("ในงานนี้", "in this task") : a.from != nil ? L("ในกลุ่มนี้", "in this group") : L("ในแชทนี้", "in this chat")
    switch tool {
    case "Bash": return short ? L("อนุญาตทุกคำสั่ง", "Allow all commands") : L("อนุญาตทุกคำสั่ง\(here)", "Allow every command \(here)")
    case "Edit", "MultiEdit", "NotebookEdit": return short ? L("ให้แก้ไฟล์ทุกครั้ง", "Allow all edits") : L("ให้แก้ไฟล์ได้ทุกครั้ง\(here)", "Allow every edit \(here)")
    case "Write": return short ? L("ให้เขียนไฟล์ทุกครั้ง", "Allow all writes") : L("ให้เขียนไฟล์ได้ทุกครั้ง\(here)", "Allow every file it writes \(here)")
    default: return short ? L("อนุญาตทุกครั้ง", "Allow every time") : L("ให้ใช้ \(toolName(tool)) ได้ทุกครั้ง\(here)", "Allow \(toolName(tool)) every time \(here)")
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
  /// "silent for 2 min": an account that answered a while ago and does not now. nil: it answers
  public static func quiet(_ a: AccountState) -> String? { a.quiet.map { s in s < 60 ? L("เงียบมา \(Int(s)) วินาที", "silent for \(Int(s)) s") : L("เงียบมา \(Int(s / 60)) นาที", "silent for \(Int(s / 60)) min") } }
  /// why a computer does not answer: what ssh says of it, in words for a person
  public static func silence(_ why: String) -> String {
    func has(_ all: String...) -> Bool { all.contains { why.localizedCaseInsensitiveContains($0) } }
    if has("refused by peer", "banner exchange", "no answer", "kex_exchange", "connection reset", "closed by remote") { return L("เครื่องเปิดอยู่ แต่ยุ่งจนไม่ทันตอบ กำลังลองใหม่ให้เอง", "It is on, but too busy to answer. It is asked again by itself.") }
    if has("permission denied", "host key", "too many authentication") { return L("เครื่องไม่ยอมให้เข้า ดูกุญแจ ssh ของมัน", "It does not let this Mac in: look at its ssh key.") }
    if has("timed out", "no route", "host is down", "could not resolve", "connection refused", "network is unreachable") { return L("ต่อไม่ถึงเครื่อง อาจปิดอยู่ หรือ Tailscale บนเครื่องนั้นปิดอยู่", "It cannot be reached: it may be off, or its Tailscale is off.") }
    if has("herdr is not installed") { return L("เครื่องนี้ยังไม่มี herdr จึงยังไม่เห็น AI ที่นั่น", "It has no herdr yet, so its agents cannot be seen.") }
    return why
  }
  /// what one has to know who begins with it. nil: nothing
  public static func about(_ w: AgentKind.Way) -> String? {
    let all = w.traits.map { t in switch t {
    case .alone: L("\(w.name) รัน \(w.kind.name) และเปิดได้ทีละตัวต่อหนึ่งโฟลเดอร์", "\(w.name) runs \(w.kind.name), and lets only one run in a folder.")
    case .asksNothing: L("\(w.name) รันคำสั่งเองโดยไม่ถามก่อน เว้นแต่ตั้งไว้ให้ถาม", "\(w.name) runs commands without asking first, unless it was set up to ask.")
    } }
    return all.isEmpty ? nil : all.joined(separator: " ")
  }
  /// what one of its kind cannot do, and why, where there is a reason
  public static func cannot(_ k: AgentKind, _ it: AgentKind.Can) -> String {
    let n = k.name
    return switch it {
    case .sleeps: L("ยังให้ \(n) หลับจากแอปนี้ไม่ได้", "\(n) cannot be let sleep from here.")
    case .minds: L("โมเดลของ \(n) เปลี่ยนได้ที่เทอร์มินัลของมันเท่านั้น", "The model of \(n) is changed in its terminal only.")
    case .tokens: L("\(n) ล็อกอินครั้งเดียวทั้งบัญชี ตั้ง token แยกให้ตัวเดียวไม่ได้", "\(n) signs in once for the whole account: one alone cannot have a token of its own.")
    case .weighs: L("ยังไม่เห็นว่า \(n) กินแรงเครื่องเท่าไร", "What \(n) weighs is not seen yet.")
    case .serves: L("ยังไม่เห็นเซิร์ฟเวอร์ที่ \(n) เปิดทิ้งไว้", "Servers that \(n) leaves behind are not seen yet.")
    case .shares: L("ยังแชร์แชทของ \(n) ให้เพื่อนไม่ได้", "A chat of \(n) cannot be shared with a friend yet.")
    case .sprouts: L("ยังแตกตัวใหม่จาก \(n) ไปทำงานแยกใน worktree ไม่ได้", "Nobody new can be cut from \(n) in a worktree yet.")
    case .mail: L("ข้อความจากบอตยังส่งต่อให้ \(n) ไม่ได้", "What people write to a bot cannot be handed to \(n) yet.")
    case .pictures: L("รูปไปถึง \(n) เป็นที่อยู่ของไฟล์ มันต้องเปิดเอง", "A picture reaches \(n) as the path of a file, and it has to open that itself.")
    case .hides: L("\(n) ยังทำแบบนี้จากแอปนี้ไม่ได้", "\(n) cannot do this from here.")
    }
  }
  /// what it can do, for its card. nil: nothing that a person would look for
  public static func can(_ it: AgentKind.Can) -> String? {
    switch it {
    case .sleeps: L("หลับได้ และตื่นในบทสนทนาเดิม", "It sleeps, and wakes in the same conversation")
    case .minds: L("เปลี่ยนโมเดลและระดับการคิดของตัวเดียวได้", "Its model, and how hard it thinks, can be changed for it alone")
    case .tokens: L("ใช้ token ของตัวเองได้", "It can have a token of its own")
    case .weighs: L("เห็นว่ามันกินแรงเครื่องเท่าไร", "One sees what it weighs")
    case .serves: L("เห็นเซิร์ฟเวอร์ที่มันเปิดทิ้งไว้", "One sees the servers that it leaves behind")
    case .shares: L("แชร์แชทให้เพื่อนด้วยลิงก์ได้", "Its chat can be shared with a friend by a link")
    case .sprouts: L("แตกตัวใหม่ไปทำงานแยกใน worktree ได้", "Somebody new can be cut from it, in a worktree")
    case .mail: L("รับข้อความที่คนเขียนถึงบอตของมันได้", "What people write to its bot can be handed to it")
    case .pictures: L("รูปที่ส่งไปถึงมันเป็นรูป", "A picture arrives as a picture")
    case .hides: nil
    }
  }
  public static func asksForTrust(_ k: AgentKind) -> String { L("\(k.name) ถามว่าเชื่อถือไฟล์ในโฟลเดอร์นี้ไหม", "\(k.name) asks whether it may trust the files in this folder") }
  public static func problem(_ s: String) -> String {
    switch s {
    // Oracle One: the line to one of many computers broke, or to the Mac that goes there. Nobody knows whether the words arrived
    case "no connection" where Boot.shared?.reach != nil: return L("ต่อเครื่องนั้นไม่ติด ข้อความอาจไปไม่ถึง ดูในแชทก่อนส่งซ้ำ", "No connection to that computer. The message may not have arrived: look before you send it again.")
    case PurrError.unpaired where Boot.shared?.reach != nil: return L("Mac ไม่รู้จักเครื่องนี้แล้ว สแกน QR ใหม่จาก Oracle One บน Mac", "The Mac does not know this device any more. Scan the code of Oracle One on the Mac again.")
    case "it is not there any more": return L("แชทนี้ไม่อยู่แล้ว", "This chat is not there any more.")
    case "it is not in that pane any more": return L("pane นี้เปลี่ยนไปเป็นเซสชันอื่นแล้ว ยังไม่ได้ส่งอะไร", "Another session runs in that pane by now. Nothing was sent.")
    case PurrError.notWhole: return L("ไฟล์ไปไม่ถึงเครื่องนั้น ยังไม่ได้ส่งอะไร ลองส่งอีกครั้ง", "The file did not get to that computer, and nothing was sent. Try it again.")
    case PurrError.noPicture: return L("Claude Code ไม่ได้รับรูป ข้อความอาจค้างอยู่ในช่องพิมพ์ของเทอร์มินัล ดูหน้าจอก่อนส่งซ้ำ", "Claude Code did not take the picture. Your words may still stand in the terminal's field: look at its screen before you send them again.")
    case PurrError.asks: return L("มันกำลังถามคุณอยู่ ตอบคำถามก่อน แล้วค่อยส่ง", "It is asking you something. Answer that first, then send this.")
    case PurrError.halfWritten: return L("มีข้อความพิมพ์ค้างอยู่ในเทอร์มินัลของมัน และพักไว้ก่อนไม่ได้ ยังไม่ได้ส่งอะไร ส่งหรือลบข้อความที่ค้างก่อน", "Half-written words stand in its terminal, and they cannot be put aside. Nothing was sent: send or clear those first.")
    case PurrError.noField: return L("เทอร์มินัลของมันเปิดรายการหรือหน้าต่างอื่นอยู่ ไม่มีช่องให้พิมพ์ ยังไม่ได้ส่งอะไร ปิดหน้านั้นก่อน", "Its terminal shows a list or a dialog instead of its text field. Nothing was sent: close that first.")
    case PurrError.sleeps: return L("มันหลับอยู่ ปลุกก่อน แล้วค่อยส่งรูปหรือไฟล์", "It sleeps. Wake it first, then send a picture or a file.")
    case "it sleeps": return L("มันหลับอยู่", "It sleeps.")
    case PurrError.trust: return L("มันถามก่อนว่าเชื่อถือโฟลเดอร์นี้ไหม กดปลุกเพื่อตอบ", "It asks first whether it may trust its folder. Press Wake to answer.")
    case "somebody else has taken it up": return L("มีโปรเซสอื่นเปิดบทสนทนานี้ไปแล้ว ไม่ได้เปลี่ยนอะไร", "Another process has taken up this conversation. Nothing was changed.")
    case "its conversation is not there any more": return L("ไฟล์บทสนทนานี้ไม่อยู่บนเครื่องนั้นแล้ว", "Its conversation is not on that computer any more.")
    case "its herdr session does not run": return L("herdr ของทีมนี้ไม่ได้เปิดอยู่บนเครื่องนั้น เปิดก่อนแล้วค่อยปลุก", "The herdr of its team does not run on that computer. Start it there, then wake it.")
    case "it did not end": return L("โปรแกรมของมันยังไม่ยอมปิด มันยังตื่นอยู่เหมือนเดิม", "Its program did not end. It is awake as before.")
    case PurrError.paneStays: return L("มันหลับแล้ว แต่เทอร์มินัลเปล่าของมันยังเปิดค้างอยู่ ปิดเองได้ใน herdr", "It sleeps, but its empty terminal stays open. You can close it in herdr.")
    // (an older Oracle One on the Mac)
    case "only Claude Code can sleep": return L("ให้หลับได้เฉพาะ Claude Code", "Only Claude Code can sleep.")
    case PurrError.wordsStand: return L("มีข้อความพิมพ์ค้างอยู่ในเทอร์มินัลของมัน และเก็บไว้ให้ไม่ได้ มันจึงยังตื่นอยู่ ส่งหรือลบข้อความนั้นก่อน", "Half-written words stand in its terminal, and they cannot be kept for it. So it stays awake: send or clear them first.")
    case PurrError.listStands: return L("เทอร์มินัลของมันเปิดรายการหรือหน้าต่างอื่นอยู่ มันจึงยังตื่นอยู่ ปิดหน้านั้นก่อน", "Its terminal shows a list or a dialog instead of its text field. So it stays awake: close that first.")
    case PurrError.noWayBack: return L("omx ตัวนี้ตั้งค่าไว้เฉพาะโปรเจกต์ของมัน และ omx เปิดบทสนทนาแบบนี้ต่อเองไม่ได้ จึงให้ตื่นไว้", "This omx was set up for its project only, and omx cannot take up such a conversation again. It stays awake.")
    case "it did not wake": return L("มีอะไรรอคำตอบอยู่บนจอของมัน ตอบที่เทอร์มินัลก่อน", "Something on its screen waits for an answer. Answer it in its terminal first.")
    case "needs a purrbot there": return L("ปลุกหรือให้หลับได้เมื่อมี purrbot บนเครื่องนั้น", "Only a purrbot on that computer can wake it, or let it sleep.")
    case "too long to read while it sleeps": return L("แชทนี้ยาวเกินไปที่จะอ่านตอนหลับ", "This chat is too long to read while it sleeps.")
    case "no transcript": return L("ยังไม่มีบทสนทนาในแชทนี้", "There is no transcript of this chat yet.")
    case "no connection": return L("ต่อ purrbot ไม่ติด กำลังลองใหม่ให้เอง", "No connection to purrbot. It keeps trying by itself.")
    case PurrError.unpaired: return L("purrbot ไม่รู้จักเครื่องนี้ สั่ง purrbot pair บนคอมที่มันทำงานอยู่ แล้วจับคู่ใหม่", "purrbot does not know this device. Run purrbot pair on its computer and pair again.")
    case PurrError.unreadable.message: return L("อ่านไฟล์นั้นไม่ได้ ลองเลือกใหม่", "That file could not be read. Try choosing it again.")
    case PurrError.tooMany.message: return L("ข้อความหนึ่งแนบได้ไม่เกิน 10 ไฟล์ ที่เหลือส่งในข้อความถัดไป", "One message takes up to 10 files. Send the rest with the next one.")
    case PurrError.tooLarge.message where Boot.shared?.reach != nil: return L("ไฟล์นั้นใหญ่เกินไป ส่งได้ไม่เกิน 2 GB", "That file is too large. One may have up to 2 GB.")
    case PurrError.noRoom: return L("ดิสก์ของ Mac เกือบเต็ม ลบบางอย่างก่อนแล้วลองอีกครั้ง", "The disk of the Mac is nearly full. Make room there and try again.")
    case PurrError.tooLarge.message: return L("ไฟล์นั้นใหญ่เกินไป purrbot รับได้ไม่เกิน 20 MB", "That file is too large. purrbot takes up to 20 MB.")
    case PurrError.late.message, "it does not ask any more": return L("ตอบไปแล้ว หรือรอนานเกินไป คำตอบนี้ไม่มีผลอะไร", "It was answered already, or it waited too long. This answer changed nothing.")
    case PurrError.another.message: return L("จอถามเรื่องอื่นแล้ว คำตอบนี้ยังไม่ได้ส่ง อ่านคำถามใหม่ก่อน", "It asks something else by now. Your answer was not sent. Read the new question first.")
    case "there is no such folder": return L("โฟลเดอร์นี้ไม่อยู่บนเครื่องนั้นแล้ว", "That folder is not on that computer any more.")
    case "there is no repository": return L("โฟลเดอร์ของตัวนี้ไม่ใช่ git จึงแยก worktree ไม่ได้", "Its folder is no git repository, so it can have no worktree.")
    case "there is one of that name already": return L("มีงานชื่อนี้อยู่แล้ว ตั้งชื่ออื่น", "There is one of that name already. Give it another one.")
    case "this is not a worktree": return L("นี่คือแชทหลักของมัน ปิดจากแอปไม่ได้", "This is its own chat. It is not closed from an app.")
    case "its shell did not start": return L("สร้างโฟลเดอร์แล้ว แต่เทอร์มินัลไม่ตอบ ดูที่ herdr บนเครื่องนั้น", "Its folder is there, but its terminal does not answer. Look at herdr on that computer.")
    case "its folder is not there any more": return L("โฟลเดอร์ของงานนี้ไม่อยู่แล้ว", "The folder of this work is not there any more.")
    case PurrError.noPlace: return L("ทีมนี้ปิดไปแล้วบนเครื่องนั้น เลือกใหม่", "That team is not open there any more. Pick another one.")
    case PurrError.atWork: return L("มันทำงานอยู่ ลองอีกครั้งเมื่อจบรอบนี้", "It is at work. Try again when it is through.")
    case PurrError.noMouth: return L("ยังไม่มีเสียงให้ใช้บน Mac เครื่องนั้น", "That Mac has no voice for it yet.")
    case PurrError.noEar: return L("ยังไม่มีใครแปลงเสียงเป็นข้อความบน Mac เครื่องนั้น", "Nobody on that Mac turns sound into words yet.")
    case PurrError.noList: return L("เปลี่ยนไม่ได้: หน้าเลือกโมเดลของ Claude Code ไม่ขึ้นตามที่คาด", "Nothing was changed: Claude Code's list of models did not come up as expected.")
    case PurrError.noEffort: return L("โมเดลนั้นไม่มี effort ระดับนี้", "That model does not have this level of effort.")
    case PurrError.apart: return L("อยู่คนละ session ของ herdr นั่งด้วยกันไม่ได้", "They are in different sessions of herdr and cannot sit together.")
    case PurrError.unmoved: return L("ยังไม่ได้ย้ายตัวไหน ลองอีกครั้ง", "Nobody was moved. Try again.")
    case PurrError.notAll: return L("มีบางตัวย้ายไม่ได้ ตัวที่เหลืออยู่ในห้องแล้ว", "Not everybody could be moved. The others sit in the room.")
    case PurrError.oldMac: return L("Oracle One บน Mac เก่าเกินไปสำหรับเรื่องนี้ อัปเดตที่ Mac ก่อน", "Oracle One on the Mac is too old for this. Update it there first.")
    case "the question did not take the answer": return L("เทอร์มินัลไม่รับคำตอบ ไปตอบที่เทอร์มินัลนั้นแทน", "The terminal did not take the answer. Answer it there.")
    case "no folder": return L("ยังไม่รู้ว่า oracle นี้อยู่โฟลเดอร์ไหน", "The folder of this oracle is not known")
    case "not in a team": return L("มอบงานได้เฉพาะ oracle ที่อยู่ในทีม", "Only an oracle in a team can take a task")
    default:
      if let (k, it) = PurrError.cannot(s) { return cannot(k, it) }
      // (omx' own rule; also one that was ended by force leaves its mark there)
      if s.hasPrefix(PurrError.wentAgain), s.contains("session_pointer_owner_conflict") { return L("omx เปิดได้ทีละตัวต่อหนึ่งโฟลเดอร์ และมีอีกตัวถือโฟลเดอร์นี้อยู่แล้ว ปิดตัวนั้นก่อนแล้วลองใหม่", "omx lets only one run in a folder, and another one has this folder already. End that one first, then try again.") }
      // (and its note about the last one that it had there, whose terminal was closed under it or whose computer went off)
      if s.hasPrefix(PurrError.wentAgain), s.contains("session pointer is") { return L("omx ไม่ยอมเปิดในโฟลเดอร์นี้ เพราะตัวก่อนหน้าถูกปิดกะทันหัน เช่นเครื่องดับหรือปิดเทอร์มินัลทิ้ง ถ้าไม่มี omx รันในโฟลเดอร์นี้แล้ว ให้ย้ายไฟล์ .omx/state/session.json ในโฟลเดอร์นั้นออก แล้วลองใหม่", "omx does not start in this folder, because the last one there was cut off: its terminal was closed, or the computer went off. When no omx runs there, move the file .omx/state/session.json of that folder away, then try again.") }
      if s.hasPrefix(PurrError.wentAgain) { let why = s.dropFirst(PurrError.wentAgain.count + 2); return L("เปิดแล้ว แต่โปรแกรมของมันปิดตัวเองทันที", "It came up, and its program ended again at once.") + (why.isEmpty ? "" : L(" โปรแกรมบอกว่า: \(why)", " Its program said: \(why)")) }
      return s
    }
  }

  public static func long(_ bytes: Double) -> String {
    let n = String(format: "%.1f", bytes / 1e9)
    return L("แชทนี้ยาว \(n) GB ยาวเกินกว่าที่ purrbot จะอ่านไหว เริ่มหัวข้อใหม่ หรือเริ่มแชทใหม่ที่คอม", "This chat has grown to \(n) GB, too long for purrbot to read. Start a new topic, or a new session at the computer.")
  }

  /// how much a file or a folder holds, as the Finder counts
  public static func size(_ b: Double) -> String {
    if b < 1000 { return L("\(Int(b)) ไบต์", b == 1 ? "1 byte" : "\(Int(b)) bytes") }
    let (n, unit) = b < 999_500 ? (b / 1e3, "KB") : b < 999_500_000 ? (b / 1e6, "MB") : (b / 1e9, "GB")
    return String(format: n < 9.95 ? "%.1f " : "%.0f ", n) + unit
  }
  /// "data · 12 files, 4.2 MB"
  public static func thing(_ t: Ignored.Thing) -> String { t.path + " · " + (t.files == 1 ? "" : L("\(t.files) ไฟล์ ", "\(t.files) files, ")) + size(t.bytes) }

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
    case "cut": return L("เก่ากว่านี้ยังไม่ได้โหลด", "What came before is not loaded")
    case "gap": return L("ข้ามช่วงกลางที่ยาวมากไป", "A long part in between is left out")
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
    return c.state == .asleep ? L("พิมพ์เพื่อปลุก \(speaker(c))", "Type to wake \(speaker(c))") : L("พิมพ์ถึง \(speaker(c))", "Message \(speaker(c))")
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
  /// Who answers there. A running session's own row is called by the first words of its talk: the one who works, asks and is woken is
  /// the oracle whose folder it runs in
  public static func speaker(_ c: Chat) -> String { c.kind == .session ? c.about ?? name(c) : name(c) }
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
