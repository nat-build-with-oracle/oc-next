import Foundation

// What a person does around a chat. Each is one call; the lists follow by themselves.
extension OracleStore {
  // ── marks ──
  public func markRead(_ id: ChatID) {
    guard let l = chats[id]?.last, l.author != .me, files.state.marks[id] != l.id else { return }
    files.update { $0.marks[id] = l.id }
    rebuild()
    onRead?(id)
    if let ses = chats[id]?.session { onRead?("s:\(ses)") }
  }
  public func markUnread(_ id: ChatID) { files.update { $0.marks[id] = "" }; rebuild() }
  public func toggle(pin id: ChatID) { files.update { s in if let i = s.pinned.firstIndex(of: id) { s.pinned.remove(at: i) } else { s.pinned.append(id) } }; rebuild() }
  public func toggle(mute id: ChatID) { files.update { s in if let i = s.muted.firstIndex(of: id) { s.muted.remove(at: i) } else { s.muted.append(id) } }; rebuild() }

  // ── topics ──
  /// a new, separate chat with an oracle. Its session starts with the first message, which also names it when `name` is empty.
  @discardableResult public func newTopic(with oracle: ChatID, name: String = "") -> ChatID {
    let id = "\(oracle)~\(String(UInt64.random(in: 1_000_000...99_999_999), radix: 36))"
    files.update { $0.topics.append(Topic(id: id, oracle: oracle, title: name, session: nil, at: Date.now.timeIntervalSince1970 * 1000)); $0.marks[id] = "" }
    rebuild()
    return id
  }
  public func rename(_ id: ChatID, to name: String) {
    guard let c = chats[id], c.kind == .topic, !name.isEmpty else { return }
    files.update { s in
      if let i = s.topics.firstIndex(where: { $0.id == id }) { s.topics[i].title = name }
      else { s.topics.append(Topic(id: id, oracle: c.parent ?? "", title: name, session: c.session, at: (c.at ?? .now).timeIntervalSince1970 * 1000)) }
    }
    rebuild()
    if let s = c.session { Task { try? await api.rename(s, to: name) } }
  }
  /// take a topic or a group off the list; its session stays in purrbot. undo: unhide
  public func hide(_ id: ChatID) { files.update { if !$0.hidden.contains(id) { $0.hidden.append(id) } }; if open == id { open = chats[id]?.parent }; rebuild() }
  public func unhide(_ id: ChatID) { files.update { $0.hidden.removeAll { $0 == id } }; rebuild() }

  // ── looks ──
  public func setFace(_ face: Face?, for id: ChatID) { files.update { $0.faces[id] = face }; rebuild() }
  public func setPicture(_ from: URL, for id: ChatID) {
    guard let c = chats[id], let kept = files.keepPicture(from, for: id) else { return }
    setFace(Face(emoji: c.face.emoji, color: c.face.color, image: kept), for: id)
  }

  // ── groups and tasks ──
  /// a group with 2 or more oracles of one team
  public func newGroup(team: String, members: [ChatID], name: String) async throws -> ChatID {
    let ids = members.compactMap { m in (m.hasPrefix("b:\(team)/") ? m : alias.first { $0.value == m && $0.key.hasPrefix("b:\(team)/") }?.key)?.split(separator: "/", maxSplits: 1).last.map(String.init) }
    let r = try await api.newRoom(team: team, members: ids, name: name)
    await loadRooms(nil)
    return "g:\(r.id)"
  }
  /// everyone who can take a task: a team's bots, and oracles that are in a team
  public var workers: [Chat] { chats.values.filter { $0.bot != nil }.sorted { $0.name < $1.name } }
  public func newJob(for worker: ChatID, title: String, detail: String, run: Bool) async throws {
    // an oracle of the contact list that is also in a team is one chat with two names
    guard let c = chats[worker] ?? alias[worker].flatMap({ chats[$0] }), let team = c.team, let bot = c.bot?.split(separator: "/", maxSplits: 1).last else { throw PurrError(status: 0, message: "not in a team") }
    _ = try await api.newTask(team: team, bot: String(bot), title: title, detail: detail, run: run)
    await loadJobs()
  }
  public func run(_ job: Job) { files.update { $0.stopped.removeAll { $0 == job.id } }; Task { try? await api.runTask(job.id); await loadJobs() } }
  /// a task is a chat turn in a session of its own: purrbot stops it by that session. The task then ends as done, with
  /// the words written so far, or as failed when there are none.
  public func stop(_ job: Job) {
    guard let s = jobs.first(where: { $0.id == job.id })?.session, job.state == .doing else { return }
    files.update { $0.stopped = $0.stopped.suffix(200).filter { $0 != job.id } + [job.id] }
    Task { try? await api.stop(turn: "", session: s); try? await Task.sleep(for: .seconds(0.6)); await loadJobs() }
  }

