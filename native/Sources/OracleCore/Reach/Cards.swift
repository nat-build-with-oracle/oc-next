#if os(macOS)
import Foundation

// What an AI does with a card of the board. All of it lies on GitHub: the labels `doing` and `waiting`, and one short comment that says who and why. So an agent on a computer
// without these apps does the same with plain gh:
//   gh issue edit 12 --repo owner/repo --add-label doing    gh issue comment 12 --repo owner/repo --body "Taken by Solis"
// The rules for gh are the Clerk's: a list of words that no shell reads, and only what looks like an issue or a repository gets that far.

struct Comment: Decodable, Sendable { var body: String?; var createdAt: String?; var authorAssociation: String? }

/// what the comments say of a card: who has it, and why it waits. Anybody can write under a public issue: only those who may work in the repository are believed
struct Said {
  var taker: String?, why: String?
  static let took = "Taken by ", back = "Given back by ", waits = "Waits for a person, says "
  init(_ all: [Comment]) {
    for c in all where ["OWNER", "MEMBER", "COLLABORATOR"].contains(c.authorAssociation ?? "") {
      let lines = (c.body ?? "").split(maxSplits: 1, omittingEmptySubsequences: false) { $0.isNewline }, first = String(lines.first ?? "")
      if let n = Self.taker(first) { (taker, why) = (n, nil) }
      else if first.hasPrefix(Self.back) { (taker, why) = (nil, nil) }
      else if first.hasPrefix(Self.waits) { why = lines.count > 1 ? String(lines[1].trimmingCharacters(in: .whitespacesAndNewlines).prefix(300)) : nil }
    }
  }
  static func taker(_ line: String) -> String? {
    guard line.hasPrefix(took) else { return nil }
    let n = String(line.dropFirst(took.count)).trimmingCharacters(in: CharacterSet(charactersIn: " ."))
    return n.isEmpty || n.count > 60 ? nil : n
  }
}

public struct Cards: Sendable {
  /// a no, in words for whoever asked
  public struct No: Error { public let why: String }
  private let run: Clerk.Run
  public init(_ run: @escaping Clerk.Run) { self.run = run }

  public static func isCard(_ s: String) -> Bool { Clerk.parts(s) != nil }
  public static func isRepo(_ s: String) -> Bool { Clerk.isRepo(s) }
  /// it stands in a comment: one line, and nothing that calls somebody on GitHub
  public static func isName(_ s: String) -> Bool { !s.isEmpty && s.count <= 60 && s.first != " " && s.last != " " && s.last != "." && s.allSatisfy { $0.isLetter || $0.isNumber || " -_./".contains($0) } }

