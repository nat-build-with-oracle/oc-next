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

  /// The lists as they are now, for the next start. Also as soon as a chat goes on in another session (`rebuild`): what somebody writes
  /// there holds the chat where it is, and after a start from older lists that would be the talk before
  func keepLists() {
    guard !hasOwnList else { return }
    let used = Set(chats.values.filter { $0.kind != .session }.compactMap(\.session))
    onDisk = used
    let groups = rooms.map { r in var r = r; r.last = r.last ?? r.messages?.last; r.messages = nil; return r }
    files.save(Known(sessions: sessions.values.filter { used.contains($0.sessionId) }.sorted { $0.sessionId < $1.sessionId }, teams: teamRows, rooms: groups, looks: looks))
  }

  func loadSessions() async {
    guard let rows = try? await api.sessions() else { return }
    hasRows = true
    oldTopics = files.oldTopics()
    sessions = Dictionary(rows.map { ($0.sessionId, $0) }, uniquingKeysWith: { a, _ in a })
    takeUp(rows)
    meet(rows)
    // at once: whose last line is asked for goes by who is in the list. The teams may have come before
    rebuild()
    readLasts()
    // who speaks in a group for the first time is found in this list
    for c in conversations.values where c.speaks != nil && c.turn?.stopBy == nil { Task { await sync(c.id) } }
  }
  /// A new chat's first message that counts as not sent may run all the same: the line broke before purrbot named the session. It is the
  /// one in this folder that began after the message and starts with its words.
  private func takeUp(_ rows: [WireSession]) {
    for c in conversations.values {
      guard let chat = chats[c.id], chat.session == nil, let cwd = chat.place?.cwd, let p = c.pending.first(where: { $0.author == .me && $0.delivery == .notSent }), !p.text.isEmpty else { continue }
      let words = String(Conversation.norm(p.text).prefix(60)), from = ((p.at ?? .now).timeIntervalSince1970 - 60) * 1000
      // a short word begins many titles: then the title has to be just that
      func fits(_ title: String?) -> Bool { let t = Conversation.norm(title ?? ""); return t == words || (words.count >= 12 && t.hasPrefix(words)) }
      let taken = Set(files.state.topics.compactMap(\.session) + files.state.sessions.values)
      if let s = rows.first(where: { Self.trim($0.cwd ?? "") == cwd && ($0.createdAt ?? 0) > from && !taken.contains($0.sessionId) && (fits($0.firstPrompt) || fits($0.summary)) }) { remember(s.sessionId, for: c.id); Task { await sync(c.id) } }
    }
  }
  /// the last line of every chat whose session changed since it was read
  private func readLasts() {
    if hearsLasts { return }
    guard !readsLasts else { readsAgain = true; return }
    let known = Set(chats.values.filter { $0.kind != .session || readsRows }.compactMap(\.session))
    let size = Dictionary(uniqueKeysWithValues: known.map { ($0, sessions[$0]?.fileSize ?? 0) })
    // (one that takes long and was read just now rests, as in `touched`)
    let stale = known.filter { s in
      (sessions[s].map { $0.lastModified != lasts[s]?.modified || (readsRows && lasts[s]?.v != 3) } ?? (lasts[s] == nil)) && Date.now.timeIntervalSince(lastRead[s] ?? .distantPast) >= 30 * (cost[s] ?? 0)
    }.sorted { size[$0]! < size[$1]! }
    guard !stale.isEmpty else { return }
    let long = stale.firstIndex { size[$0]! > 50_000_000 } ?? stale.endIndex
    readsLasts = true
    // the lists come first; the transcripts are read behind them, the short ones before the long, three at a time. purrbot reads a long
    // one for seconds and answers nobody meanwhile: those go one by one, and after each it has as long for everybody else
    Task {
      await withTaskGroup(of: Void.self) { g in
        var it = stale[..<long].makeIterator()
        // (Reach reads only the ends, on several computers)
        for _ in 0..<(readsRows ? 12 : 3) { if let s = it.next() { g.addTask { await self.readLast(s) } } }
        while await g.next() != nil { if let s = it.next() { g.addTask { await self.readLast(s) } } }
      }
      for s in stale[long...] { await readLast(s); try? await Task.sleep(for: .seconds(cost[s] ?? 0)) }
      readsLasts = false
      if readsAgain { readsAgain = false; readLasts() }
    }
  }
  func loadStates() async {
    let unseen = firstSight(), asked = Date.now
    async let s = api.states()
    async let a = api.agents()
    if let rows = try? await s { states = Dictionary(rows.map { ($0.session, $0) }, uniquingKeysWith: { x, _ in x }) } else if let busy {
      // purrbot could not say (it asks herdr, and a Mac without herdr has no answer): panes stay as they were, chat
      // turns follow the event, which names every session with a running turn
      for (id, st) in states where st.pane == nil && st.state == "work" && !busy.contains(id) { states[id] = nil }
      for id in busy where states[id] == nil { states[id] = WireSessionState(session: id, state: "work", title: nil, bot: nil, cwd: nil, pane: nil, hsession: nil, since: nil) }
    }
    for (id, at) in ended where at > asked && states[id]?.state == "work" && states[id]?.pane == nil { states[id]?.state = "idle" }
    if let rows = try? await a {
      let was = agents
      agents = Dictionary(rows.compactMap { r in r.sessionId.map { ($0, r) } }, uniquingKeysWith: { x, _ in x })
      // (one that was let sleep right after a message: nobody is at work on the answer any more)
      for c in conversations.values where c.expecting != nil { if let s = chats[c.id]?.session, was[s] != nil, agents[s] == nil { c.expecting = nil } }
    }
    for (id, st) in states { if st.state == "work" { since[id] = st.since.map { Date(timeIntervalSince1970: $0 / 1000) } ?? since[id] ?? unseen } else { since[id] = nil; doing[id] = nil } }
    // a group's clock is kept under its chat id ("g:…"): it is not a session's
    for id in since.keys where states[id] == nil && !id.hasPrefix("g:") { since[id] = nil; doing[id] = nil }
    await loadMenus()
    // (what was read in Oracle Desk meanwhile)
    if readsRows { files.reload() }
    rebuild()
    if readsRows, chats.values.contains(where: { c in c.session.map { lasts[$0]?.v != 3 && lastRead[$0] == nil } == true }) { readLasts() }
    // a followed turn, and a chat that was read whose session began to work elsewhere
    for c in conversations.values where running[c.id] == nil && (c.turn.map { !$0.own } ?? (c.phase == .ready && chats[c.id]?.session.map { states[$0]?.state == "work" } == true)) { Task { await sync(c.id) } }
    for c in conversations.values where running[c.id] == nil && !c.queue.isEmpty { pump(c.id) }
  }
  private func loadMenus() async {
    let waiting = states.values.filter { $0.state == "need" && $0.pane != nil }.map(\.session)
    for s in Set(menus.keys).subtracting(waiting) { show(nil, on: s) }
    onAsks? { id in !id.hasPrefix("menu:") || waiting.contains { id.hasPrefix("menu:\($0):") } }
    // purrbot does not answer: what was known stays. It answers "none": the question is gone
    for s in waiting { do { show(try await menu(of: s), on: s) } catch {} }
  }
  /// What the terminal of a pane asks at this moment. The same question has the same id on every start (a phone may close the app while it
  /// stands in a notification), also when the pane got another width and its lines break elsewhere.
  func menu(of s: String) async throws -> Ask? { try await api.menu(s).map { card($0, of: s) } }
  func card(_ m: WireMenu, of s: String) -> Ask {
    // (a purrbot leaves the time in the question)
    let told = WireMenu.clock(m.question ?? []), q = told.lines.map { Transcript.bare($0) }.joined(separator: "\n")
    let options = m.options.map { AskOption(id: $0.n, label: Transcript.bare($0.label), sub: $0.sub.map { Transcript.bare($0) }, takesText: $0.text ?? false, isOn: $0.on) }
    var a = Ask(id: "menu:\(s):" + People.sum((q + options.map { "\($0.id)\($0.label)" }.joined()).filter { !$0.isWhitespace }), kind: .menu(question: q, options: options), at: .now)
    a.session = s
    a.until = (m.left ?? told.left).map { .now + Double($0) }
    return a
  }
  /// this and nothing else stands on the screen of that pane
  func show(_ now: Ask?, on s: String) {
    let had = menus[s]
    guard now?.id != had?.id else {
      // the very same was asked again, and has a time of its own
      if let had, abs((now?.until ?? .distantPast).timeIntervalSince(had.until ?? .distantPast)) > 4 { menus[s]?.until = now?.until; rebuild() }
      return
    }
    // purrbot still shows the question that was answered a moment ago
    menus[s] = now.flatMap { answered.contains($0.id) ? nil : $0 }
    if let had { onAskGone?(had.id) }
    guard let a = menus[s] else { return }
    appeared[a.id] = .now
    tellNeed(a)
  }
  func loadAsks() async {
    guard let rows = try? await api.approvals() else { return }
    // a task or a group's round runs in a session of its own: its first words tell whose it is
    if isListed, rows.contains(where: { r in r.session.map { sessions[$0] == nil } ?? false }) { await loadSessions() }
    let before = Set(asks.values.flatMap { $0 }.map(\.id))
    requests = Dictionary(rows.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    var next: [String: [Ask]] = [:]
    for r in rows where !answered.contains(r.id) {
      let a = card(r)
      next[a.session, default: []].append(a)
      if !before.contains(a.id) { appeared[a.id] = .now }
      if let s = r.session, sessions[s] == nil, let cwd = r.cwd { sessions[s] = WireSession(sessionId: s, cwd: cwd, lastModified: r.at) }
    }
    asks = next
    rebuild()
    let there = Set(rows.map(\.id)), now = next.values.flatMap { $0 }
    if said.keys.contains(where: { !there.contains($0) }) { said = said.filter { there.contains($0.key) }; saveLocal() }
    for id in before.subtracting(now.map(\.id)) { onAskGone?(id) }
    onAsks? { id in id.hasPrefix("menu:") || there.contains(id.components(separatedBy: "·")[0]) }
    for a in now where !before.contains(a.id) { tellNeed(a) }
  }
  /// a request as a card. An oracle's own questions come one after the other: this is the first without an answer
  func card(_ r: WireApproval) -> Ask {
    let at = Date(timeIntervalSince1970: r.at / 1000)
    var a = Transcript.question(r.id, r.tool, r.input, at: at, after: said[r.id]?.count ?? 0, own: Self.ownWords) ?? Transcript.approval(r.id, r.tool, r.input, at: at)
    (a.session, a.cwd) = (r.session ?? "", r.cwd)
    return a
  }
  /// tell it from the chat it stands in, which for a group's round or a task is not the chat of its session
  func tellNeed(_ ask: Ask) {
    rebuild()
    guard !(isFront && open.flatMap { chats[$0] }?.asks.contains { $0.id == ask.id } == true), let w = waiting(ask.id) else { return }
    onNeed?(w.chat, w.ask)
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
      return Job(id: t.id, title: t.title, detail: t.detail ?? "", state: Job.State(rawValue: t.status) ?? .todo, bot: alias[bot] ?? bot, by: t.by, result: t.status == "failed" && files.state.stopped.contains(t.id) ? Self.stoppedWords(true) : t.result == "(no answer)" ? nil : t.result, session: t.sessionId,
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

  /// The session a group's speaker runs in. purrbot names it only after the bot's first answer there; until then the turn's first words
  /// do, as purrbot wrote them. Without it the turn could not be stopped, and its request would stand nowhere.
  func speaker(_ r: WireRoom) -> String? {
    guard let who = r.busy else { return nil }
    if let s = r.sessions?[who] { return s }
    guard let name = teamRows.first(where: { $0.id == r.workspace })?.bots?.first(where: { $0.id == who })?.name else { return nil }
    let opening = "You are \(name) in the purrbot room \"\(r.name)\""
    // it works, or it waits for a person
    let found = sessions.values.filter { ["work", "need"].contains(states[$0.sessionId]?.state) && states[$0.sessionId]?.pane == nil && $0.title.hasPrefix(opening) }
    return found.count == 1 ? found[0].sessionId : nil
  }

  /// a session's transcript grew
  func touched(_ s: String) {
    // a session nobody listed yet (another app started it): the list tells its folder and its first words
    if sessions[s] == nil { want(.sessions) }
    sessions[s]?.lastModified = Date.now.timeIntervalSince1970 * 1000
    // it goes on: the question on its screen may have been answered there
    if menus[s] != nil { want(.states) }
    if let c = conversations.values.first(where: { chats[$0.id]?.session == s }) { if running[c.id] == nil { Task { await sync(c.id) } }; return }
    guard !hearsLasts, chats.values.contains(where: { $0.session == s && ($0.kind != .session || readsRows) }) else { return }
    // a chat nobody looks at: its last line, not more often than every 20 s, and seldom when it takes purrbot long to read
    let wait = max(0, max(20, 30 * (cost[s] ?? 0)) - Date.now.timeIntervalSince(lastRead[s] ?? .distantPast))
    guard reading.insert(s).inserted else { return }
    Task { try? await Task.sleep(for: .seconds(wait)); reading.remove(s); await readLast(s) }
  }
  /// Somebody waits for the answers of these chats: their last lines are read as soon as they grow, not when their turn comes
  public func peek(_ ids: [ChatID]) {
    if let r = api as? Reaching, r.peeks(ids.compactMap { chats[$0]?.session }) { return }
    for s in Set(ids.compactMap { chats[$0]?.session }) where sessions[s]?.lastModified != lasts[s]?.modified && reading.insert("peek:" + s).inserted {
      Task { await readLast(s); reading.remove("peek:" + s) }
    }
  }
  private func readLast(_ s: String) async {
    lastRead[s] = .now
    let modified = sessions[s]?.lastModified ?? 0
    guard let got = try? await transcript(s, etag: nil) else { return }
    cost[s] = Date.now.timeIntervalSince(lastRead[s] ?? .now)
    let messages = await Task.detached(priority: .utility) { Transcript.messages(got.messages) }.value
    learn(s, messages, modified)
  }
  /// When the newest word of a conversation was written, ms. The file's own time also moves when nobody says anything. For an app without chats, which reads none itself:
  /// Oracle One of this Mac leaves what it knows in the shared folder (`rereadLasts`), and an iPad is told by its Mac
  public func said(_ session: String) -> Double? { _ = saidAnew; return lasts[session]?.at }
  /// (a device hears them by its line: what lies on its disk is older)
  public func rereadLasts() async { guard !hearsLasts else { return }; let files = files, now = await Task.detached(priority: .utility) { files.lasts() }.value; hears(now); lasts = now; seesNews() }
  /// (who shows when somebody spoke last is drawn anew only when that changes, and not at every step of those at work)
  private func hears(_ now: [String: SavedLast]) { if now.contains(where: { lasts[$0.key]?.at != $0.value.at }) { saidAnew += 1 } }
  /// What the Mac knows of the chats (FarReach): their last lines, what they do, how far they were read
  func take(_ n: DoorNews) {
    if let l = n.lasts { hears(l); lasts.merge(l) { $1 } }
    // chats that are gone would else be kept for ever
    if n.isAll == true, let there = n.bodies.map({ Set($0.map(\.id)) }) { lasts = lasts.filter { there.contains($0.key) } }
    if n.lasts != nil { keepLastsSoon() }
    if let w = n.works { doing = w.compactMapValues(\.doing) }
    let marks = n.marks ?? [:], pins = n.pins
    // what it told is not told back
    let tells = files.onChange
    files.onChange = nil
    files.update { s in s.marks.merge(marks) { $1 }; if let pins { s.pinned = pins } }
    files.onChange = tells
    if let t = n.talked { files.talk(t, told: true) }
    if let t = n.titles { files.title(t, told: true) }
    if let w = n.written { files.wrote(w, told: true) }
    setNeedsRebuild()
  }
  /// they come as often as once a second, and all of them make a large file
  private func keepLastsSoon() {
    guard !keepsLasts else { return }
    keepsLasts = true
    Task { try? await Task.sleep(for: .seconds(4)); keepsLasts = false; files.save(lasts) }
  }
  /// what a transcript says for the list: the last line, and what a running session does
  func learn(_ s: String, _ messages: [Message], _ modified: Double) {
    if states[s]?.state == "work", let m = messages.last, m.author == .oracle { doing[s] = m.steps.last.map { $0.kind == .tool && $0.state == .running ? Doing(.tool, tool: $0.tool, detail: $0.detail) : m.text.isEmpty ? Doing(.think) : Doing(.write) } }
    let ids = messages.suffix(40).filter { $0.author == .oracle }.map(\.id)
    if let l = Transcript.last(messages), lasts[s]?.last != l || lasts[s]?.modified != modified || lasts[s]?.ids != ids || (readsRows && lasts[s]?.v != 3) {
      var now = SavedLast(modified: modified, last: l, ids: ids)
      if readsRows { now.hears(messages, was: lasts[s]) }
      let was = lasts[s]
      lasts[s] = now
      // (those at work say something all the time, and all of them make a large file. New words of one that has ended are written down at once: an app that is
      // ended now would call them unread at its next start, for a minute)
      if let was, was.last.id != now.last.id, states[s]?.state != "work" { files.save(lasts) } else { keepLastsSoon() }
    }
    setNeedsRebuild()
  }
}

extension SavedLast {
  /// what a list of sessions wants to know beside the last line. was: a long transcript is read from its end only, and what was known of the part before it still holds
  mutating func hears(_ messages: [Message], was: SavedLast?) {
    let mine = messages.lastIndex { $0.author == .me && Transcript.hand($0.text).by == .person }
    hand = mine.flatMap { messages[$0].at }.map { $0.timeIntervalSince1970 * 1000 } ?? was?.hand
    direct = messages.last { $0.author == .me && Transcript.hand($0.text).by == .person && Transcript.scope($0.text) == nil }?.at.map { $0.timeIntervalSince1970 * 1000 } ?? was?.direct
    // (words that came in meanwhile cut a turn in pieces, and the first of them may be all work and no words)
    let answers = mine.flatMap { i in messages[i...].first { $0.author == .oracle && !$0.text.isEmpty } ?? messages[i...].first { $0.author == .oracle } }
    reply = mine == nil ? was?.reply : answers?.id
    answer = mine == nil ? was?.answer : answers?.text.isEmpty == true && answers?.failure == nil ? nil : Transcript.last([answers ?? messages[mine!]])
    at = messages.last { $0.at != nil }?.at.map { $0.timeIntervalSince1970 * 1000 }
    v = 3
  }
}
