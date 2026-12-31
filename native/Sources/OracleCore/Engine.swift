import Foundation

// What happens in an open chat: reading its transcript, sending, waiting in line, Stop, and the cards that wait for a
// person. One writer per session is purrbot's rule: a session a herdr pane holds gets the words typed into the pane, a
// free one gets a turn, and a busy one waits. Nobody ever sees a "409".
extension OracleStore {
  /// the open chat's content; asking for it the first time loads it
  @discardableResult public func conversation(_ id: ChatID) -> Conversation {
    let id = place(id)
    if let c = conversations[id] { return c }
    let c = Conversation(id: id)
    c.changed = { [weak self] in self?.saveLocal() }
    conversations[id] = c
    return c
  }
  func saveLocal() {
    guard isMade else { return }
    var l = LocalState()
    for c in conversations.values {
      if !c.queue.isEmpty { l.queue[c.id] = c.queue }
      if !c.draft.isEmpty { l.drafts[c.id] = c.draft }
      if !c.files.isEmpty { l.files = (l.files ?? [:]).merging([c.id: c.files]) { $1 } }
      if let q = c.quote { l.quotes = (l.quotes ?? [:]).merging([c.id: q]) { $1 } }
      let left = c.pending.filter { $0.author == .me && $0.delivery != .sent }
      if !left.isEmpty { l.left = (l.left ?? [:]).merging([c.id: left.map { var q = Queued(id: $0.id, text: $0.text, files: $0.files, at: $0.at ?? .now); q.after = c.after[$0.id]; return q }]) { $1 } }
    }
    // while the last answer is on its way it does not count yet: if the app ends now, that question comes again
    for (r, all) in said where !all.isEmpty { l.said = (l.said ?? [:]).merging([r: answered.contains(r) ? Array(all.dropLast()) : all]) { $1 } }
    files.save(l)
  }

  /// `again`: the same chat, its window came back to the front. What was loaded and where one reads stays.
  func visit(_ id: ChatID, again: Bool = false) {
    let id = place(id), c = conversation(id)
    let mark = files.state.marks[id]
    if !again { c.window = 20; holdAnswers() }
    Task {
      await sync(id)
      // where the news starts: after the message the mark points at
      let new = mark.flatMap { m in c.all.lastIndex { m.hasPrefix($0.id + "·") } }.flatMap { i in c.all[(i + 1)...].firstIndex { $0.author == .oracle } }
      c.newFrom = new.map { c.all[$0].id }
      if let new { widen(id, min(60, c.all.count - new + 2)) }
      // iOS may start the app without a window, for an answer from the lock screen: then nobody has seen the chat
      if isFront { markRead(id) }
    }
  }
  /// A chat opens with its last twenty messages, because each of them is laid out at once. So many are there at least: where its news starts, for a search, and
  /// where several chats are read as one
  public func widen(_ id: ChatID, _ n: Int = 60) { let c = conversation(id); if c.window < n { c.window = n; c.show() } }
  public func loadOlder(_ id: ChatID) { let c = conversation(id); c.window += 60; c.show() }

