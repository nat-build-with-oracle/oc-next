import Foundation

// What a person sends: into the line, out of it, into a pane or a turn, and Stop.
extension OracleStore {
  /// send what is in the text field. It is on the screen at once; when the oracle is busy it waits in line.
  public func send(_ id: ChatID) {
    let c = conversation(id)
    guard c.canSend else { return }
    c.sendsWhenUp = c.isUploading
    if c.sendsWhenUp { return }
    var text = c.draft.trimmingCharacters(in: .whitespacesAndNewlines)
    if let q = c.quote { text = q.text.split(separator: "\n", omittingEmptySubsequences: false).prefix(6).map { "> \($0)" }.joined(separator: "\n") + "\n\n" + text }
    let item = Queued(text: text, files: c.files.filter { !$0.path.isEmpty })
    // a topic without a name takes it from its first message
    if let t = chats[id], t.kind == .topic, t.name.isEmpty { rename(id, to: Transcript.oneLine(Transcript.plain(c.draft.isEmpty ? item.files.first?.name ?? "" : c.draft), 40)) }
    c.draft = ""
    c.files = []
    c.quote = nil
    c.problem = nil
    c.newFrom = nil
    c.queue.append(item)
    saveLocal()
    pump(id)
  }
  /// send these words now, without the text field (a suggestion, Try again)
  public func say(_ text: String, to id: ChatID) {
    conversation(id).queue.append(Queued(text: text, files: []))
    saveLocal()
    pump(id)
  }
  public func edit(_ item: Queued, in id: ChatID, to text: String) {
    let c = conversation(id)
    if let i = c.queue.firstIndex(where: { $0.id == item.id }) { c.queue[i].text = text; saveLocal() }
  }
  /// put the newest waiting message back into the text field, to change it
  public func takeBack(_ id: ChatID) {
    let c = conversation(id)
    guard let q = c.queue.popLast() else { return }
    c.draft = q.text + (c.draft.isEmpty ? "" : "\n" + c.draft)
    c.files = q.files + c.files
    saveLocal()
    rebuild()
  }
  public func unqueue(_ item: Queued, in id: ChatID) { conversation(id).queue.removeAll { $0.id == item.id }; saveLocal(); rebuild() }
  /// a message that did not arrive goes back in line, because the person says so. Nothing is sent a second time by itself
  public func sendAgain(_ m: Message, in id: ChatID) {
    let c = conversation(id)
    // why it had not gone out is over: it must not hold up the line, and no card tells of it any more
    c.problem = nil
    c.pending.removeAll { $0.id == m.id || $0.author == .oracle }
    c.show()
    c.queue.insert(Queued(id: m.id, text: m.text, files: m.files), at: 0)
    pump(id)
  }
  /// the card that told of its failure goes with it: its "Try again" would send the message before once more
  public func forget(_ m: Message, in id: ChatID) { let c = conversation(id); c.problem = nil; c.pending.removeAll { $0.id == m.id || $0.author == .oracle }; c.show(); saveLocal() }
  /// ask again after a failure: the last thing the person said
  public func retry(_ id: ChatID) {
    Task {
      let c = conversation(id)
      // asked from a list: the chat was never open
      if c.phase != .ready { await sync(id) }
      guard let m = c.messages.last(where: { $0.author == .me }) else { return }
      if m.delivery == .notSent { return sendAgain(m, in: id) }
      c.queue.append(Queued(text: m.text, files: m.files.filter { !$0.path.isEmpty }))
      saveLocal()
      pump(id)
    }
  }

