import Foundation

// What happens in an open chat: reading its transcript, sending, waiting in line, Stop, and the cards that wait for a
// person. One writer per session is purrbot's rule: a session a herdr pane holds gets the words typed into the pane, a
// free one gets a turn, and a busy one waits. Nobody ever sees a "409".
extension OracleStore {
  /// the open chat's content; asking for it the first time loads it
  @discardableResult public func conversation(_ id: ChatID) -> Conversation {
    if let c = conversations[id] { return c }
    let c = Conversation(id: id)
    c.changed = { [weak self] in self?.saveLocal() }
    conversations[id] = c
    return c
  }
  func saveLocal() {
    var l = LocalState()
    for c in conversations.values {
      if !c.queue.isEmpty { l.queue[c.id] = c.queue }
      if !c.draft.isEmpty { l.drafts[c.id] = c.draft }
      let left = c.pending.filter { $0.author == .me && $0.delivery != .sent }
      if !left.isEmpty { l.left = (l.left ?? [:]).merging([c.id: left.map { Queued(id: $0.id, text: $0.text, files: $0.files, at: $0.at ?? .now) }]) { $1 } }
    }
    files.save(l)
  }

  /// `again`: the same chat, its window came back to the front. What was loaded and where one reads stays.
  func visit(_ id: ChatID, again: Bool = false) {
    let c = conversation(id)
    let mark = files.state.marks[id]
    if !again { c.window = 60 }
    Task {
      await sync(id)
      // where the news starts: after the message the mark points at
      if let mark, let i = c.all.lastIndex(where: { mark.hasPrefix($0.id + "·") }), i + 1 < c.all.count, c.all[(i + 1)...].contains(where: { $0.author == .oracle }) { c.newFrom = c.all[i + 1].id } else { c.newFrom = nil }
      markRead(id)
    }
  }
  public func loadOlder(_ id: ChatID) { let c = conversation(id); c.window += 60; c.show() }

  /// read the transcript when it changed, and make the screen from it
  public func sync(_ id: ChatID) async {
    let c = conversation(id)
    if c.syncing { c.again = true; return }
    c.syncing = true
    repeat {
      c.again = false
      let start = Date.now
      await read(id, c)
      // an agent writes on while it is read, and some transcripts take purrbot seconds: then it rests three times as long
      if c.again { try? await Task.sleep(for: .seconds(min(20, 3 * Date.now.timeIntervalSince(start)))) }
    } while c.again
    c.syncing = false
  }
  private func read(_ id: ChatID, _ c: Conversation) async {
    if id.hasPrefix("g:") { return await readRoom(id, c) }
    guard let ses = chats[id]?.session else { c.phase = .ready; c.show(); return }
    let first = c.phase != .ready
    do {
      let got = try await api.transcript(ses, etag: first ? nil : c.etag)
      if running[id] != nil && !first { return }
      if let got {
        let messages = await Task.detached(priority: .userInitiated) { Transcript.messages(got.messages) }.value
        if !first { for m in messages.suffix(20) where m.at == nil && c.seen[m.id] == nil && !c.all.contains(where: { $0.id == m.id }) { c.seen[m.id] = .now } }
        c.etag = got.etag
        c.all = messages
        c.grew = first ? nil : .now
      }
      c.phase = .ready
      present(id, c, ses)
    } catch { if first { c.phase = .failed(error.localizedDescription) } }
  }
  /// A pane can answer faster than purrbot looks at it (every 3 s) and is then never seen working. Its answer has stood
  /// longer than that: the next look tells whether it is done.
  func hasAnswer(_ c: Conversation) -> Bool {
    guard let asked = c.expecting, let grew = c.grew, grew > asked, Date.now.timeIntervalSince(grew) > 3, let m = c.all.last else { return false }
    return m.author == .oracle && !m.text.isEmpty && m.steps.last?.state != .running
  }
  /// a turn this app does not run: its unfinished message is shown as the live answer until the session is idle
  private func present(_ id: ChatID, _ c: Conversation, _ ses: String) {
    guard running[id] == nil else { return }
    let state = states[ses]?.state
    if state == "work" { c.expecting = nil }
    if let e = c.expecting, Date.now.timeIntervalSince(e) > 12 { c.expecting = nil }
    let busy = state == "work" || c.expecting != nil
    c.liveFrom = nil
    if busy {
      var t = LiveTurn(id: "live-\(ses)", since: c.turn?.since ?? since[ses] ?? .now, doing: Doing(.think), own: false)
      // purrbot runs it as a chat turn (no pane holds the session): it stops by the session id
      if state == "work", states[ses]?.pane == nil, agents[ses] == nil { t.stopBy = ses }
      if let m = c.all.last, m.author == .oracle, m.failure == nil, state == "work" {
        c.liveFrom = m.id
        t.text = m.text
        t.steps = m.steps
        t.plan = m.plan
        // a tool without a result yet is what it does now, also when it has already said something
        if let s = m.steps.last, s.kind == .tool, m.text.isEmpty || s.state == .running { t.doing = Doing(.tool, tool: s.tool, detail: s.detail) } else { t.doing = m.text.isEmpty ? Doing(.think) : Doing(.write) }
      }
      doing[ses] = t.doing
      if c.turn != t { c.turn = t }
    } else {
      if c.turn != nil, let m = c.all.last, m.author == .oracle { answered(id, m) }
      c.turn = nil
    }
    if c.settle() { saveLocal() }
    c.show()
    learn(ses, c.all, sessions[ses]?.lastModified ?? 0)
    if open == id && isFront && !busy { markRead(id) }
  }
  private func readRoom(_ id: ChatID, _ c: Conversation) async {
    guard let r = try? await api.room(String(id.dropFirst(2))) else { if c.phase != .ready { c.phase = .failed("") }; return }
    let members = chats[id]?.members ?? []
    let before = c.all.count
    c.all = (r.messages ?? []).map { m in
      var x = Message(id: m.id, author: m.from == "you" ? .me : .oracle, name: m.from == "you" ? nil : (members.first { $0.id == m.from }?.name ?? m.name), text: m.error == true ? "" : m.text, at: Date(timeIntervalSince1970: m.at / 1000))
      if m.error == true { x.failure = Transcript.failure(from: m.text) }
      // purrbot writes this for a speaker who was stopped before the first word
      if m.from != "you", m.text == "(no answer)" { x.author = .note; x.text = "no answer" }
      return x
    }
    c.pending.removeAll { p in c.all.suffix(20).contains { $0.author == .me && $0.text == p.text } }
    if let busy = r.busy {
      var t = LiveTurn(id: "room-\(busy)-\(r.messages?.count ?? 0)", since: c.turn?.since ?? .now, doing: Doing(.write), own: false)
      t.name = members.first { $0.id == busy }?.name ?? busy
      // the one who answers now (in a bot's first answer there the session is found by its first words)
      t.stopBy = speaker(r)
      c.turn = t
    } else { c.turn = nil }
    c.phase = .ready
    c.show()
    if before > 0, c.all.count > before, let m = c.all.last, m.author == .oracle { answered(id, m) }
    if open == id && isFront { markRead(id) }
  }
  func answered(_ id: ChatID, _ m: Message) {
    guard !(isFront && open == id), let c = chats[id], !c.muted else { return }
    onAnswer?(c, m)
  }

