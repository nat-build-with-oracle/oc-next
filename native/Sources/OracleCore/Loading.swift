import Foundation

// Asking purrbot for its lists, and the last line of every chat.
extension OracleStore {
  /// ask for everything again
  public func refresh() async {
    async let a: Void = loadSessions()
    async let b: Void = loadStates()
    async let c: Void = loadRooms(nil)
    async let e: Void = loadTeams()
    async let f: Void = loadAsks()
    _ = await (a, b, c, e, f)
    if !isListed {
      rebuild()
      isListed = true
      // messages that were on their way at the last quit: look now whether they arrived, not when their chat is opened
      for c in conversations.values where !c.pending.isEmpty { Task { await sync(c.id) } }
    }
    keepLists()
    // the model list may take Claude Code many seconds: nothing waits for it
    guard models.isEmpty, !askingModels else { return }
    askingModels = true
    Task {
      if let m = try? await api.models() { models = m.map { ModelChoice(id: $0.value, name: $0.displayName ?? $0.value, about: $0.description) } }
      askingModels = false
    }
  }

  /// the lists as they are now, for the next start
  private func keepLists() {
    guard !hasOwnList else { return }
    let used = Set(chats.values.filter { $0.kind != .session }.compactMap(\.session))
    let groups = rooms.map { r in var r = r; r.last = r.last ?? r.messages?.last; r.messages = nil; return r }
    files.save(Known(sessions: sessions.values.filter { used.contains($0.sessionId) }.sorted { $0.sessionId < $1.sessionId }, teams: teamRows, rooms: groups, looks: looks))
  }

  func loadSessions() async {
    guard let rows = try? await api.sessions() else { return }
    oldTopics = files.oldTopics()
    sessions = Dictionary(rows.map { ($0.sessionId, $0) }, uniquingKeysWith: { a, _ in a })
    meet(rows)
    setNeedsRebuild()
    readLasts()
  }
  /// the last line of every chat whose session changed since it was read
  private func readLasts() {
    let known = Set(chats.values.filter { $0.kind != .session }.compactMap(\.session))
    let stale = known.filter { s in sessions[s].map { $0.lastModified != lasts[s]?.modified } ?? (lasts[s] == nil) }
    // the lists come first; long transcripts are read behind them, three at a time
    Task { await withTaskGroup(of: Void.self) { g in
      var it = stale.makeIterator()
      for _ in 0..<3 { if let s = it.next() { g.addTask { await self.readLast(s) } } }
      while await g.next() != nil { if let s = it.next() { g.addTask { await self.readLast(s) } } }
    } }
  }
  func loadStates() async {
    async let s = api.states()
    async let a = api.agents()
    if let rows = try? await s { states = Dictionary(rows.map { ($0.session, $0) }, uniquingKeysWith: { x, _ in x }) } else if let busy {
      // purrbot could not say (it asks herdr, and a Mac without herdr has no answer): panes stay as they were, chat
      // turns follow the event, which names every session with a running turn
      for (id, st) in states where st.pane == nil && st.state == "work" && !busy.contains(id) { states[id] = nil }
      for id in busy where states[id] == nil { states[id] = WireSessionState(session: id, state: "work", title: nil, bot: nil, cwd: nil, pane: nil, hsession: nil, since: nil) }
    }
    if let rows = try? await a { agents = Dictionary(rows.compactMap { r in r.sessionId.map { ($0, r) } }, uniquingKeysWith: { x, _ in x }) }
    for (id, st) in states { if st.state == "work" { since[id] = st.since.map { Date(timeIntervalSince1970: $0 / 1000) } ?? since[id] ?? .now } else { since[id] = nil; doing[id] = nil } }
    // a group's clock is kept under its chat id ("g:…"): it is not a session's
    for id in since.keys where states[id] == nil && !id.hasPrefix("g:") { since[id] = nil; doing[id] = nil }
    await loadMenus()
    rebuild()
    for c in conversations.values where running[c.id] == nil && c.turn != nil && c.turn?.own == false { await sync(c.id) }
    for c in conversations.values where running[c.id] == nil && !c.queue.isEmpty { pump(c.id) }
  }
  private func loadMenus() async {
    let waiting = states.values.filter { $0.state == "need" && $0.pane != nil }.map(\.session)
    for s in Set(menus.keys).subtracting(waiting) { if let a = menus.removeValue(forKey: s) { onAskGone?(a.id) } }
    for s in waiting {
      guard let m = try? await api.menu(s) else { continue }
      let q = (m.question ?? []).joined(separator: "\n")
      let id = "menu:\(s):\(abs((q + m.options.map(\.label).joined()).hashValue))"
      if menus[s]?.id == id || answered.contains(id) { continue }
      menus[s] = Ask(id: id, kind: .menu(question: q, options: m.options.map { AskOption(id: $0.n, label: $0.label, sub: $0.sub, takesText: $0.text ?? false) }), at: .now)
      tellNeed(s, menus[s]!)
    }
  }
  func loadAsks() async {
    guard let rows = try? await api.approvals() else { return }
    let before = Set(asks.values.flatMap { $0 }.map(\.id))
    var next: [String: [Ask]] = [:]
    for a in rows where !answered.contains(a.id) {
      next[a.session ?? "", default: []].append(Transcript.approval(a.id, a.tool, a.input, at: Date(timeIntervalSince1970: a.at / 1000)))
      if let s = a.session, sessions[s] == nil, let cwd = a.cwd { sessions[s] = WireSession(sessionId: s, cwd: cwd, lastModified: a.at) }
    }
    asks = next
    rebuild()
    for id in before.subtracting(rows.map(\.id)) { onAskGone?(id) }
    for (s, list) in next { for a in list where !before.contains(a.id) { tellNeed(s, a) } }
  }
  private func tellNeed(_ session: String, _ ask: Ask) {
    rebuild()
    if let c = chats.values.first(where: { $0.session == session }), !(isFront && open == c.id) { onNeed?(c, ask) }
  }
  func loadRooms(_ id: String?) async {
    guard let rows = try? await api.rooms() else { return }
    rooms = rows
    rebuild()
    let talks = rows.filter { conversations["g:\($0.id)"] != nil && (id == nil || id == $0.id) }
    for r in talks { await sync("g:\(r.id)") }
    // an open group's row shows its running answer: that one ended or changed only now
    if !talks.isEmpty { rebuild() }
  }
  func loadJobs() async {
    guard let rows = try? await api.tasks() else { return }
    jobs = rows.map { t in
      let bot = "b:\(t.workspace)/\(t.bot)"
      return Job(id: t.id, title: t.title, detail: t.detail ?? "", state: Job.State(rawValue: t.status) ?? .todo, bot: alias[bot] ?? bot, by: t.by, result: t.result == "(no answer)" ? nil : t.result, session: t.sessionId,
          created: Date(timeIntervalSince1970: t.createdAt / 1000), ended: ["done", "failed"].contains(t.status) ? t.finishedAt.map { Date(timeIntervalSince1970: $0 / 1000) } : nil)
    }
  }
  private func loadTeams() async {
    guard let rows = try? await api.teams() else { return }
    var out: [WireTeam] = []
    for r in rows where r.id != "local" && (r.bots ?? 1) > 0 {
      guard let t = try? await api.team(r.id), t.bots?.isEmpty == false else { continue }
      out.append(t)
    }
    teamRows = out
    meet(Array(sessions.values))
    rebuild()
    // the bots' sessions are known only now
    readLasts()
    await loadJobs()
  }

