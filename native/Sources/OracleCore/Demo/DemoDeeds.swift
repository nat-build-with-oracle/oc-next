import CoreGraphics
import Foundation
import ImageIO

// The demo purrbot does what it is told: turns, approvals, rooms, tasks.
extension DemoPurr {
  public func rename(_ s: String, to title: String) async throws {}
  public func wake(_ s: String) async throws {
    try await Task.sleep(for: .seconds(0.8))
    lock.withLock { rows.removeAll { $0.session == s }; rows.append(WireSessionState(session: s, state: "idle", title: nil, bot: nil, cwd: nil, pane: "w7:p1", hsession: "home")) }
    tell("agents.changed")
  }
  public func sleep(_ s: String) async throws { lock.withLock { rows.removeAll { $0.session == s } }; tell("agents.changed") }
  public func stop(turn: String, session: String?) async throws {
    // a task is a turn in a session of its own; stopped, it ends as done
    if let session, lock.withLock({ () -> Bool in
      guard let i = jobs.firstIndex(where: { $0.sessionId == session && $0.status == "doing" }) else { return false }
      jobs[i].status = "done"; jobs[i].result = "(no answer)"; jobs[i].finishedAt = DemoData.ms(.now)
      return true
    }) { tell("tasks.changed"); return }
    lock.withLock {
      if !turn.isEmpty { stopped.insert(turn) }
      guard let session else { return }
      if let t = turnOf[session] { stopped.insert(t) }
      stopped.insert(session)
    }
  }
  public func approve(_ id: String, allow: Bool, always: Bool, reason: String?) async throws {
    if options.late { lock.withLock { open.removeAll { $0.id == id } }; tell("approvals.changed"); throw PurrError(status: 404, message: "no such approval") }
    let a = lock.withLock { () -> WireApproval? in
      verdicts[id] = allow
      let a = open.first { $0.id == id }
      open.removeAll { $0.id == id }
      return a
    }
    guard id == "ap-1", let s = a?.session else { return tell("approvals.changed") }
    // the card that was there from the start: its turn goes on, when the answer has been taken
    lock.withLock { if let i = rows.firstIndex(where: { $0.session == s }) { rows[i].state = "work"; rows[i].since = DemoData.ms(.now) } }
    tell("approvals.changed"); tell("working.changed")
    Task {
      try? await Task.sleep(for: .seconds(1.2))
      add(s, DemoData.got("h7", allow ? "main -> main" : reason ?? "\(Transcript.refused).", failed: !allow))
      add(s, DemoData.says("h8", allow ? DemoData.T("ดันขึ้น GitHub แล้วครับ กฎใหม่เริ่มใช้คืนนี้ 02:00", "Pushed to GitHub. The new rules start tonight at 02:00") : DemoData.T("ได้ครับ ยังไม่ดันขึ้น GitHub งานเก็บอยู่ในเครื่อง", "All right, not pushed. The work stays on this computer"), .now))
      lock.withLock { if let i = rows.firstIndex(where: { $0.session == s }) { rows[i].state = "idle" } }
      tell("working.changed")
    }
  }
  public func choose(_ s: String, option: Int?, text: String?, cancel: Bool) async throws {
    let said = lock.withLock { () -> String in
      let m = menus.removeValue(forKey: s)
      if let i = rows.firstIndex(where: { $0.session == s }) { rows[i].state = cancel ? "idle" : "work"; rows[i].since = DemoData.ms(.now) }
      return text ?? m?.options.first { $0.n == option }?.label ?? ""
    }
    tell("working.changed")
    guard !cancel else { return }
    try? await Task.sleep(for: .seconds(2.4))
    add(s, DemoData.says("u-\(UUID().uuidString.prefix(6))", DemoData.T("เริ่มเรื่อง \"\(said)\" เลยครับ เสร็จแล้วจะบอก", "Starting on \"\(said)\" now. I'll tell you when it is done"), .now))
    lock.withLock { if let i = rows.firstIndex(where: { $0.session == s }) { rows[i].state = "idle" } }
    tell("working.changed")
  }
  public func type(_ text: String, into s: String) async throws {
    if options.offline { throw PurrError.noConnection }
    add(s, DemoData.me("m-\(UUID().uuidString.prefix(6))", text, .now))
    guard !options.hold else { return }
    Task {
      lock.withLock { if let i = rows.firstIndex(where: { $0.session == s }) { rows[i].state = "work"; rows[i].since = DemoData.ms(.now) } }
      tell("working.changed")
      try? await Task.sleep(for: .seconds(3))
      add(s, DemoData.says("x-\(UUID().uuidString.prefix(6))", DemoData.T("รับทราบครับ ทำต่อให้เลย", "Got it, carrying on"), .now))
      lock.withLock { if let i = rows.firstIndex(where: { $0.session == s }) { rows[i].state = "idle" } }
      tell("working.changed")
    }
  }
  private func add(_ s: String, _ m: WireMessage) {
    lock.withLock { talks[s, default: []].append(m); changed[s] = DemoData.ms(.now) }
    tell("sessions.changed", ids: [s])
  }
  public func newRoom(team: String, members: [String], name: String) async throws -> WireRoom {
    let r = WireRoom(id: String(UUID().uuidString.prefix(6)).lowercased(), name: name, workspace: team, members: members, createdAt: DemoData.ms(.now), messages: [])
    lock.withLock { chatRooms.append(r) }
    tell("rooms.changed", room: r.id)
    return r
  }
  public func post(_ text: String, room: String) async throws {
    func change(_ f: (inout WireRoom) -> Void) { lock.withLock { if let i = chatRooms.firstIndex(where: { $0.id == room }) { f(&chatRooms[i]) } }; tell("rooms.changed", room: room) }
    change { $0.messages?.append(WireRoomMessage(id: UUID().uuidString, at: DemoData.ms(.now), from: "you", name: "you", text: text)) }
    let all = lock.withLock { chatRooms.first { $0.id == room }?.members ?? [] }
    let named = all.filter { m in text.lowercased().contains("@" + (m.split(separator: "-").last ?? "")) }
    guard !options.hold else { return }
    Task {
      for m in named.isEmpty ? all : named {
        let ses = "d-room-\(room)-\(m)"
        lock.withLock { _ = stopped.remove(ses) }
        change { $0.busy = m; $0.sessions = ($0.sessions ?? [:]).merging([m: ses]) { _, new in new } }
        var cut = false
        for _ in 0..<22 where !cut { try? await Task.sleep(for: .seconds(0.1)); cut = lock.withLock { stopped.contains(ses) } }
        // stopped before a word: purrbot calls it a failure and the round goes on
        change { $0.busy = nil; $0.messages?.append(WireRoomMessage(id: UUID().uuidString, at: DemoData.ms(.now), from: m, name: m, text: cut ? "could not answer: the turn failed" : DemoData.T("ได้ครับ ผมดูส่วนของผมแล้ว ไม่มีอะไรติด", "Fine. I looked at my part and nothing is in the way"), error: cut ? true : nil)) }
      }
    }
  }
  public func newTask(team: String, bot: String, title: String, detail: String, run: Bool) async throws -> WireTask {
    var t = WireTask(id: UUID().uuidString, title: title, detail: detail, workspace: team, bot: bot, status: run ? "doing" : "todo", by: "you", createdAt: DemoData.ms(.now))
    if run { t.sessionId = "job-\(t.id)" }
    lock.withLock { jobs.insert(t, at: 0) }
    tell("tasks.changed")
    if run { finish(t.id) }
    return t
  }
  public func runTask(_ id: String) async throws {
    lock.withLock { if let i = jobs.firstIndex(where: { $0.id == id }) { jobs[i].status = "doing"; jobs[i].result = nil; jobs[i].sessionId = "job-\(id)" } }
    tell("tasks.changed")
    finish(id)
  }
  private func finish(_ id: String) {
    guard !options.hold else { return }
    Task {
      try? await Task.sleep(for: .seconds(4))
      lock.withLock { if let i = jobs.firstIndex(where: { $0.id == id && $0.status == "doing" }) { jobs[i].status = "done"; jobs[i].result = DemoData.T("เสร็จแล้วครับ ตรวจซ้ำหนึ่งรอบ ไม่พบปัญหา", "Done. Checked once more, no problems found"); jobs[i].finishedAt = DemoData.ms(.now) } }
      tell("tasks.changed")
    }
  }
  public func upload(_ file: URL, name: String, mediaType: String) async throws -> WireUpload {
    if options.offline { throw PurrError.noConnection }
    try? await Task.sleep(for: .seconds(0.3))
    return WireUpload(path: file.path, mediaType: mediaType)
  }
  public func events() -> AsyncThrowingStream<WireEvent, Error> {
    AsyncThrowingStream { c in
      if options.offline { c.finish(throwing: PurrError.noConnection); return }
      let id = UUID()
      lock.withLock { ears[id] = c }
      c.onTermination = { [weak self] _ in self?.lock.withLock { _ = self?.ears.removeValue(forKey: id) } }
      c.yield(WireEvent(type: "hello"))
    }
  }