  /// read the transcript when it changed, and make the screen from it
  public func sync(_ id: ChatID) async {
    let id = place(id), c = conversation(id)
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
  /// nobody waits for it: a long talk takes purrbot seconds, and one that is written on is read again and again. An app that was woken for
  /// an answer from the lock screen has to know at once that work goes on, else iOS puts it to sleep
  private func readsOn(_ id: ChatID) { Task { await sync(id) } }
  private func read(_ id: ChatID, _ c: Conversation) async {
    if id.hasPrefix("g:") { return await readRoom(id, c) }
    guard let ses = chats[id]?.session else { if chats[id] != nil { c.phase = .ready }; c.show(); return }
    let first = c.phase != .ready
    do {
      let got = try await transcript(ses, etag: first ? nil : c.etag)
      if running[id] != nil && !first { return }
      let missed = c.missed
      c.missed = false
      if let got {
        let messages = await Task.detached(priority: .userInitiated) { Transcript.messages(got.messages) }.value
        // (another talk of the folder: nothing of it came just now)
        let same = c.all.last.map { l in messages.contains { $0.id == l.id } } ?? true
        if !first, !missed, same { for m in messages.suffix(20) where m.at == nil && c.seen[m.id] == nil && !c.all.contains(where: { $0.id == m.id }) { c.seen[m.id] = .now } }
        c.etag = got.etag
        c.all = messages
        Minds.shared.reads(ses, got.messages)
        c.grew = first ? nil : .now
      }
      c.phase = .ready
      present(id, c, ses)
    } catch { if first || (error as? PurrError)?.status == 413 { c.phase = .failed(error.localizedDescription) } }
  }
  /// purrbot reads a whole transcript at once, and from a file of two gigabytes it never comes back: it answers nobody any more then, no
  /// device and no page. Such a talk is not asked for. (Before the first list came, nobody knows how long one is)
  func transcript(_ s: String, etag: String?) async throws -> (messages: [WireMessage], etag: String?)? {
    for _ in 0..<40 where sessions[s]?.fileSize == nil && !hasRows { if case .offline = connection { break }; try await Task.sleep(for: .milliseconds(100)) }
    if let size = sessions[s]?.fileSize, size > 1_900_000_000 { throw PurrError(status: 413, message: Self.longWords(size)) }
    return try await api.transcript(s, etag: etag)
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
    // stopped: its process takes some seconds more to end, and purrbot calls it working until then
    let over = state == "work" && c.isStopped
    if over != (halted[ses] != nil) { halted[ses] = over ? .now : nil; setNeedsRebuild() }
    let busy = (state == "work" && !over) || c.expecting != nil
    c.goesOn = busy || state == "need" || asks[ses]?.isEmpty == false || menus[ses] != nil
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
        if let s = m.steps.last, s.kind == .tool, s.state == .running { t.doing = Doing(.tool, tool: s.tool, detail: s.detail) } else { t.doing = m.text.isEmpty ? Doing(.think) : Doing(.write) }
      }
      doing[ses] = t.doing
      if c.turn != t { c.turn = t }
    } else {
      // one that stops to ask has not ended
      if c.turn != nil, state != "need", let m = c.all.last, m.author == .oracle { answered(id, m) }
      c.turn = nil
    }
    if c.settle() { saveLocal() }
    c.show()
    learn(ses, c.all, sessions[ses]?.lastModified ?? 0)
    if open == id && isFront && !busy { rebuild(); markRead(id) }
  }
  private func readRoom(_ id: ChatID, _ c: Conversation) async {
    guard let r = try? await api.room(String(id.dropFirst(2))) else { if c.phase != .ready { c.phase = .failed("") }; return }
    let members = chats[id]?.members ?? []
    let before = c.all.count, rows = r.messages ?? []
    // the speaker who was stopped has ended, and purrbot calls that a failure
    if let cut = c.cut, let m = rows.dropFirst(cut.from).first(where: { $0.from == cut.who }) {
      if m.error == true || m.text == Transcript.noAnswer { files.update { $0.stopped = $0.stopped.suffix(200) + [m.id] } }
      c.cut = nil
    } else if let cut = c.cut, r.busy != cut.who || cut.told.map({ $0.timeIntervalSinceNow < -15 }) == true { c.cut = nil }
    let halted = Set(files.state.stopped)
    c.all = rows.flatMap { m -> [Message] in
      var said = halted.contains(m.id) ? Transcript.soFar(m.text) : m.text
      let files = m.from == "you" ? Transcript.named(in: &said, m.id) : []
      var x = Message(id: m.id, author: m.from == "you" ? .me : .oracle, name: m.from == "you" ? nil : (members.first { $0.id == m.from }?.name ?? m.name), text: m.error == true ? "" : said, at: Date(timeIntervalSince1970: m.at / 1000))
      x.files = files
      if halted.contains(m.id) {
        x.text = said
        let note = Message(id: m.id + "·stopped", author: .note, text: "stopped", at: x.at)
        return said.isEmpty ? [note] : [x, note]
      }
      if m.error == true { x.failure = Transcript.failure(from: Transcript.reason(m.text)) }
      // nothing was said, and nothing went wrong
      if m.from != "you", m.text == Transcript.noAnswer { x.author = .note; x.text = "no answer" }
      return [x]
    }
    if c.settle() { saveLocal() }
    if let busy = r.busy {
      var t = LiveTurn(id: "room-\(busy)-\(r.messages?.count ?? 0)", since: c.turn?.since ?? c.all.last?.at ?? .now, doing: Doing(.write), own: false)
      t.name = members.first { $0.id == busy }?.name ?? busy
      // the one who answers now (in a bot's first answer there the session is found by its first words)
      t.stopBy = speaker(r)
      c.speaks = (busy, rows.count)
      c.turn = t
      if let cut = c.cut, cut.told == nil { halt(c, t) }
    } else { (c.turn, c.speaks) = (nil, nil) }
    c.phase = .ready
    c.show()
    if before > 0, c.all.count > before, let m = c.all.last, m.author == .oracle { answered(id, m) }
    if open == id && isFront { markRead(id) }
  }
  func answered(_ id: ChatID, _ m: Message) {
    guard !(isFront && open == id), let c = chats[id], !c.muted else { return }
    // a row that nobody opened has no mark: its answer is new all the same, and the row stays until somebody has read it
    if c.kind == .session, files.state.marks[id] == nil { files.update { $0.marks[id] = "" }; chats[id]?.unread = true }
    onAnswer?(c, m)
  }

  // ── cards ──
  /// nil: not taken, and the card still stands there. Nobody can have read it yet: a click meant for the card before it, a second tap, a
  /// key held down. Else the task ends when purrbot has answered, with true when the answer did what it says. If not, `problem` tells why:
  /// it did not get through (then the card is back), somebody was faster, or the terminal asks something else by now.
  /// sure: it was read somewhere else, in a notification.
  @discardableResult public func answer(_ ask: Ask, in id: ChatID, _ a: AskAnswer, sure: Bool = false) -> Task<Bool, Never>? {
    let r = ask.request ?? ask.id, ses = ask.session, yes = a == .allow || a == .allowAlways
    // whoever taps on, or holds a key down, waits on: else one of them would get through every half second
    guard sure || max(held, appeared[ask.id] ?? .distantPast).timeIntervalSinceNow < -0.5 else { holdAnswers(); return nil }
    guard !answered.contains(r), !yes || ask.isApproval else { return nil }
    var picked = false
    switch a { case .choose, .several: picked = true; default: break }
    if picked, ask.isApproval { return nil }
    holdAnswers()
    var why: String?
    // the oracle reads this in the place of a result: alone, the words would pass for something the command said
    if case .deny(let reason) = a { why = reason.map { "\(Transcript.refused): \($0)" } }
    if ask.request != nil, !ask.isApproval {
      // an oracle's own questions (Transcript.question): what is said is kept until the last one, then it goes out together
      let before = said[r] ?? []
      why = before.isEmpty ? Transcript.unanswered : Transcript.answers(before + [Transcript.restOpen])
      if case .choose(let n, let text) = a {
        said[r] = before + [Transcript.reply(ask, n, text)]
        if let next = requests[r].map(card), !next.isApproval {
          asks[ses] = asks[ses]?.map { $0.id == ask.id ? next : $0 }
          saveLocal()
          onAskGone?(ask.id)
          rebuild()
          // answered in a notification: the next one comes as one too
          if !isFront { tellNeed(next) }
          return Task { true }
        }
        why = Transcript.answers(said[r]!)
      }
    }
    answered.insert(r)
    asks[ses]?.removeAll { $0.id == ask.id }
    if menus[ses]?.id == ask.id { menus[ses] = nil }
    onAskGone?(ask.id)
    rebuild()
    return Task {
      // whoever answers may leave at once, and the chat has another place then
      var c: Conversation { conversation(id) }
      do {
        if ask.request != nil {
          try await api.approve(r, allow: yes, always: a == .allowAlways, reason: why)
          wrote(ses)
          if said.removeValue(forKey: r) != nil { saveLocal() }
          // a turn of this app tells by itself that it goes on; one that is only followed does not
          if running[place(id)] == nil { if chat(id)?.session == ses { c.expecting = .now }; readsOn(id); await loadStates() }
          return true
        }
        // purrbot presses on whatever stands on the pane's screen when the answer comes, and names no question: so look first. (Reach looks once more, and takes the question along for that)
        let m = try await api.menu(ses), now = m.map { card($0, of: ses) }
        guard let m, now?.id == ask.id else { show(now, on: ses); throw now == nil ? PurrError.late : .another }
        switch a {
        case .choose(let n, let text): try await api.choose(ses, option: n, several: nil, text: text, cancel: false, of: m)
        case .several(let all, let text): try await api.choose(ses, option: nil, several: all, text: text, cancel: false, of: m)
        default: try await api.choose(ses, option: nil, several: nil, text: nil, cancel: true, of: m)
        }
        wrote(ses)
        // it goes on at once: say so now, purrbot sees it about a second later
        c.expecting = .now
        readsOn(id)
        try? await Task.sleep(for: .seconds(1))
        c.expecting = c.expecting == nil ? nil : .now
        await loadStates()
        // A terminal may ask the very same again ("Do you want to proceed?"). Until purrbot has seen the answer the words are the old
        // question, after that they are a new one.
        Task { try? await Task.sleep(for: .seconds(3)); answered.remove(ask.id); await loadStates() }
        return true
      } catch let e as PurrError where e == .another || e == .late || e.status == 404 || e.status == 409 {
        // answered elsewhere, or it had waited too long, or it asks something else by now: whoever pressed Allow must not believe that it runs
        c.problem = e == .another ? e.message : PurrError.late.message
        // (a terminal may ask the very same again, and it has to stand there then: this answer did not go in. A request comes only once)
        if ask.request == nil { answered.remove(ask.id) }
        await loadStates()
      } catch {
        // it did not arrive: the question is back at once, also while there is no connection
        answered.remove(r)
        if ask.request == nil { if menus[ses] == nil { menus[ses] = ask } } else {
          if picked, said[r]?.isEmpty == false { said[r]!.removeLast() }
          if asks[ses]?.contains(where: { $0.id == ask.id }) != true { asks[ses, default: []].insert(ask, at: 0) }
        }
        c.problem = error.localizedDescription
        rebuild()
        // whoever answered in a notification hears at once that it did not arrive: iOS gives half a minute, a list alone may take that
        Task { await loadAsks(); await loadStates() }
      }
      return false
    }
  }
}
