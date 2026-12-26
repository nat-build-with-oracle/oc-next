import Foundation

/// Who is in the list when this device has no list of its own: a phone, or a Mac that never had the older Oracle Chat.
/// Every folder one worked in lately is an oracle. Whoever has three or more folders called "something-oracle" keeps
/// oracles by that name: then the other folders stay out, and their running sessions show below the list as before.
@MainActor enum People {
  static let most = 40
  /// keep: chats somebody uses here stay, whatever else is newer. aside: the sessions of topics, each a chat of its own
  static func contacts(_ sessions: [WireSession], looks: [String: WireLook] = [:], aside: Set<String> = [], keep: (ChatID) -> Bool = { _ in false }) -> [WireContact] {
    var newest: [String: WireSession] = [:]
    // a session of a worktree makes its folder known, and so does a topic, but neither is that folder's own chat
    func isOwn(_ s: WireSession, _ folder: String) -> Bool { OracleStore.trim(s.cwd ?? "") == folder && !aside.contains(s.sessionId) }
    for s in sessions {
      // a team's bot has a chat of its own; a throw-away folder is nobody
      guard s.tag?.hasPrefix("purrbot:") != true, let cwd = s.cwd.map(OracleStore.trim), let folder = repo(cwd), !folder.isEmpty, !isScratch(folder) else { continue }
      let own = isOwn(s, folder)
      if let had = newest[folder], isOwn(had, folder), !own || had.lastModified >= s.lastModified { continue }
      if own || newest[folder] == nil { newest[folder] = s }
    }
    var all = newest.sorted { $0.value.lastModified > $1.value.lastModified }
    if all.count(where: { $0.key.hasSuffix("-oracle") }) >= 3 { all = all.filter { $0.key.hasSuffix("-oracle") || keep(id($0.key)) } }
    all = all.prefix(most) + all.dropFirst(most).filter { keep(id($0.key)) }
    return all.map { folder, s in
      let last = (folder as NSString).lastPathComponent, look = looks[folder]
      return WireContact(id: id(folder), name: look?.name ?? OracleStore.title(last), emoji: String(OracleStore.title(look?.name ?? last).prefix(1)), color: look?.color, cwd: folder,
        session: isOwn(s, folder) ? s.sessionId : nil, blurb: nil)
    }
  }
  /// One folder is one chat with one id, for good. It says nothing about what else there is: two folders of one name differ,
  /// and neither changes when the other appears or when a team takes one of them in.
  static func id(_ folder: String) -> ChatID {
    plain((folder as NSString).lastPathComponent) + "." + sum(folder)
  }
  /// a few letters that stand for a text, the same on every start
  nonisolated static func sum(_ s: String) -> String { String(s.utf8.reduce(UInt32(2_166_136_261)) { ($0 ^ UInt32($1)) &* 16_777_619 }, radix: 36) }
  /// a worktree belongs to its repo. nil: a worktree whose repo cannot be told from its path
  static func repo(_ cwd: String) -> String? {
    if cwd.contains("/.herdr/worktrees/") { return nil }
    for mark in ["/.claude/worktrees/", "/wt/"] { if let r = cwd.range(of: mark) { return String(cwd[..<r.lowerBound]) } }
    return cwd
  }
  private static func isScratch(_ p: String) -> Bool { ["/tmp", "/private/", "/var/", "/opt/tmp"].contains { p.hasPrefix($0) } }
  /// an id goes into file names and into "oracle~topic"
  private static func plain(_ s: String) -> String {
    String((s.hasSuffix("-oracle") ? String(s.dropLast(7)) : s).lowercased().map { $0.isASCII && ($0.isLetter || $0.isNumber) || $0 == "_" ? $0 : "-" })
  }
}

extension OracleStore {
  /// a chat in use here: it stays in the list and on its session, whatever is newer in its folder
  func isHeld(_ id: ChatID) -> Bool { (id != arriving && (id == open || id.hasPrefix("s:") && shown.contains(id))) || running[id] != nil || conversations[id].map { !$0.draft.isEmpty || !$0.files.isEmpty || !$0.queue.isEmpty || !$0.pending.isEmpty || $0.turn != nil } == true }
  /// a running session's own row: open, or this app is at work there. What is only written goes along when its session gets a chat
  func isInUse(_ id: ChatID) -> Bool { id == open || shown.contains(id) || running[id] != nil || conversations[id]?.isUploading == true }
  /// who is in the list, from the sessions purrbot knows
  func people(_ rows: [WireSession]) -> [WireContact] {
    let bots = Set(teamRows.flatMap { $0.bots ?? [] }.compactMap { $0.cwd.map(Self.trim) })
    let elsewhere = Set(rooms.flatMap { ($0.sessions ?? [:]).values } + jobs.compactMap(\.session))
    // a team's bot becomes an oracle of the list when somebody works in its folder by hand. Not while it is talked to here,
    // and not by a session of its own: purrbot marks a bot's new session as the bot's only when its first turn has ended
    let byHand = rows.filter { s in
      guard let at = s.cwd.map(Self.trim), let folder = People.repo(at), bots.contains(folder) else { return true }
      let id = People.id(folder)
      return at == folder && busy?.contains(s.sessionId) != true && !s.isErrand && !elsewhere.contains(s.sessionId) && !(chats[id]?.kind == .bot && isHeld(id))
    }
    let kept = Set(files.state.pinned + files.state.topics.map(\.oracle))
    return People.contacts(byHand, looks: looks, aside: Set(files.state.topics.compactMap(\.session))) { kept.contains($0) || isHeld($0) }
  }
  /// make the list anew from what purrbot knows; a list that a person wrote is never touched
  func meet(_ rows: [WireSession]) {
    guard !hasOwnList else { return }
    contacts = people(rows)
    let bots = teamRows.flatMap { $0.bots ?? [] }.compactMap { $0.cwd.map(Self.trim) }
    let unknown = Set(contacts.map(\.cwd)).union(bots).subtracting(looked)
    guard !unknown.isEmpty else { return }
    looked.formUnion(unknown)
    Task {
      guard let got = try? await api.looks(Array(unknown)) else { looked.subtract(unknown); return }
      guard !got.isEmpty else { return }
      looks.merge(got) { _, new in new }
      meet(Array(sessions.values))
      rebuild()
      // the ones in the list first
      let first = contacts.map(\.cwd)
      for folder in first + got.keys.filter({ !first.contains($0) }) {
        let id = People.id(folder)
        guard let from = got[folder]?.iconUrl, !files.hasIcon(id, from: from), let d = try? await api.icon(from) else { continue }
        guard let small = await Task.detached(priority: .utility, operation: { Files.small(d) }).value else { continue }
        files.keepIcon(small, for: id, from: from)
        setNeedsRebuild()
      }
    }
  }
}