  func pump(_ id: ChatID, read: Bool = false) {
    let c = conversation(id)
    guard running[id] == nil, !c.queue.isEmpty, c.problem == nil || c.rests < .now else { return }
    rebuild()
    guard connection.isOnline else { return }
    // a menu is on the pane's screen: words typed now would answer it
    if let ses = chats[id]?.session, menus[ses] != nil { return }
    // a turn of another app runs, or waits for a person, and purrbot takes no second one: the line goes out when that has ended
    // (loadStates). A pane and a group take words at any time
    if let ses = chats[id]?.session, ["work", "need"].contains(states[ses]?.state), states[ses]?.pane == nil, agents[ses] == nil { return }
    // it waited over a start, and nobody has opened the chat: what its transcript has by now was said before this
    if !read, c.phase != .ready, !id.hasPrefix("g:"), chats[id]?.session != nil {
      running[id] = Task { [weak self] in
        await self?.sync(id)
        // somebody opens it right now
        while c.syncing, c.phase != .ready { try? await Task.sleep(for: .milliseconds(100)) }
        c.show()
        self?.running[id] = nil
        self?.pump(id, read: true)
      }
      return
    }
    let items = c.queue
    c.queue = []
    onSent?()
    running[id] = Task { [weak self] in
      await self?.deliver(items, id, c)
      guard let self else { return }
      self.running[id] = nil
      self.saveLocal()
      if !c.queue.isEmpty && c.problem == nil { self.pump(id) } else { self.rebuild() }
    }
  }
  /// The person wrote to this session, or answered it, from this app (Files.written)
  func wrote(_ ses: String) { if let b = (api as? any Reaching)?.board.body("s:" + ses) { files.wrote(to: b) } }
  private func deliver(_ items: [Queued], _ id: ChatID, _ c: Conversation) async {
    let text = items.map(\.text).filter { !$0.isEmpty }.joined(separator: "\n\n")
    let attached = items.flatMap(\.files)
    let mine = items.map { q in var m = Message(id: q.id, author: .me, text: q.text, at: q.at); m.files = q.files; m.delivery = .sending; return m }
    if c.phase == .ready { let last = c.all.last { $0.author == .me }?.id ?? ""; for m in mine { c.after[m.id] = last } }
    c.pending += mine
    // each step is saved when it happens: whenever the app is closed, the next start knows where these messages are
    func now() { c.show(); saveLocal() }
    now()
    func mark(_ d: Message.Delivery) { for i in c.pending.indices where items.contains(where: { $0.id == c.pending[i].id }) { c.pending[i].delivery = d }; now() }
    func back() { c.pending.removeAll { p in items.contains { $0.id == p.id } }; c.queue = items + c.queue; now() }
    func arrived() { mark(.sent) }
    func lost(_ why: String) { c.problem = why; mark(.notSent) }

    if id.hasPrefix("g:") {
      // it takes only words: the files are named by where they lie
      let typed = text + (attached.isEmpty ? "" : (text.isEmpty ? "" : "\n\n") + "(attached: \(attached.map(\.path).joined(separator: ", ")))")
      do { try await api.post(typed, room: String(id.dropFirst(2))); arrived(); await sync(id) } catch { lost(error.localizedDescription) }
      return
    }
    guard let chat = chats[id], let cwd = chat.place?.cwd else { return lost("no folder") }
    if let ses = chat.session { halted[ses] = nil }
    if let ses = chat.session, let w = try? await api.writer(ses) {
      if w.by == "chat" { back(); try? await Task.sleep(for: .seconds(1.5)); return }
      do {
        try await api.type(text, files: attached.map(\.path), into: ses)
        if PurrError.passing.contains(c.problem ?? "") { c.problem = nil }
        arrived()
        wrote(ses)
        c.expecting = .now
        running[id] = nil
        await sync(id)
      } catch let e as PurrError where e.status == 0 { lost(e.message) } catch {
        back(); c.problem = error.localizedDescription
        if PurrError.passing.contains(error.localizedDescription) { c.rests = .now + 10; Task { [weak self] in try? await Task.sleep(for: .seconds(10.1)); self?.pump(id) } }
      }
      return
    }
    await stream(id, c, TurnRequest(prompt: text.isEmpty ? Transcript.noWords : text, cwd: cwd, sessionId: chat.session, workspace: chat.kind == .bot ? chat.team : nil,
      bot: chat.kind == .bot ? chat.bot?.split(separator: "/", maxSplits: 1).last.map(String.init) : nil, model: files.state.models[id], engine: chat.kind == .oracle ? Self.engine : nil,
      attachments: attached.isEmpty ? nil : attached.map { TurnFile(path: $0.path, mediaType: $0.mediaType) }, turnId: UUID().uuidString, queuedAt: items.first.map { $0.at.timeIntervalSince1970 * 1000 }), arrived, back, lost)
  }