  // ── what one does with a card. Each gives back how it stands then ──
  public func take(_ card: String, as name: String) async throws -> (card: Issue, isNew: Bool) {
    let (was, said) = try await open(card), mine = was.taker?.lowercased() == name.lowercased()
    if was.has("approval") { throw No(why: "it waits for the person's approval") }
    if was.column == .waiting, !mine { throw No(why: (was.taker.map { "\($0) has it, and it" } ?? "it") + " waits for a person" + (was.why.map { ": \($0)" } ?? "")) }
    if was.has(Issue.doing) || was.who != nil, !mine { throw No(why: "\(was.taker ?? was.who?.joined(separator: ", ") ?? "somebody") has it") }
    if was.has(Issue.doing), !was.has("waiting") { return (was, false) }
    var now = try await label(was, add: [Issue.doing], remove: ["waiting"])
    let url = try await comment(card, Said.took + name)
    // GitHub keeps nobody out: of two who came at the same moment the first has it, and the other takes its words back
    if let after = try? await look(card).said.dropFirst(said.count).compactMap({ Said.taker(String($0.body?.split(whereSeparator: \.isNewline).first ?? "")) }), let first = after.first, first.lowercased() != name.lowercased() {
      if let (repo, _) = Clerk.parts(card), let n = url.firstMatch(of: /#issuecomment-([0-9]+)/) { _ = try? await run(["api", "--method", "DELETE", "repos/\(repo)/issues/comments/\(n.1)"]) }
      throw No(why: "\(first) took it a moment ago")
    }
    (now.taker, now.why) = (name, nil)
    return (now, true)
  }
  public func wait(_ card: String, _ why: String, by name: String) async throws -> Issue {
    var now = try await label(open(card).0, add: ["waiting"], remove: [])
    _ = try await comment(card, "\(Said.waits)\(name):\n\n\(why)")
    now.why = String(why.prefix(300))
    return now
  }
  public func back(_ card: String, by name: String) async throws -> Issue {
    let was = try await open(card).0
    guard was.has(Issue.doing) || was.has("waiting") else { throw No(why: was.column == .todo ? "nobody has it" : "it has neither the label doing nor waiting: nothing here can be given back") }
    var now = try await label(was, add: [], remove: [Issue.doing, "waiting"])
    _ = try await comment(card, Said.back + name)
    (now.taker, now.why) = (nil, nil)
    return now
  }
  public func done(_ card: String, pr: Int?, by name: String) async throws -> Issue {
    let was = try await open(card).0
    guard was.column != .waiting else { throw No(why: "it waits for a person" + (was.why.map { ": \($0)" } ?? "")) }
    guard let (repo, number) = Clerk.parts(card) else { throw No(why: "that is no card") }
    if let pr {
      struct Row: Decodable { var state: String }
      let d = try await run(["pr", "view", "\(pr)", "--repo", repo, "--json", "state"])
      guard try JSONDecoder().decode(Row.self, from: d).state != "OPEN" else { throw No(why: "pull request #\(pr) is still open: until it is merged the card stands under review") }
    }
    _ = try await run(["issue", "close", number, "--repo", repo, "--reason", "completed", "--comment=Done by \(name)" + (pr.map { " in #\($0)" } ?? "")])
    // (it is closed: a label that stays does no harm)
    var now = (try? await label(was, add: [], remove: [Issue.doing])) ?? was
    (now.closed, now.pr) = (Note.now, pr ?? was.pr)
    return now
  }
  /// nil: others can see this repository, and nothing was opened
  public func new(in repo: String, title: String, body: String) async throws -> Issue? {
    struct Row: Decodable { var visibility: String }
    guard Clerk.isRepo(repo) else { throw No(why: "that is no repository") }
    guard try JSONDecoder().decode(Row.self, from: await run(["repo", "view", repo, "--json", "visibility"])).visibility == "PRIVATE" else { return nil }
    let said = String(decoding: try await run(["issue", "create", "--repo", repo, "--title=" + title, "--body=" + body]), as: UTF8.self)
    guard let n = said.firstMatch(of: /\/issues\/([0-9]+)/) else { throw No(why: "GitHub did not say which number it has") }
    var i = Issue(id: "\(repo)#\(n.1)", title: title, url: "https://github.com/\(repo)/issues/\(n.1)", at: Note.now)
    (i.isPrivate, i.told, i.changed) = (true, Note.now, Note.now)
    return i
  }

  // ── gh ──
  private func open(_ card: String) async throws -> (Issue, said: [Comment]) {
    let now = try await look(card)
    guard now.0.closed == nil else { throw No(why: "it is closed already") }
    return now
  }
  private func look(_ card: String) async throws -> (Issue, said: [Comment]) {
    struct Label: Decodable { var name: String }; struct Who: Decodable { var login: String }
    struct Row: Decodable { var title: String; var state: String; var createdAt: String; var labels: [Label]; var assignees: [Who]; var comments: [Comment] }
    guard let (repo, number) = Clerk.parts(card) else { throw No(why: "that is no card") }
    let r = try JSONDecoder().decode(Row.self, from: await run(["issue", "view", number, "--repo", repo, "--json", "title,state,createdAt,labels,assignees,comments"])), said = Said(r.comments)
    var i = Issue(id: card, title: String(r.title.prefix(300)), url: "https://github.com/\(repo)/issues/\(number)", at: (ISO8601DateFormatter().date(from: r.createdAt)?.timeIntervalSince1970 ?? 0) * 1000)
    (i.labels, i.who, i.taker, i.why) = (r.labels.map(\.name), r.assignees.isEmpty ? nil : r.assignees.map(\.login), said.taker, said.why)
    (i.closed, i.told, i.changed) = (r.state == "CLOSED" ? Note.now : nil, Note.now, Note.now)
    return (i, r.comments)
  }
  /// only what is not so yet, and a label that this repository does not have is made first
  private func label(_ was: Issue, add: [String], remove: [String]) async throws -> Issue {
    guard let (repo, number) = Clerk.parts(was.id) else { throw No(why: "that is no card") }
    let add = add.filter { !was.has($0) }, away = (was.labels ?? []).filter { remove.contains($0.lowercased()) }
    guard !add.isEmpty || !away.isEmpty else { return was }
    let words = ["issue", "edit", number, "--repo", repo] + add.flatMap { ["--add-label", $0] } + away.flatMap { ["--remove-label", $0] }
    do { _ = try await run(words) } catch let e as PurrError where !add.isEmpty && e.message.contains("not found") {
      for l in add { _ = try? await run(["label", "create", l, "--repo", repo] + (l == Issue.doing ? ["--color", "E0A12C", "--description", "Somebody works on it"] : ["--color", "D9480F", "--description", "It waits for a person"])) }
      _ = try await run(words)
    }
    var now = was
    now.labels = (was.labels ?? []).filter { !away.contains($0) } + add
    return now
  }
  /// its address
  private func comment(_ card: String, _ words: String) async throws -> String {
    guard let (repo, number) = Clerk.parts(card) else { throw No(why: "that is no card") }
    return String(decoding: try await run(["issue", "comment", number, "--repo", repo, "--body=" + words]), as: UTF8.self)
  }
  /// why gh did not do it
  public static func trouble(_ e: Error) -> String { (e as? No)?.why ?? Clerk.trouble(e) { $1 } ?? String(e.localizedDescription.split(separator: "\n").first?.prefix(300) ?? "GitHub does not answer") }
}

extension Files {
  /// a card command changed this one: every app and device hears of it now, not with the next look at GitHub. What only the search knows stays as it was
  public func card(_ now: Issue) {
    issue { b in
      let was = (b.issues + (b.closed ?? [])).first { $0.id.lowercased() == now.id.lowercased() }
      var i = now
      if let was { (i.id, i.url, i.at, i.hasPR, i.pr, i.sub, i.isPrivate) = (was.id, was.url, was.at, was.hasPR, now.pr ?? was.pr, was.sub, was.isPrivate) }
      b.issues.removeAll { $0.id == i.id }
      b.closed?.removeAll { $0.id == i.id }
      if i.closed == nil { b.issues.insert(i, at: b.issues.firstIndex { $0.at < i.at } ?? b.issues.endIndex) } else { b.closed = [i] + (b.closed ?? []) }
    }
  }
}
#endif