  /// The session a task or a group's speaker runs in. purrbot names it only when the turn has ended (a task) or after the
  /// bot's first answer there (a group); until then the turn's first words do, as purrbot wrote them. Without it the
  /// turn would show as a chat of its own and could not be stopped.
  func early(task id: String) -> String? { sessions.values.first { $0.title.contains("(purrbot task \(id))") }?.sessionId }
  func speaker(_ r: WireRoom) -> String? {
    guard let who = r.busy else { return nil }
    if let s = r.sessions?[who] { return s }
    guard let name = teamRows.first(where: { $0.id == r.workspace })?.bots?.first(where: { $0.id == who })?.name else { return nil }
    let opening = "You are \(name) in the purrbot room \"\(r.name)\""
    let found = sessions.values.filter { states[$0.sessionId]?.state == "work" && states[$0.sessionId]?.pane == nil && $0.title.hasPrefix(opening) }
    return found.count == 1 ? found[0].sessionId : nil
  }

  /// a session's transcript grew
  func touched(_ s: String) {
    // a session nobody listed yet (another app started it): the list tells its folder and its first words
    if sessions[s] == nil { want(.sessions) }
    sessions[s]?.lastModified = Date.now.timeIntervalSince1970 * 1000
    if let c = conversations.values.first(where: { chats[$0.id]?.session == s }) { if running[c.id] == nil { Task { await sync(c.id) } }; return }
    guard chats.values.contains(where: { $0.session == s && $0.kind != .session }) else { return }
    // a chat nobody looks at: its last line, not more often than every 20 s, and seldom when it takes purrbot long to read
    let wait = max(0, max(20, 15 * (cost[s] ?? 0)) - Date.now.timeIntervalSince(lastRead[s] ?? .distantPast))
    guard reading.insert(s).inserted else { return }
    Task { try? await Task.sleep(for: .seconds(wait)); reading.remove(s); await readLast(s) }
  }
  private func readLast(_ s: String) async {
    lastRead[s] = .now
    let modified = sessions[s]?.lastModified ?? 0
    guard let got = try? await api.transcript(s, etag: nil) else { return }
    cost[s] = Date.now.timeIntervalSince(lastRead[s] ?? .now)
    let messages = await Task.detached(priority: .utility) { Transcript.messages(got.messages) }.value
    learn(s, messages, modified)
  }
  /// what a transcript says for the list: the last line, and what a running session does
  func learn(_ s: String, _ messages: [Message], _ modified: Double) {
    if states[s]?.state == "work", let m = messages.last, m.author == .oracle { doing[s] = m.steps.last.map { $0.kind == .tool ? Doing(.tool, tool: $0.tool, detail: $0.detail) : Doing(.think) } }
    let ids = messages.suffix(40).filter { $0.author == .oracle }.map(\.id)
    if let l = Transcript.last(messages), lasts[s]?.last != l || lasts[s]?.modified != modified || lasts[s]?.ids != ids {
      lasts[s] = SavedLast(modified: modified, last: l, ids: ids)
      files.save(lasts)
    }
    setNeedsRebuild()
  }

}