  private func stream(_ id: ChatID, _ c: Conversation, _ r: TurnRequest, _ arrived: () -> Void, _ back: () -> Void, _ lost: (String) -> Void) async {
    var fold = TurnFold(id: r.turnId)
    var live = LiveTurn(id: r.turnId, since: .now, doing: Doing(.think), own: true)
    var failure: Failure?
    var ms: Double?
    var begun = false, said = false
    var flushed = Date.distantPast
    c.turn = live
    rebuild()
    func flush(_ force: Bool = false) {
      guard force || Date.now.timeIntervalSince(flushed) > 0.045 else { return }
      flushed = .now
      let was = live.doing
      live.text = fold.answer
      live.steps = fold.folded
      live.plan = fold.plan
      live.doing = fold.doing
      if c.turn != live { c.turn = live }
      if was != live.doing { setNeedsRebuild() }
    }
    do {
      for try await e in api.turn(r) {
        if !begun { begun = true; arrived() }
        switch e.type {
        case "init": if let s = e.sessionId { remember(s, for: id) }
        case "phase": if e.phase == "writing" { fold.endThinking() }
        case "thinking_delta": fold.think(e.text ?? "")
        case "delta": fold.write(e.text ?? ""); said = true
        case "assistant":
          let blocks = (e.blocks ?? []).filter { $0.type == "tool_use" || ($0.type == "text" && !said) }
          fold.add(blocks)
          if blocks.allSatisfy({ $0.type != "tool_use" }) { fold.gap() }
          said = false
          flush(true)
        case "user": fold.results((e.blocks ?? []).filter { $0.type == "tool_result" }); flush(true)
        case "approval": await loadAsks(); flush(true)
        case "approval_done": if let a = e.id { answered.insert(a) }; await loadAsks()
        case "result": ms = e.ms; if e.isError == true && failure == nil { failure = Transcript.failure(from: e.message ?? e.subtype ?? "") }
        case "error": failure = Transcript.failure(from: e.message ?? "")
        default: break
        }
        flush()
      }
    } catch let e as PurrError where e.status == 409 {
      c.turn = nil
      back()
      if e.writer == nil { c.problem = e.message } else { try? await Task.sleep(for: .seconds(1.5)); await loadStates() }
      return
    } catch {
      c.turn = nil
      if !begun { return lost(error.localizedDescription) }
      // the line broke after it began: the turn goes on without us, so follow the transcript
      c.expecting = .now
      return
    }
    if files.state.marks[id] == nil { files.update { $0.marks[id] = "" } }
    await finish(id, c, fold, failure, ms)
  }
  /// the live answer becomes a message in one step, so nothing jumps
  private func finish(_ id: ChatID, _ c: Conversation, _ fold: TurnFold, _ failure: Failure?, _ ms: Double?) async {
    // purrbot's own word for the end comes a moment later: until then the row would go on working, and what waits in line would wait on
    if let ses = chats[id]?.session {
      ended[ses] = .now
      if states[ses]?.pane == nil, states[ses]?.state == "work" { states[ses]?.state = "idle"; since[ses] = nil; doing[ses] = nil }
    }
    // it thought, did or said something: then it has the words. Otherwise (stopped at once, or Claude Code could not start) only the
    // transcript tells whether they arrived, and what did not arrive stays here as not sent
    let own = fold.message(), begun = own != nil
    if let ses = chats[id]?.session, let got = try? await transcript(ses, etag: nil) {
      let messages = await Task.detached(priority: .userInitiated) { Transcript.messages(got.messages) }.value
      let old = Set(c.all.map(\.id))
      // from the own message on: what stands before it was said while the line was away
      for m in messages[(messages.lastIndex { $0.author == .me } ?? messages.startIndex)...] where !old.contains(m.id) { c.seen[m.id] = .now }
      if let m = messages.last, m.author == .oracle, let ms { c.took[m.id] = ms / 1000 }
      c.etag = got.etag
      c.all = messages
      c.settle()
      let went = begun ? c.pending.filter { $0.delivery != .notSent }.flatMap(\.files) : []
      if !went.isEmpty, let m = messages.last(where: { $0.author == .me }) { c.sent[m.id] = went }
      // it said something, and the transcript has no answer: then Claude Code answered by itself
      if failure == nil, var m = own, !m.text.isEmpty, !messages.suffix(8).contains(where: { $0.author == .oracle && (!old.contains($0.id) || $0.text.contains(m.text)) }) {
        m.at = .now
        c.asides[messages.last?.id ?? "", default: []] += c.pending.filter { $0.author == .me && $0.delivery != .notSent } + [m]
      }
      c.pending.removeAll { $0.author == .oracle || (begun && $0.delivery != .notSent) }
      learn(ses, messages, sessions[ses]?.lastModified ?? 0)
      // nothing is left of its transcript (Claude Code deletes them after 30 days): the next try begins a new session
      if !begun, failure != nil, messages.isEmpty {
        files.update { f in f.sessions[id] = nil; if let i = f.topics.firstIndex(where: { $0.id == id }) { f.topics[i].session = nil } }
        // an open chat is held as it is when the lists come anew: it would take the dead session back from here. And a bot whose
        // session is set in purrbot would take it from there
        chats[id]?.session = nil
        gone.insert(ses)
      }
    } else if var m = fold.message() { m.at = .now; m.took = ms.map { $0 / 1000 }; c.all.append(m) }
    if !begun { for i in c.pending.indices where c.pending[i].author == .me { c.pending[i].delivery = .notSent } }
    // Claude Code ends a stopped turn with an error, and that is none
    if let failure, c.all.last?.failure == nil, !c.isStopped {
      var m = Message(id: "fail-\(fold.id)", author: .oracle, text: "", at: .now)
      m.failure = failure
      c.pending.append(m)
    }
    c.turn = nil
    c.show()
    rebuild()
    if let m = c.messages.last, m.author == .oracle { answered(id, m) }
    if open == id && isFront { markRead(id) }
  }