  // ── files ──
  /// put a file into the text field: it shows at once and uploads behind
  public func attach(_ urls: [URL], to id: ChatID) { for u in urls { attach(u.lastPathComponent, u, to: id) { u } } }
  /// A file that is still on its way to this device (a photo out of iCloud): it shows at once, and the message waits for it.
  /// The last word of `fetch` is where it lies then, or nil when it could not be had.
  public func attach(_ name: String, to id: ChatID, from fetch: @escaping @Sendable () async -> URL?) { attach(name, nil, to: id, fetch) }
  private func attach(_ name: String, _ local: URL?, to id: ChatID, _ fetch: @escaping @Sendable () async -> URL?) {
    let c = conversation(id)
    guard c.files.count < 10 else { c.problem = PurrError.tooMany.message; return }
    // what was wrong with the last one is over with the next
    c.problem = nil
    let a = Attachment(name: name, path: "", mediaType: Transcript.mediaType(name), local: local)
    c.files.append(a)
    /// nil: the person took it out again
    func at() -> Int? { c.files.firstIndex { $0.id == a.id } }
    Task {
      do {
        guard let u = await fetch() else { throw PurrError.unreadable }
        if let i = at() {
          let type = Transcript.mediaType(u.lastPathComponent)
          (c.files[i].local, c.files[i].name, c.files[i].mediaType) = (u, u.lastPathComponent, type)
          let r = try await upload(u, type) { at() != nil }
          if let i = at() { c.files[i].path = r.path; c.files[i].mediaType = r.mediaType ?? type }
        }
      } catch { if let i = at() { c.files.remove(at: i); c.sendsWhenUp = false; c.problem = error.localizedDescription } }
      if c.sendsWhenUp, !c.isUploading { send(id) }
    }
  }

  /// Without a connection a file waits, like a message does, and goes up when there is one again
  private func upload(_ u: URL, _ type: String, wanted: () -> Bool) async throws -> WireUpload {
    var tries = 0
    while true {
      do { return try await api.upload(u, name: u.lastPathComponent, mediaType: type) } catch let e as PurrError where e == .noConnection && tries < 3 && isRunning && wanted() {
        repeat { try await Task.sleep(for: .seconds(1)) } while !connection.isOnline && isRunning && wanted()
        // a line that is there and still takes nothing: say so in the end
        tries = connection.isOnline ? tries + 1 : 0
      }
    }
  }

  // ── the session behind a chat ──
  public func model(of id: ChatID) -> String? { files.state.models[id] }
  /// from the next message on
  public func setModel(_ model: String?, for id: ChatID) { files.update { $0.models[id] = model == "default" ? nil : model }; rebuild() }
  public func health(_ id: ChatID) async -> Health? {
    guard let s = chats[id]?.session, let h = try? await api.health(s) else { return nil }
    var out = Health(level: h.level)
    for k in h.checks {
      switch k.key {
      case "context":
        out.used = k.vars?["used"].flatMap { Int($0) }
        out.window = k.vars?["window"].flatMap { Int($0) }
        out.context = k.vars?["pct"].flatMap { Double($0) }.map { $0 / 100 }
      case "quota": out.limit = k.level == "ok" ? nil : k.text
      case "login": out.login = k.level == "ok" ? nil : k.text
      default: break
      }
    }
    out.model = (try? await api.status(s))?.model
    return out
  }
  /// keep it awake in a herdr pane, so it answers faster and keeps its place
  public func wake(_ id: ChatID) async throws { if let s = chats[id]?.session { try await api.wake(s); await loadStates() } }
  /// close its pane; the chat stays, and the next message wakes it for one turn
  public func sleep(_ id: ChatID) async throws { if let s = chats[id]?.session { try await api.sleep(s); await loadStates() } }
}
