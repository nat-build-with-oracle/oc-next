import Foundation

/// Who is in the list when this device has no list of its own: a phone, or a Mac that never had the older Oracle Chat.
/// Every folder one worked in lately is an oracle. Whoever has three or more folders called "something-oracle" keeps
/// oracles by that name: then the other folders stay out, and their running sessions show below the list as before.
@MainActor enum People {
  static let most = 40
  static func contacts(_ sessions: [WireSession], looks: [String: WireLook] = [:]) -> [WireContact] {
    var newest: [String: WireSession] = [:]
    for s in sessions {
      // a team's bot has a chat of its own; a throw-away folder is nobody
      guard s.tag?.hasPrefix("purrbot:") != true, let cwd = s.cwd.map(OracleStore.trim), let folder = repo(cwd), !folder.isEmpty, !isScratch(folder) else { continue }
      // a session of a worktree makes its folder known, but it is not that folder's own chat
      let own = cwd == folder
      if let had = newest[folder], OracleStore.trim(had.cwd ?? "") == folder, !own || had.lastModified >= s.lastModified { continue }
      if own || newest[folder] == nil { newest[folder] = s }
    }
    var all = newest.sorted { $0.value.lastModified > $1.value.lastModified }
    let named = all.filter { $0.key.hasSuffix("-oracle") }
    if named.count >= 3 { all = named }
    var taken: Set<String> = []
    return all.prefix(most).map { folder, s in
      let parts = folder.split(separator: "/").map(String.init), last = parts.last ?? folder
      var id = plain(last)
      // two folders of one name: the second also says whose it is
      if !taken.insert(id).inserted { id = plain(parts.suffix(2).joined(separator: "-")); taken.insert(id) }
      let look = looks[folder]
      return WireContact(id: id, name: look?.name ?? OracleStore.title(last), emoji: String(OracleStore.title(look?.name ?? last).prefix(1)), color: look?.color, cwd: folder,
        session: OracleStore.trim(s.cwd ?? "") == folder ? s.sessionId : nil, blurb: nil)
    }
  }
  /// a worktree belongs to its repo. nil: a worktree whose repo cannot be told from its path
  static func repo(_ cwd: String) -> String? {
    if cwd.contains("/.herdr/worktrees/") { return nil }
    for mark in ["/.claude/worktrees/", "/wt/"] { if let r = cwd.range(of: mark) { return String(cwd[..<r.lowerBound]) } }
    return cwd
  }
  private static func isScratch(_ p: String) -> Bool { ["/tmp", "/private/", "/var/", "/opt/tmp"].contains { p.hasPrefix($0) } }
  /// an id goes into file names and into "oracle~topic"
  private static func plain(_ s: String) -> String {
    let t = s.hasSuffix("-oracle") ? String(s.dropLast(7)) : s
    return t.lowercased().replacingOccurrences(of: #"[^a-z0-9_-]+"#, with: "-", options: .regularExpression)
  }
}

extension OracleStore {
  /// make the list anew from what purrbot knows; a list that a person wrote is never touched
  func meet(_ rows: [WireSession]) {
    guard !hasOwnList else { return }
    contacts = People.contacts(rows, looks: looks)
    let unknown = contacts.map(\.cwd).filter { !looked.contains($0) }
    guard !unknown.isEmpty else { return }
    looked.formUnion(unknown)
    Task {
      guard let got = try? await api.looks(unknown), !got.isEmpty else { return }
      looks.merge(got) { _, new in new }
      let ids = Dictionary(contacts.map { ($0.cwd, $0.id) }, uniquingKeysWith: { a, _ in a })
      for (folder, l) in got { if let i = l.iconUrl, let id = ids[folder], let d = try? await api.icon(i) { files.keepIcon(d, for: id) } }
      contacts = People.contacts(Array(sessions.values), looks: looks)
      rebuild()
    }
  }
}
