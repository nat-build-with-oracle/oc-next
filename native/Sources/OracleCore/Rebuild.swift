import Foundation

// Every row of every list, made new from what purrbot said last and what the person set. Cheap (about a hundred rows), so
// nothing is patched by hand and no row can be half old.
extension OracleStore {
  static let palette = ["#C9A227", "#3F8F6B", "#4A6FD0", "#B5702A", "#8A4F9D", "#B23A48", "#2F7F8E", "#6B7A2F", "#C2577A", "#5B6472"]
  /// the same colour for the same name, on every start
  public static func colour(_ s: String) -> String { palette[Int(s.utf8.reduce(UInt32(7)) { $0 &* 31 &+ UInt32($1) } % UInt32(palette.count))] }
  static func short(_ name: String) -> String { name.replacingOccurrences(of: #"[ -][Oo]racle$"#, with: "", options: .regularExpression) }
  static func title(_ slug: String) -> String { short(slug).split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ") }
  static func trim(_ path: String) -> String { path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path }

  func rebuild() {
    let s = files.state
    var out: [ChatID: Chat] = [:]
    var taken: Set<String> = []
    var byFolder: [String: Face] = [:]

    func finish(_ c: Chat) {
      var c = c
      if let ses = c.session {
        if c.kind != .session { taken.insert(ses) }
        let info = sessions[ses]
        c.asks = (asks[ses] ?? []) + (menus[ses].map { [$0] } ?? [])
        if let cwd = c.place?.cwd ?? info?.cwd ?? states[ses]?.cwd { c.place = Place(cwd: cwd, branch: info?.gitBranch, pane: states[ses]?.pane ?? agents[ses]?.pane, hsession: states[ses]?.hsession ?? agents[ses]?.hsession) }
        if let m = info?.lastModified { c.at = Date(timeIntervalSince1970: m / 1000) }
        c.last = c.last ?? lasts[ses]?.last
        c.state = state(of: ses, failed: c.last?.failed == true)
      }
      if let live = conversations[c.id] {
        c.queued = live.queue.count
        if let t = live.turn { c.state = c.asks.isEmpty ? .working(t.name.map { Doing(.write, detail: $0) } ?? t.doing, since: t.since) : .needsYou }
        if let m = live.messages.last(where: { $0.author == .me }), live.turn != nil || !live.pending.isEmpty { c.last = LastLine(id: "mine·" + m.id, author: .me, text: Transcript.oneLine(Transcript.plain(m.text))) }
      }
      if !c.asks.isEmpty { c.state = .needsYou }
      c.pinned = s.pinned.contains(c.id)
      c.muted = s.muted.contains(c.id)
      if let l = c.last, l.author != .me, let mark = s.marks[c.id] { c.unread = mark != l.id && !c.state.isWorking }
      if c.unread {
        let ids = c.session.flatMap { lasts[$0]?.ids } ?? []
        c.news = max(1, ids.lastIndex { s.marks[c.id]?.hasPrefix($0) == true }.map { ids.count - 1 - $0 } ?? 1)
      }
      if open != c.id, let d = conversations[c.id]?.draft, !d.isEmpty { c.draft = Transcript.oneLine(d, 80) }
      if let f = s.faces[c.id] { c.face = f }
      out[c.id] = c
    }

    for o in contacts {
      let face = Face(emoji: o.emoji ?? "✦", color: o.color ?? Self.colour(o.id), image: files.picture(o.id))
      byFolder[Self.trim(o.cwd)] = face
      var c = Chat(id: o.id, kind: .oracle, name: Self.short(o.name), face: face, about: o.blurb)
      c.session = o.session ?? s.sessions[o.id]
      // a list this device made follows the newest work in a folder, but never under the hands of somebody who writes there
      if !hasOwnList, isHeld(o.id), let now = chats[o.id]?.session { c.session = now }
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
    for i in jobs.indices where jobs[i].session == nil && jobs[i].state == .doing { if let s = early(task: jobs[i].id) { jobs[i].session = s } }
    let elsewhere = Set(rooms.flatMap { ($0.sessions ?? [:]).values }).union(jobs.compactMap(\.session)).union(rooms.compactMap { speaker($0) })
    var folders = Dictionary(contacts.map { (Self.trim($0.cwd), $0.id) }, uniquingKeysWith: { a, _ in a })
    var teams: [Team] = []
    for t in teamRows {
      var members: [ChatID] = []
      var names: [ChatID: String] = [:]
      for b in (t.bots ?? []).sorted(by: { ($0.chief == true ? 0 : 1, $0.name) < ($1.chief == true ? 0 : 1, $1.name) }) {
        let bot = "b:\(t.id)/\(b.id)", folder = b.cwd.map(Self.trim)
        // an oracle of the list that is also in a team: one chat, not two. Another name in its folder is somebody else
        if let o = folder.flatMap({ folders[$0] }), names[o] ?? b.name == b.name {
          names[o] = b.name
          alias[bot] = o
          if out[o]?.bot == nil { out[o]?.bot = bot; out[o]?.team = t.id; out[o]?.leads = b.chief == true }
          if !members.contains(o) { members.append(o) }
          continue
        }
        // in a list this device made the folder names the chat, so it stays the same one when somebody works there by hand
        var id = bot
        if !hasOwnList, let folder, folders[folder] == nil { id = People.id(folder); folders[folder] = id; names[id] = b.name; alias[bot] = id }
        members.append(id)
        let look = folder.flatMap { looks[$0] }
        var c = Chat(id: id, kind: .bot, name: Self.title(b.name), face: Face(emoji: String(Self.title(b.name).prefix(1)), color: look?.color ?? Self.colour(b.name), image: files.picture(id)), about: b.title)
        c.bot = bot
        c.team = t.id
        c.leads = b.chief == true
        c.session = s.sessions[id] ?? b.mainSession ?? sessions.values.filter { $0.tag == "purrbot:\(t.id):\(b.id)" && !elsewhere.contains($0.sessionId) }.max { $0.lastModified < $1.lastModified }?.sessionId
        c.place = b.cwd.map { Place(cwd: $0) }
        finish(c)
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
        return LastLine(id: l.id, author: me ? .me : .oracle, name: who, text: Transcript.oneLine(Transcript.plain(l.text)))
      }
      c.at = Date(timeIntervalSince1970: (last?.at ?? r.createdAt) / 1000)
      if let busy = r.busy {
        let start = since[c.id] ?? .now
        since[c.id] = start
        c.state = .working(Doing(.write, detail: members.first { $0.id == busy }?.name), since: start)
      } else { since[c.id] = nil }
      finish(c)
    }
    // what else runs on this Mac: agents in panes, and any session that waits for a person
    taken.formUnion(elsewhere)
    for ses in Set(agents.keys).union(states.keys).union(asks.keys).union(menus.keys) where !taken.contains(ses) && !ses.isEmpty {
      let st = states[ses], a = agents[ses], info = sessions[ses]
      // a turn in a session nothing is known about yet (a group's or a task's first round): no name, no folder, nothing
      // to open. It shows in its group or task; here only once it waits for a person.
      if a == nil, st?.pane == nil, info == nil, st?.cwd == nil, asks[ses] == nil, menus[ses] == nil { continue }
      let cwd = st?.cwd ?? a?.cwd ?? info?.cwd ?? ""
      let bot = st?.bot.map(Self.short) ?? Self.title((Place(cwd: cwd).folder as NSString).lastPathComponent)
      let said = [info?.title, st?.title, a?.title].compactMap { $0 }.first { !$0.isEmpty } ?? ""
      var c = Chat(id: "s:\(ses)", kind: .session, name: said.isEmpty ? bot : Transcript.oneLine(said, 60), face: byFolder[Self.trim(cwd)] ?? Face(emoji: String(bot.prefix(1)), color: Self.colour(bot)), about: bot)
      c.session = ses
      c.place = Place(cwd: cwd)
      finish(c)
    }
    if out != chats { chats = out }
    if teams != self.teams { self.teams = teams }
    firstMarks()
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
    case "work": return .working(doing[ses] ?? Doing(.think), since: since[ses] ?? .now)
    case "idle": return failed ? .failed : .awake
    default: return failed ? .failed : agents[ses] != nil ? .awake : .asleep
    }
  }
}