  /// the session a first message started
  func remember(_ s: String, for id: ChatID) {
    guard let c = chats[id], c.session != s else { return }
    files.update { f in
      if c.kind == .topic {
        if let i = f.topics.firstIndex(where: { $0.id == id }) { f.topics[i].session = s } else { f.topics.append(Topic(id: id, oracle: c.parent ?? "", title: c.name, session: s, at: Date.now.timeIntervalSince1970 * 1000)) }
      } else { f.sessions[id] = s }
    }
    // (an open chat is held on its session when the lists come anew: this is the one)
    chats[id]?.session = s
    rebuild()
    if c.kind == .topic, !c.name.isEmpty { Task { try? await Task.sleep(for: .seconds(1)); try? await api.rename(s, to: c.name) } }
  }

  /// an oracle's own chat keeps its process warm between turns, as the live Oracle Chat does (OC_NEXT_ENGINE: another, for a test)
  static let engine = ProcessInfo.processInfo.environment["OC_NEXT_ENGINE"] ?? "pool"

  /// purrbot stops a chat turn by its turn id, else by its session: so also one that another app started. In a group it
  /// stops the one who answers now; the round goes on with the next.
  public func stopTurn(_ id: ChatID) {
    let c = conversation(id)
    guard let t = c.turn, c.canStop else { return }
    if let s = c.speaks { c.cut = .init(who: s.who, from: s.from) }
    halt(c, t)
  }
  /// purrbot is told. For a speaker whose session is not known yet the wish waits in `cut`, and readRoom comes here again
  func halt(_ c: Conversation, _ t: LiveTurn) {
    guard t.own || t.stopBy != nil else { return }
    c.cut?.told = .now
    Task {
      do { try await api.stop(turn: t.own ? t.id : "", session: t.own ? chats[c.id]?.session : t.stopBy) } catch { c.cut = nil }
      guard !t.own else { return }
      try? await Task.sleep(for: .seconds(0.6))
      await sync(c.id)
    }
  }

}