  // ── a turn ──
  public func turn(_ r: TurnRequest) -> AsyncThrowingStream<WireTurnEvent, Error> {
    AsyncThrowingStream { c in
      if options.offline { c.finish(throwing: PurrError.noConnection); return }
      let task = Task { await run(r) { c.yield($0) }; c.finish() }
      c.onTermination = { _ in task.cancel() }
    }
  }
  private func run(_ r: TurnRequest, _ out: @Sendable (WireTurnEvent) -> Void) async {
    let s = r.sessionId ?? "d-new-\(UUID().uuidString.prefix(6))"
    let started = Date.now
    lock.withLock { _ = turning.insert(s); turnOf[s] = r.turnId }
    defer { lock.withLock { _ = turning.remove(s); turnOf[s] = nil } }
    func pause(_ t: Double) async { try? await Task.sleep(for: .seconds(options.hold ? min(t, 0.02) : t)) }
    func gone() -> Bool { lock.withLock { stopped.contains(r.turnId) } || Task.isCancelled }
    out(WireTurnEvent(type: "init", sessionId: s, model: "claude-opus-5-6"))
    add(s, DemoData.me("m-" + r.turnId, r.prompt + ((r.attachments ?? []).isEmpty ? "" : "\n\n(attached: \(r.attachments!.map(\.path).joined(separator: ", ")))"), .now))
    out(WireTurnEvent(type: "phase", phase: "thinking"))
    for w in [DemoData.T("ดูก่อนว่ามีอะไรอยู่แล้ว ", "First see what is there already, "), DemoData.T("แล้วค่อยลงมือ ", "then do the work, "), DemoData.T("จะได้ไม่ทำซ้ำ", "so nothing is done twice")] { out(WireTurnEvent(type: "thinking_delta", text: w)); await pause(0.35) }
    func use(_ id: String, _ tool: String, _ input: [String: JSON], _ result: String, _ t: Double) async {
      let m = DemoData.uses(id + r.turnId, tool, input)
      out(WireTurnEvent(type: "assistant", blocks: m.blocks)); add(s, m)
      await pause(t)
      let g = DemoData.got(id + r.turnId, result)
      out(WireTurnEvent(type: "user", blocks: g.blocks)); add(s, g)
    }
    let plan = DemoData.plan("pl" + r.turnId, [(DemoData.T("อ่านของเดิม", "Read what is there"), "completed"), (DemoData.T("แก้และลองรัน", "Change it and try it"), "in_progress"), (DemoData.T("สรุปให้ฟัง", "Sum it up"), "pending")])
    out(WireTurnEvent(type: "assistant", blocks: plan.blocks)); add(s, plan)
    await use("a", "Read", ["file_path": .string(r.cwd + "/README.md")], "ok", 0.9)
    await use("b", "Grep", ["pattern": .string("schedule")], "4 matches", 0.7)
    if gone() { return end(s, r, out, started, stopped: true) }
    if r.prompt.lowercased().contains("push") || r.prompt.contains("ลบ") || r.prompt.lowercased().contains("delete") {
      let id = "ap-\(UUID().uuidString.prefix(6))"
      let m = DemoData.uses("p" + r.turnId, "Bash", ["command": .string("git push origin main")])
      out(WireTurnEvent(type: "assistant", blocks: m.blocks)); add(s, m)
      lock.withLock { open.append(WireApproval(id: id, session: s, cwd: r.cwd, tool: "Bash", input: .object(["command": .string("git push origin main")]), at: DemoData.ms(.now))) }
      tell("approvals.changed"); out(WireTurnEvent(type: "approval", tool: "Bash", id: id))
      while lock.withLock({ verdicts[id] }) == nil && !gone() { try? await Task.sleep(for: .seconds(0.15)) }
      let ok = lock.withLock { verdicts[id] } ?? false
      out(WireTurnEvent(type: "approval_done", id: id, allow: ok))
      let g = DemoData.got("p" + r.turnId, ok ? "main -> main" : "\(Transcript.refused).", failed: !ok)
      out(WireTurnEvent(type: "user", blocks: g.blocks)); add(s, g)
    } else { await use("c", "Bash", ["command": .string("bun test")], "41 pass", 1.4) }
    if gone() { return end(s, r, out, started, stopped: true) }
    out(WireTurnEvent(type: "phase", phase: "writing"))
    let answer = DemoData.T("ดูให้แล้วครับ มี **2 เรื่อง** ที่ควรรู้\n\n- ของเดิมใช้ได้ ไม่ต้องแก้\n- เพิ่มการแจ้งเตือนให้แล้ว ลองรันผ่านทั้ง 41 ข้อ\n\nรายละเอียดอยู่ใน `docs/alerts.md` ถ้าอยากให้เตือนถี่กว่านี้ บอกได้เลยครับ", "I had a look. There are **2 things** to know\n\n- What we have works and needs no change\n- The alert is added, and all 41 checks pass\n\nThe details are in `docs/alerts.md`. If you want it to tell you more often, just say so.")
    let words = Array(answer)
    var i = 0
    while i < words.count {
      if options.hold && i > words.count * 6 / 10 { while !Task.isCancelled { try? await Task.sleep(for: .seconds(1)) }; return }
      if gone() { return end(s, r, out, started, stopped: true, said: String(words[0..<i])) }
      let n = min(6, words.count - i)
      out(WireTurnEvent(type: "delta", text: String(words[i..<(i + n)])))
      i += n
      await pause(0.045)
    }
    out(WireTurnEvent(type: "assistant", blocks: [WireBlock(type: "text", text: answer)]))
    end(s, r, out, started, stopped: false, said: answer)
  }
  private func end(_ s: String, _ r: TurnRequest, _ out: (WireTurnEvent) -> Void, _ started: Date, stopped: Bool, said: String = "") {
    if !said.isEmpty { add(s, DemoData.says("e" + r.turnId, said, .now)) }
    if stopped { add(s, DemoData.me("i" + r.turnId, "[Request interrupted by user]", .now)) }
    out(WireTurnEvent(type: "result", subtype: "success", isError: false, ms: Date.now.timeIntervalSince(started) * 1000))
    tell("turn.ended", ids: [s])
  }