  // ── cards ──
  /// the task ends when purrbot has the answer (or it did not get through, and the card is back)
  @discardableResult public func answer(_ ask: Ask, in id: ChatID, _ a: AskAnswer) -> Task<Void, Never>? {
    guard let ses = chats[id]?.session else { return nil }
    answered.insert(ask.id)
    asks[ses]?.removeAll { $0.id == ask.id }
    if menus[ses]?.id == ask.id { menus[ses] = nil }
    onAskGone?(ask.id)
    rebuild()
    return Task {
      do {
        switch a {
        case .allow: try await api.approve(ask.id, allow: true, always: false, reason: nil)
        case .allowAlways: try await api.approve(ask.id, allow: true, always: true, reason: nil)
        case .deny(let why): try await api.approve(ask.id, allow: false, always: false, reason: why)
        case .choose(let n, let text): try await api.choose(ses, option: n, text: text, cancel: false)
        case .cancel: if ask.isApproval { try await api.approve(ask.id, allow: false, always: false, reason: nil) } else { try await api.choose(ses, option: nil, text: nil, cancel: true) }
        }
        if !ask.isApproval {
          // it goes on at once: say so now, purrbot sees it about a second later
          let c = conversation(id)
          c.expecting = .now
          await sync(id)
          try? await Task.sleep(for: .seconds(1))
          c.expecting = c.expecting == nil ? nil : .now
          await loadStates()
        }
      } catch let e as PurrError where e.status == 404 || e.status == 409 {
        // someone answered it elsewhere: gone is what the person wanted
      } catch {
        // it did not arrive: the question is back at once, also while there is no connection
        answered.remove(ask.id)
        if ask.isApproval { if asks[ses]?.contains(where: { $0.id == ask.id }) != true { asks[ses, default: []].insert(ask, at: 0) } } else if menus[ses] == nil { menus[ses] = ask }
        conversation(id).problem = error.localizedDescription
        rebuild()
        await loadAsks()
        await loadStates()
      }
    }
  }
}
