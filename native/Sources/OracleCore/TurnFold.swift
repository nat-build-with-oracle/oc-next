import Foundation

/// one turn being read or made: blocks go in, steps and the answer come out. The live stream and the transcript use the
/// same fold, so a finished answer looks exactly like it looked while it was written.
public struct TurnFold: Sendable {
  public let id: String
  public var at: Date?
  /// when the last words came
  public var said: Date?
  public private(set) var steps: [Step] = []
  public private(set) var plan: [Todo] = []
  /// words since the last tool: the answer, unless another tool follows
  public private(set) var tail = ""
  private var thinking = ""
  private var says = 0
  private var created = 0

  public init(id: String, at: Date? = nil) { self.id = id; self.at = at }

  public mutating func add(_ blocks: [WireBlock]) {
    for b in blocks {
      switch b.type {
      case "text": if let t = b.text, !t.isEmpty { tail += (tail.isEmpty ? "" : "\n\n") + t }
      case "thinking": if let t = b.text, !t.isEmpty { steps.append(Step(id: "\(id)-t\(steps.count)", kind: .think, text: t.cut(4000))) }
      case "tool_use": if let name = b.name { tool(id: b.id ?? "\(id)-\(steps.count)", name: name, input: b.input) }
      default: break
      }
    }
  }
  /// the live stream's pieces
  public mutating func write(_ text: String) { endThinking(); tail += text }
  public mutating func think(_ text: String) {
    if thinking.isEmpty { steps.append(Step(id: "\(id)-t\(steps.count)", kind: .think, text: "", state: .running)) }
    thinking += text
    if let i = steps.lastIndex(where: { $0.kind == .think }) { steps[i].text = String(thinking.suffix(4000)) }
  }
  public mutating func endThinking() {
    guard !thinking.isEmpty else { return }
    thinking = ""
    if let i = steps.lastIndex(where: { $0.kind == .think }) { steps[i].state = .ok }
  }
  /// words are about to start anew after a tool in the live stream: keep a paragraph between them
  public mutating func gap() { if !tail.isEmpty && !tail.hasSuffix("\n\n") { tail += "\n\n" } }

  public mutating func tool(id toolID: String, name: String, input: JSON?) {
    endThinking()
    if steps.contains(where: { $0.id == toolID }) { return }
    if !tail.isEmpty { steps.append(Step(id: "\(id)-s\(says)", kind: .say, text: tail)); says += 1; tail = "" }
    if name == "TodoWrite", let todos = input?["todos"]?.array {
      plan = todos.enumerated().map { i, t in Todo(id: "\(i)", text: t["content"]?.string ?? "", state: Self.todo(t["status"]?.string)) }
      return
    }
    if name == "TaskCreate", let subject = input?["subject"]?.string {
      created += 1
      plan.append(Todo(id: "\(created)", text: subject, state: .todo))
      return
    }
    if name == "TaskUpdate", let task = input?["taskId"]?.line {
      if input?["status"]?.string == "deleted" { plan.removeAll { $0.id == task } }
      else if let i = plan.firstIndex(where: { $0.id == task }), let s = input?["status"]?.string { plan[i].state = Self.todo(s) }
      return
    }
    var s = Step(id: toolID, kind: .tool, tool: name, detail: Transcript.detail(name, input), state: .running)
    let whole = name == "Bash" ? input?["command"]?.string : input?.line
    if let whole, !whole.isEmpty { s.input = Transcript.bare(whole.cut(4000), command: name == "Bash") }
    steps.append(s)
  }
  public mutating func results(_ blocks: [WireBlock]) {
    for b in blocks {
      guard let i = steps.lastIndex(where: { $0.id == b.toolUseId }) else { continue }
      // the answer to an oracle's own question comes back as a no with a reason (Transcript.question)
      steps[i].state = b.isError != true || steps[i].tool == "AskUserQuestion" ? .ok : Transcript.isRefusal(b.text ?? "") ? .denied : .failed
      if let t = b.text, !t.isEmpty { steps[i].text = t.cut(4000) }
      steps[i].pictures = (b.images ?? []).compactMap(\.src).filter { $0.hasPrefix("shot:") }.enumerated().map { n, s in
        Attachment(id: "\(steps[i].id)-p\(n)", name: steps[i].tool == "Read" ? steps[i].detail ?? "image" : "image", path: s, mediaType: Transcript.mediaType(s))
      }
    }
  }
  static func todo(_ s: String?) -> Todo.State { s == "completed" ? .done : s == "in_progress" ? .doing : .todo }

  /// the answer: long reports written on the way, then the words after the last tool; with neither, the last words
  public var answer: String {
    let long = steps.filter { $0.kind == .say && $0.text.map { $0.utf8.count >= Transcript.longSay && $0.count >= Transcript.longSay } == true }.compactMap(\.text)
    let end = tail.trimmingCharacters(in: .whitespacesAndNewlines)
    if long.isEmpty && end.isEmpty { return steps.last { $0.kind == .say }?.text ?? "" }
    return (long + (end.isEmpty ? [] : [end])).joined(separator: "\n\n")
  }
  /// what it did, without the words that are the answer. (Looked for in bytes: the result is the same, and a search among letters was two thirds of the time a reading takes)
  public var folded: [Step] { steps(without: answer) }
  private func steps(without answer: String) -> [Step] {
    let shown = Array(answer.utf8)
    return steps.filter { s in
      guard s.kind == .say, let t = s.text, !t.isEmpty else { return true }
      let own = Array(t.utf8)
      return own.count > shown.count || !shown.withUnsafeBytes { a in own.withUnsafeBytes { b in memmem(a.baseAddress!, a.count, b.baseAddress!, b.count) != nil } }
    }
  }
  /// open: it may go on. A tool without a result is at work then, or waits for a yes; else it is over, whatever came of it
  public func message(open: Bool = false) -> Message? {
    let words = answer
    if words.isEmpty && steps.isEmpty && plan.isEmpty { return nil }
    var m = Message(id: id, author: .oracle, text: words, at: at)
    m.said = said
    m.steps = open ? steps(without: words) : steps(without: words).over
    m.plan = plan
    return m
  }
  /// what it does now, for the working line
  public var doing: Doing {
    if let s = steps.last, s.kind == .tool, s.state == .running, tail.isEmpty { return Doing(.tool, tool: s.tool, detail: s.detail) }
    return tail.isEmpty ? Doing(.think) : Doing(.write)
  }
}

extension String {
  /// its first n letters. (To count them takes long, and most words are shorter than that in bytes already)
  func cut(_ n: Int) -> String { utf8.count > n ? String(prefix(n)) : self }
}