  /// a warm picture for the chat that has one
  static func paint(_ to: URL) -> URL? {
    let w = 960, h = 600
    guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    let colors = [CGColor(red: 0.99, green: 0.78, blue: 0.46, alpha: 1), CGColor(red: 0.93, green: 0.42, blue: 0.29, alpha: 1), CGColor(red: 0.35, green: 0.18, blue: 0.36, alpha: 1)]
    c.drawLinearGradient(CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: [0, 0.55, 1])!, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: 0), options: [])
    c.setFillColor(CGColor(red: 1, green: 0.93, blue: 0.75, alpha: 0.95)); c.fillEllipse(in: CGRect(x: 560, y: 250, width: 170, height: 170))
    c.setFillColor(CGColor(red: 0.16, green: 0.09, blue: 0.2, alpha: 1))
    c.move(to: .zero); c.addLine(to: CGPoint(x: 0, y: 190)); c.addLine(to: CGPoint(x: 260, y: 300)); c.addLine(to: CGPoint(x: 520, y: 150)); c.addLine(to: CGPoint(x: 760, y: 235)); c.addLine(to: CGPoint(x: 960, y: 120)); c.addLine(to: CGPoint(x: 960, y: 0)); c.fillPath()
    guard let img = c.makeImage(), let d = CGImageDestinationCreateWithURL(to as CFURL, "public.png" as CFString, 1, nil) else { return nil }
    CGImageDestinationAddImage(d, img, nil)
    return CGImageDestinationFinalize(d) ? to : nil
  }
}
