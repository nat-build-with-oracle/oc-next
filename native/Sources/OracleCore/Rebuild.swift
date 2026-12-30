import Foundation

// Every row of every list, made new from what purrbot said last and what the person set. Cheap (about a hundred rows), so
// nothing is patched by hand and no row can be half old.
extension OracleStore {
  nonisolated static let palette = ["#C9A227", "#3F8F6B", "#4A6FD0", "#B5702A", "#8A4F9D", "#B23A48", "#2F7F8E", "#6B7A2F", "#C2577A", "#5B6472"]
  /// the same colour for the same name, on every start; the next one when somebody beside it wears that already
  nonisolated public static func colour(_ s: String, not worn: Set<String> = []) -> String {
    let at = Int(s.utf8.reduce(UInt32(7)) { $0 &* 31 &+ UInt32($1) } % UInt32(palette.count))
    return palette.indices.lazy.map { palette[(at + $0) % palette.count] }.first { !worn.contains($0) } ?? palette[at]
  }
  nonisolated static func short(_ name: String) -> String { name.replacingOccurrences(of: #"[ -][Oo]racle$"#, with: "", options: .regularExpression) }
  nonisolated public static func title(_ slug: String) -> String { short(slug).split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ") }
  static func trim(_ path: String) -> String { path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path }

  func rebuild() {
    let s = files.state
    var out: [ChatID: Chat] = [:]
    var taken: Set<String> = []
    var byFolder: [String: Face] = [:]
    // A running session's own row that somebody has open stays what it is until they leave it. Meanwhile its session may have become an
    // oracle's newest work, a topic's, a group's, or it has ended: the page would go from under their eyes, and with it what they write.
    // Words that were never sent keep a row too, where there is no other chat they could go to (`moveIn`)
    let used = Set(conversations.keys).union([open].compactMap { $0 }).union(shown).filter { $0.hasPrefix("s:") && $0 != "s:" && ($0 == open || isHeld($0)) }
    let kept = Set(used.map { String($0.dropFirst(2)) }), held = kept.filter { chats["s:\($0)"] != nil && isInUse("s:\($0)") }

    /// what waits in one session: requests, and a question on its pane's screen
    func all(_ ses: String) -> [Ask] { (asks[ses] ?? []) + (menus[ses].map { [$0] } ?? []) }
    func waiting(_ ses: String) -> [Ask] { held.contains(ses) ? [] : all(ses) }
    func byTime(_ a: Ask, _ b: Ask) -> Bool { (a.at, a.id) < (b.at, b.id) }
    func finish(_ c: Chat) {
      var c = c
      let isRow = c.kind == .session
      if !isRow, let ses = c.session, held.contains(ses) { c.session = chats[c.id]?.session }
      if let ses = c.session {
        if !isRow { taken.insert(ses) }
        let info = sessions[ses]
        c.asks = isRow ? all(ses) : waiting(ses)
        if let cwd = c.place?.cwd ?? info?.cwd ?? states[ses]?.cwd { c.place = Place(cwd: cwd, branch: info?.gitBranch, pane: states[ses]?.pane ?? agents[ses]?.pane, hsession: states[ses]?.hsession ?? agents[ses]?.hsession) }
        if let m = info?.lastModified { c.at = Date(timeIntervalSince1970: m / 1000) }
        c.last = c.last ?? lasts[ses]?.last
        if isRow, readsRows, let l = lasts[ses] {
          c.hand = l.hand.map { Date(timeIntervalSince1970: $0 / 1000) }
          c.direct = l.direct.map { Date(timeIntervalSince1970: $0 / 1000) }
          c.answer = l.answer
          if let at = l.at { c.at = Date(timeIntervalSince1970: at / 1000) }
        }
        c.state = state(of: ses, failed: c.last?.failed == true)
      } else if running[c.id] != nil, let at = c.place?.cwd {
        // its first turn, and purrbot has no id for the session yet
        c.asks += waiting("").filter { $0.cwd.map(Self.trim) == Self.trim(at) }
      }
      if let live = conversations[c.id] {
        c.queued = live.queue.count
        if let t = live.turn { c.state = c.asks.isEmpty ? .working(t.name.map { Doing(.write, detail: $0) } ?? t.doing, since: t.since) : .needsYou }
        if let m = live.messages.last(where: { $0.author == .me }), live.turn != nil || !live.pending.isEmpty { c.last = LastLine(id: "mine·" + m.id, author: .me, text: Transcript.line(m)) }
      }
      if !c.asks.isEmpty { c.state = .needsYou }
      c.pinned = s.pinned.contains(c.id)
      c.muted = s.muted.contains(c.id)
      if let l = c.last, l.author != .me, let mark = s.marks[c.id] { c.unread = mark != l.id && !c.state.isWorking }
      // agents talk to each other all day: news is only what answers the person
      if c.unread, isRow, readsRows, let l = c.session.flatMap({ lasts[$0] }), let mark = s.marks[c.id] {
        let ids = l.ids ?? [], read = ids.lastIndex { mark.hasPrefix($0) }, reply = l.reply.flatMap { r in ids.lastIndex(of: r) }
        c.unread = reply.map { $0 > read ?? -1 || ($0 == read && $0 == ids.count - 1) } ?? false
      }
      if c.unread {
        let ids = c.session.flatMap { lasts[$0]?.ids } ?? []
        c.news = max(1, ids.lastIndex { s.marks[c.id]?.hasPrefix($0) == true }.map { ids.count - 1 - $0 } ?? 1)
      }
      if open != c.id, let d = conversations[c.id]?.draft, !d.isEmpty { c.draft = Transcript.oneLine(d, 80) }
      if let f = s.faces[c.id] { c.face = f }
      out[c.id] = c
    }

    // A list this device made follows the newest work in a folder, and a team's bot its newest talk, but never under the hands of somebody
    // who writes there. What is newer then has a row of its own until the chat may take it: work that one has just allowed must not vanish
    var next: Set<String> = []
    func stay(_ c: inout Chat) {
      guard isHeld(c.id), let now = chats[c.id]?.session else { return }
      if let new = c.session, new != now, let a = sessions[new]?.lastModified, let b = sessions[now]?.lastModified, a > b { next.insert(new) }
      c.session = now
    }
    for o in contacts {
      let face = Face(emoji: o.emoji ?? "✦", color: o.color ?? Self.colour(o.id), image: files.picture(o.id))
      byFolder[Self.trim(o.cwd)] = face
      var c = Chat(id: o.id, kind: .oracle, name: Self.short(o.name), face: face, about: o.blurb)
      c.session = o.session ?? s.sessions[o.id]
      if !hasOwnList { stay(&c) }
      c.place = Place(cwd: o.cwd)
      finish(c)
    }
    let mine = s.topics
    let imported = oldTopics.filter { t in !mine.contains { $0.id == "\(t.oracle)~\(t.id)" } }.map { Topic(id: "\($0.oracle)~\($0.id)", oracle: $0.oracle, title: $0.title, session: $0.session, at: $0.at ?? 0) }
    for t in mine + imported where !s.hidden.contains(t.id) {
      guard let o = out[t.oracle] else { continue }
      var c = Chat(id: t.id, kind: .topic, name: t.title, parent: t.oracle, face: s.faces[t.oracle] ?? o.face, about: o.name)
      c.session = t.session
      c.place = o.place.map { Place(cwd: $0.cwd) }
      c.at = Date(timeIntervalSince1970: t.at / 1000)
      finish(c)
    }
    alias = [:]
    // sessions a group's round or a task runs in: they are that group's or task's, never a chat of their own
    let errands = sessions.values.filter(\.isErrand)
    if jobs.contains(where: { $0.session == nil && $0.state != .todo }) {
      let of = Dictionary(errands.compactMap { e in e.task.map { ($0, e) } }, uniquingKeysWith: { $0.lastModified > $1.lastModified ? $0 : $1 })
      for i in jobs.indices where jobs[i].session == nil && jobs[i].state != .todo { jobs[i].session = of[jobs[i].id]?.sessionId }
    }
    let elsewhere = Set(rooms.flatMap { ($0.sessions ?? [:]).values }).union(jobs.compactMap(\.session)).union(errands.map(\.sessionId))
    var folders = Dictionary(contacts.map { (Self.trim($0.cwd), $0.id) }, uniquingKeysWith: { a, _ in a })
    var teams: [Team] = []
    /// whose a session is that purrbot began for a team's bot, by the mark it gives it
    var tagged: [String: ChatID] = [:]
    for t in teamRows {
      var members: [ChatID] = []
      var names: [ChatID: String] = [:]
      // the colours of this team: without a picture, colour and letter are all that tells its oracles apart
      var worn = Set((t.bots ?? []).compactMap { b in b.cwd.map(Self.trim).flatMap { looks[$0]?.color ?? folders[$0].flatMap { out[$0]?.face.color } } })
      for b in (t.bots ?? []).sorted(by: { ($0.chief == true ? 0 : 1, $0.name) < ($1.chief == true ? 0 : 1, $1.name) }) {
        let bot = "b:\(t.id)/\(b.id)", folder = b.cwd.map(Self.trim)
        // an oracle of the list that is also in a team: one chat, not two. Another name in its folder is somebody else
        if let o = folder.flatMap({ folders[$0] }), names[o] ?? b.name == b.name {
          names[o] = b.name
          alias[bot] = o
          tagged["purrbot:\(t.id):\(b.id)"] = o
          if out[o]?.bot == nil { out[o]?.bot = bot; out[o]?.team = t.id; out[o]?.leads = b.chief == true }
          if !members.contains(o) { members.append(o) }
          continue
        }
        // in a list this device made the folder names the chat, so it stays the same one when somebody works there by hand
        var id = bot
        if !hasOwnList, let folder, folders[folder] == nil { id = People.id(folder); folders[folder] = id; names[id] = b.name; alias[bot] = id }
        members.append(id)
        tagged["purrbot:\(t.id):\(b.id)"] = id
        let look = folder.flatMap { looks[$0] }
        var c = Chat(id: id, kind: .bot, name: Self.title(b.name), face: Face(emoji: String(Self.title(b.name).prefix(1)), color: look?.color ?? Self.colour(b.name, not: worn), image: files.picture(id)), about: b.title)
        c.bot = bot
        c.team = t.id
        c.leads = b.chief == true
        c.session = s.sessions[id] ?? b.mainSession.flatMap { gone.contains($0) ? nil : $0 } ?? sessions.values.filter { $0.tag == "purrbot:\(t.id):\(b.id)" && !elsewhere.contains($0.sessionId) }.max { $0.lastModified < $1.lastModified }?.sessionId
        stay(&c)
        c.place = b.cwd.map { Place(cwd: $0) }
        finish(c)
        if let f = out[id]?.face { worn.insert(f.color) }
      }
      teams.append(Team(id: t.id, name: t.name, brief: t.teams?.compactMap(\.brief).first, bots: members))
    }
    for r in rooms where !s.hidden.contains("g:\(r.id)") {
      let members = r.members.map { m in
        let bot = "b:\(r.workspace)/\(m)"
        let b = out[alias[bot] ?? bot]
        return Member(id: m, name: b?.name ?? Self.title(m), face: b?.face ?? Face(emoji: String(m.prefix(1)).uppercased(), color: Self.colour(m)))
      }
      var c = Chat(id: "g:\(r.id)", kind: .group, name: r.name, face: members.first?.face ?? Face(emoji: "#", color: Self.colour(r.id)))
      c.members = members
      c.team = r.workspace
      let last = r.last ?? r.messages?.last
      c.last = last.map { l in
        let me = l.from == "you"
        let who = me ? nil : (members.first { $0.id == l.from }?.name ?? l.name)
        let halted = s.stopped.contains(l.id), failed = l.error == true && !halted
        var m = Message(id: l.id, author: me ? .me : .oracle, text: halted ? Transcript.soFar(l.text) : failed ? Transcript.reason(l.text) : l.text)
        if halted, m.text.isEmpty { m.text = Self.stoppedWords(false) }
        if me { m.files = Transcript.named(in: &m.text, l.id) }
        return LastLine(id: l.id, author: m.author, name: who, text: Transcript.line(m), failed: failed)
      }
      c.at = Date(timeIntervalSince1970: (last?.at ?? r.createdAt) / 1000)
      if let busy = r.busy {
        let start = since[c.id] ?? last.map { Date(timeIntervalSince1970: $0.at / 1000) } ?? .now
        since[c.id] = start
        c.state = .working(Doing(.write, detail: members.first { $0.id == busy }?.name), since: start)
      } else { since[c.id] = nil }
      // each of its oracles asks in a session of its own, but the person waits for the round here
      var rounds = r.sessions ?? [:]
      if let who = r.busy, rounds[who] == nil { rounds[who] = speaker(r) }
      c.asks = rounds.flatMap { who, ses in waiting(ses).map { var a = $0; a.from = members.first { $0.id == who }?.name ?? who; return a } }.sorted(by: byTime)
      finish(c)
    }
    // the same for a task: its request stands with the oracle that works on it
    for j in jobs {
      let id = alias[j.bot] ?? j.bot, there = j.session.map(waiting) ?? []
      guard !there.isEmpty, out[id] != nil else { continue }
      out[id]!.asks = (out[id]!.asks + there.map { var a = $0; a.job = j.title; return a }).sorted(by: byTime)
      out[id]!.state = .needsYou
    }
    // what else runs on this Mac: agents in panes, and whatever waits for a person and stands nowhere yet (its group is hidden, its
    // task is not known): a request that nobody sees holds an oracle up for a quarter of an hour
    taken.formUnion(elsewhere)
    // Whose a session is by now. It may have had a row of its own before: that id stands in notifications, and as the chat of last time
    for r in rooms { for ses in (r.sessions ?? [:]).values { alias["s:\(ses)"] = "g:\(r.id)" } }
    for j in jobs { if let ses = j.session { alias["s:\(ses)"] = alias[j.bot] ?? j.bot } }
    for c in out.values { if let ses = c.session { alias["s:\(ses)"] = c.id } }
    let homeless = kept.filter { alias["s:\($0)"].flatMap { out[$0] } == nil }
    let placed = Set(out.values.flatMap(\.asks).map(\.id))
    // one that was opened here and has an answer since then that nobody has read stays until somebody has
    let news = chats.values.compactMap { $0.kind == .session && $0.unread ? $0.session : nil }
    for ses in Set(agents.keys).union(states.keys).union(asks.keys).union(menus.keys).union(kept).union(next).union(news) {
      let left = all(ses).filter { !placed.contains($0.id) }, was = held.contains(ses) ? chats["s:\(ses)"] : nil
      guard !left.isEmpty || was != nil || homeless.contains(ses) || !(taken.contains(ses) || ses.isEmpty) else { continue }
      let st = states[ses], a = agents[ses], info = sessions[ses]
      // a turn in a session nothing is known about yet (a group's or a task's first round): no name, no folder, nothing
      // to open. It shows in its group or task; here only once it waits for a person.
      if a == nil, st?.pane == nil, info == nil, st?.cwd == nil, left.isEmpty, was == nil { continue }
      let cwd = st?.cwd ?? a?.cwd ?? info?.cwd ?? left.first?.cwd ?? was?.place?.cwd ?? ""
      // called as it is in the list; purrbot knows only the folder's name
      let own = (info?.tag.flatMap { tagged[$0] } ?? folders[Self.trim(cwd)]).flatMap { out[$0] }
      let bot = own?.name ?? st?.bot.map(Self.short) ?? was?.about ?? Self.title((Place(cwd: cwd).folder as NSString).lastPathComponent)
      let said = [info?.title, st?.title, a?.title].compactMap { $0 }.first { !$0.isEmpty } ?? ""
      var c = Chat(id: "s:\(ses)", kind: .session, name: said.isEmpty ? was?.name ?? bot : Transcript.oneLine(said, 60), face: own?.face ?? byFolder[Self.trim(cwd)] ?? Face(emoji: String(bot.prefix(1)), color: Self.colour(bot)), about: bot)
      if ses.isEmpty { c.asks = left } else { c.session = ses }
      c.place = Place(cwd: cwd)
      finish(c)
    }
    if out != chats { chats = out }
    if teams != self.teams { self.teams = teams }
    firstMarks()
    if moveIn() { return rebuild() }
    if isListed, !hasOwnList, Set(chats.values.filter { $0.kind != .session }.compactMap(\.session)) != onDisk { keepLists() }
  }
  /// The session of a row has a chat now, and nobody looks at the row any more: what was written there goes along, how far it was
  /// read, and what was loaded. The same for words to a team's bot that is an oracle of the list by now. True when something came
  private func moveIn() -> Bool {
    let f = files.state, read = chats.values.filter { $0.kind != .session && $0.session.map { f.marks["s:\($0)"] != nil || f.models["s:\($0)"] != nil } == true }
    if !read.isEmpty {
      files.update { f in
        for c in read {
          let old = "s:\(c.session!)"
          if let m = f.marks.removeValue(forKey: old) { f.marks[c.id] = m }
          if let m = f.models.removeValue(forKey: old) { f.models[c.id] = m }
        }
      }
    }
    var came = false
    for (id, a) in conversations where chats[id] == nil && !isInUse(id) {
      guard let c = chat(id) else { continue }
      conversations[id] = nil
      conversation(c.id).take(from: a, whole: id == "s:" + (c.session ?? ""))
      came = true
      Task { if a.phase != .ready { await sync(c.id) }; pump(c.id) }
    }
    if came { saveLocal() }
    return came || !read.isEmpty
  }

  /// a chat seen for the first time starts as read: its past is not news
  private func firstMarks() {
    let fresh = chats.values.filter { files.state.marks[$0.id] == nil && $0.last != nil && $0.kind != .session }
    guard !fresh.isEmpty else { return }
    files.update { s in for c in fresh where s.marks[c.id] == nil { s.marks[c.id] = c.last!.id } }
  }

  private func state(of ses: String, failed: Bool) -> ChatState {
    switch states[ses]?.state {
    case "need": return .needsYou
    case "work" where (halted[ses]?.timeIntervalSinceNow ?? -99) > -15: return .awake
    case "work": return .working(doing[ses] ?? Doing(.think), since: since[ses] ?? .now)
    case "idle": return failed ? .failed : .awake
    default: return failed ? .failed : agents[ses] != nil ? .awake : .asleep
    }
  }
}
