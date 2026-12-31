import Foundation

// Several pieces of work at once, each apart from the others. One line is one issue, one worktree and one Claude Code in it; its number stands in the names of all of them. When its pull request is there and
// nothing lies outside of it, the worktree is put away. The person looks at the pull request: merged it is through, and "more" goes into the same issue, with a new worktree on the same branch.
// A note carries it (Split), so every device sees the same. Only Oracle One of the Mac does anything, a step at a time, and what it does can be read from GitHub and the disk: it may be started anew at any moment

public struct Split: Codable, Equatable, Sendable {
  public enum Step: String, Codable, Sendable {
    /// it waits for its turn; its issue is being opened; its folder is being made
    case queued, issuing, making
    /// somebody is at it; its pull request waits for the person; it is merged; it was called off
    case working, review, merged, stopped
  }
  /// what the person wants of it, until it is done
  public enum Wish: String, Codable, Sendable { case start, yes, trust, more, merge, stop, tidy }
  /// the chat it was cut from (`Body.spot`): its repository, its computer
  public var home: String
  public var step = Step.queued
  /// 2: the person asked for more once
  public var round = 1
  /// its branch, the folder it is in now, the pane while it comes up, and its chat
  public var branch: String?, folder: String?, pane: NewPane?, chat: String?
  public var pr: Int?
  /// of its pull request: "ok", "bad", "runs", nil: it has none; how many files it changes; and what it stood at when the person asked for more
  public var checks: String?, files: Int?, head: String?
  /// what its pull request stands at, as it was shown last; and what it stood at on the page where the person pressed Merge: nothing newer goes along with that press
  public var top: String?, agreed: String?
  /// its folder is still there
  public var isOut: Bool?
  /// what git ignores in that folder and would be lost with it: it stays until the person says yes to these (`agreed` is then their mark)
  public var left: Ignored?
  public var stays: Ignored? { isOut == true ? left : nil }
  /// why it does not go on, in words for a person; "public": others will see the issue; "trust": Claude Code asks for the files
  public var why: String?
  public var wish: Wish?
  /// the person's words for the next round; and that others may see it
  public var more: String?, isOpen: Bool?
  public var began: Double?, ended: Double?
  /// What was laid beside the words, on this Mac. Whoever is in the worktree gets it with its first words. It never goes into the issue: others may read that
  public var pictures: [String]?
  public init(home: String) { self.home = home }
  public var isAtIt: Bool { [.issuing, .making, .working].contains(step) }
  /// so many at the same time; the others wait. (A press begins one anyway)
  public static let most = 3
}

extension Worktree {
  /// "issue82-dock-hide", and "issue82-2-dock-hide" when it is asked for more
  static func numbered(_ number: String, _ round: Int, _ words: String) -> String {
    slug("issue\(number)" + (round > 1 ? "-\(round) " : " ") + words.split(whereSeparator: \.isWhitespace).prefix(4).joined(separator: " "))
  }
}

#if os(macOS)
@MainActor public final class Splitter {
  public struct Pace: Sendable { var look = 2.0, ask = 25.0, late = 90.0; public static let usual = Pace(), check = Pace(look: 0.3, ask: 1, late: 2) }
  private let files: Files, reach: Reach, run: Clerk.Run, pace: Pace, T: (String, String) -> String
  private var loop: Task<Void, Never>?
  /// at work on these; and when each is looked at again
  private var busy: Set<String> = [], next: [String: Double] = [:], again: [String: Double] = [:]

  public init(files: Files, reach: Reach, run: @escaping Clerk.Run, pace: Pace = .usual, T: @escaping (String, String) -> String) { (self.files, self.reach, self.run, self.pace, self.T) = (files, reach, run, pace, T) }
  public func start() {
    loop?.cancel()
    loop = Task { [weak self, pace] in while !Task.isCancelled { self?.round(); try? await Task.sleep(for: .seconds(pace.look)) } }
  }
  private var all: [(note: Note, split: Split)] { files.notes.values.compactMap { n in n.split.map { (n, $0) } }.sorted { ($0.note.at, $0.note.id) < ($1.note.at, $1.note.id) } }
  private func round() {
    // (before the computers have answered nobody knows who is there)
    guard reach.board.looked != nil else { return }
    // (one that was just begun is still in line until GitHub has answered)
    var room = Split.most - all.count { $0.split.isAtIt || $0.split.step == .queued && busy.contains($0.note.id) }
    for (n, s) in all where !busy.contains(n.id) {
      if s.wish == .stop { does(n) { await $0.stop(n, s) }; continue }
      switch s.step {
      case .queued:
        guard s.wish == .start || room > 0, s.why == nil || s.wish != nil || (next[n.id] ?? 0) <= Note.now else { continue }
        room -= 1
        does(n) { await $0.begins(n) }
      // (the app was ended in the middle: what is there already is taken up)
      case .issuing, .making: if s.why == nil || s.wish != nil { does(n) { await $0.begins(n) } }
      case .working, .review:
        guard s.wish != nil || (next[n.id] ?? 0) <= Note.now else { continue }
        does(n) { a in switch s.wish { case .merge: await a.merge(n, s); case .more: await a.more(n, s); case .tidy: await a.puts(away: n, s); default: await a.watch(n, s) } }
      case .merged, .stopped: if s.isOut == true, (next[n.id] ?? 0) <= Note.now || s.wish == .tidy { does(n) { await $0.puts(away: n, s); $0.next[n.id] = Note.now + $0.pace.late * 4000 } }
      }
    }
  }
  private func does(_ n: Note, _ it: @escaping (Splitter) async -> Void) {
    busy.insert(n.id)
    next[n.id] = Note.now + pace.ask * 1000
    Task { await it(self); busy.remove(n.id) }
  }
  private func change(_ id: String, _ it: (inout Split) -> Void) { files.note(id) { n in if var s = n.split { it(&s); n.split = s } } }
  private func now(_ id: String) -> Split? { files.notes[id]?.split }
  private func fails(_ id: String, _ e: Error, back: Split.Step? = nil) {
    let why = Clerk.trouble(e, T) ?? (e as? Cards.No)?.why ?? String(e.localizedDescription.split(separator: "\n").first?.prefix(220) ?? "?")
    next[id] = Note.now + pace.late * 1000
    change(id) { ($0.why, $0.wish) = (why, nil); if let back { $0.step = back } }
  }

  /// the chat it is cut from, or another one of that oracle on the same computer when it is gone
  private func home(_ s: Split) -> Body? {
    let all = reach.board.souls.flatMap(\.bodies).filter { !$0.pane.isEmpty && $0.agent == "claude" }
    if let b = all.first(where: { $0.spot == s.home }) { return b }
    return all.first { s.home.hasPrefix($0.soul + "@" + $0.account.target) && $0.worktree == nil }
  }
  private func body(_ s: Split) -> Body? { s.chat.flatMap { c in reach.board.souls.lazy.flatMap(\.bodies).first { $0.spot == c && !$0.pane.isEmpty } } }

  // ── the beginning: an issue, a folder, somebody in it, and the words ──
  private func begins(_ n: Note) async {
    guard var s = now(n.id) else { return }
    guard let home = home(s), let repo = reach.board.soul(of: home.chat)?.id, Clerk.isRepo(repo) else {
      next[n.id] = Note.now + pace.late * 1000
      return change(n.id) { ($0.why, $0.step, $0.wish) = (T("oracle ที่จะแตกงานออกมาไม่ได้เปิดอยู่", "The oracle it is cut from is not open"), .queued, nil) }
    }
    do {
      if s.wish == .yes { s.isOpen = true }
      if n.issue == nil {
        struct Row: Decodable { var visibility: String }
        if s.isOpen != true, try JSONDecoder().decode(Row.self, from: await run(["repo", "view", repo, "--json", "visibility"])).visibility != "PRIVATE" {
          return change(n.id) { ($0.why, $0.step, $0.wish) = ("public", .queued, nil) }
        }
        change(n.id) { ($0.step, $0.why, $0.wish, $0.isOpen, $0.began) = (.issuing, nil, nil, s.isOpen, $0.began ?? Note.now) }
        let lines = n.text.split(whereSeparator: \.isNewline), title = String((lines.first ?? "").prefix(140))
        let said = String(decoding: try await run(["issue", "create", "--repo", repo, "--title=" + title, "--body=" + (lines.count > 1 || n.text.count > 140 ? n.text : title) + "\n\n" + T("เขียนใน Oracle Desk โหมดแตกงาน", "Written in Oracle Desk, one worktree for it")]), as: UTF8.self)
        guard let m = said.firstMatch(of: /\/issues\/([0-9]+)/) else { throw PurrError(status: 502, message: T("GitHub ไม่ได้บอกเลข issue", "GitHub did not say which number it has")) }
        files.note(n.id) { ($0.issue, $0.title, $0.state) = ("\(repo)#\(m.1)", title, .open) }
      }
      guard let note = files.notes[n.id], let issue = note.issue, let (_, number) = Clerk.parts(issue) else { return }
      s = now(n.id) ?? s
      let pane: NewPane
      if let there = s.pane {
        pane = there
        if s.wish == .trust { try await reach.trust(there) }
        change(n.id) { ($0.step, $0.why, $0.wish) = (.making, nil, nil) }
      } else {
        change(n.id) { ($0.step, $0.why, $0.wish, $0.began) = (.making, nil, nil, $0.began ?? Note.now) }
        pane = try await reach.branch(off: home.id, called: Worktree.numbered(number, s.round, note.title ?? note.text), on: s.branch)
        change(n.id) { ($0.pane, $0.folder, $0.branch, $0.isOut) = (pane, pane.made, $0.branch ?? pane.made, true) }
      }
      switch try await reach.settle(pane) {
      case .trust: change(n.id) { $0.why = "trust" }
      case .asks(let words): change(n.id) { $0.why = words }
      case .signedOut(let b): change(n.id) { ($0.chat, $0.why) = (b.spot, T("ยังไม่มีใคร login Claude บนเครื่องนั้น", "Nobody is signed in to Claude on that computer")) }
      case .ready(let b):
        try await reach.type(words(note, s, issue, number), files: s.pictures ?? [], into: b.id)
        files.note(n.id) { n in n.given = b.spot; if var x = n.split { (x.step, x.chat, x.pane, x.more, x.why) = (.working, b.spot, nil, nil, nil); n.split = x } }
      }
    } catch { fails(n.id, error, back: now(n.id)?.pane == nil ? .queued : nil) }
  }
  private func words(_ n: Note, _ s: Split, _ issue: String, _ number: String) -> String {
    let url = "https://github.com/" + issue.replacingOccurrences(of: "#", with: "/issues/"), repo = issue.split(separator: "#").first ?? ""
    let ends = T("ทำใน worktree นี้และ branch นี้เท่านั้น เสร็จแล้ว commit, push แล้วหยุด ห้าม merge และไม่ต้องเก็บ worktree: แอปจะปิดให้เมื่อทุกอย่างอยู่ใน PR แล้ว ถ้าต้องถามผม ถามในแชทนี้", "Work only in this worktree and on this branch. Then commit, push, and stop. Do not merge, and leave the worktree: the app puts it away when everything is in the pull request. If you have to ask me something, ask here.")
    if s.round > 1, let pr = s.pr { return T("ทำต่อจาก PR #\(pr) ของ issue #\(number) บน branch เดิม ผมตรวจแล้วอยากได้เพิ่ม:", "Go on with pull request #\(pr) of issue #\(number), on its branch. I looked at it and want more:") + "\n\n\(s.more ?? "")\n\n" + T("push เข้า branch เดิม PR จะอัปเดตเอง ", "Push to the same branch: the pull request follows. ") + ends }
    return "\(n.text)\n\nIssue #\(number): \(url)\n\n" + T("อ่าน issue ก่อน (gh issue view \(number) --repo \(repo) --comments) แล้วเปิด PR ที่มีคำว่า \"Closes #\(number)\" ", "Read the issue first (gh issue view \(number) --repo \(repo) --comments), and open a pull request that says \"Closes #\(number)\". ") + ends
  }

  // ── meanwhile ──
  private struct Pull: Decodable {
    struct Check: Decodable { var status: String?, conclusion: String?, state: String? }
    var number: Int, state: String, changedFiles: Int?, headRefOid: String?, statusCheckRollup: [Check]?
    var checks: String? {
      guard let all = statusCheckRollup, !all.isEmpty else { return nil }
      let words = all.map { ($0.conclusion?.isEmpty == false ? $0.conclusion : $0.state ?? $0.status) ?? "" }
      if words.contains(where: { ["FAILURE", "ERROR", "TIMED_OUT", "CANCELLED", "ACTION_REQUIRED", "STARTUP_FAILURE"].contains($0) }) { return "bad" }
      return words.allSatisfy { ["SUCCESS", "NEUTRAL", "SKIPPED"].contains($0) } ? "ok" : "runs"
    }
  }
  private func pull(_ repo: String, _ s: Split) async throws -> Pull? {
    guard let branch = s.branch else { return nil }
    let all = try JSONDecoder().decode([Pull].self, from: await run(["pr", "list", "--repo", repo, "--head", branch, "--state", "all", "--limit", "5", "--json", "number,state,changedFiles,headRefOid,statusCheckRollup"]))
    return all.first { $0.number == s.pr } ?? all.first { $0.state == "OPEN" } ?? all.first
  }
  private func watch(_ n: Note, _ s: Split) async {
    guard let (repo, _) = n.issue.flatMap(Clerk.parts) else { return }
    // (whoever works or waits for an answer is not through)
    let b = body(s)
    if s.step == .working, let b, ["working", "blocked"].contains(b.status) { if s.why != nil { change(n.id) { $0.why = nil } }; return }
    do {
      guard let p = try await pull(repo, s) else { return }
      if p.state == "MERGED" { return through(n, p) }
      if p.state == "CLOSED" { return change(n.id) { ($0.pr, $0.why) = (p.number, T("PR #\(p.number) ถูกปิดโดยไม่รวม", "Pull request #\(p.number) was closed and not merged")) } }
      // (asked for more: until something new was pushed it is the pull request of before)
      if s.step == .working, let was = s.head, p.headRefOid == was { return }
      let isNewer = s.step == .review && s.top != nil && p.headRefOid != s.top
      change(n.id) { ($0.pr, $0.checks, $0.files, $0.top) = (p.number, p.checks, p.changedFiles, p.headRefOid); if $0.step == .working { ($0.step, $0.why, $0.head) = (.review, nil, nil) } else if isNewer { $0.why = newer } }
      if let now = now(n.id), now.isOut == true { await puts(away: n, now) }
      if s.step == .review { next[n.id] = Note.now + pace.late * 1000 }
    } catch { next[n.id] = Note.now + pace.late * 1000 }
  }
  private func through(_ n: Note, _ p: Pull) {
    files.note(n.id) { n in n.state = .done; if var x = n.split { (x.step, x.pr, x.checks, x.files, x.why, x.wish, x.ended) = (.merged, p.number, p.checks ?? x.checks, p.changedFiles ?? x.files, nil, nil, Note.now); n.split = x } }
  }
  /// Its Claude Code ends and its folder goes, when nothing is in it that is nowhere else. What was said stays on the disk of that computer, and the branch, too.
  /// What git ignores counts as well: the person is told what it is, and only their yes puts it away
  private func puts(away n: Note, _ s: Split) async {
    // (it waits for the person. Whether they cleared it by hand is looked at once an hour)
    if s.left != nil, s.wish != .tidy, (again[n.id] ?? 0) > Note.now { return }
    await tries(n, s)
    if s.wish == .tidy { change(n.id) { if $0.wish == .tidy { ($0.wish, $0.agreed) = (nil, nil) } } }
  }
  private func stays(_ n: Note, _ i: Ignored) { again[n.id] = Note.now + pace.late * 40_000; change(n.id) { ($0.left, $0.why) = (i, nil) } }
  private func tries(_ n: Note, _ s: Split) async {
    guard let folder = s.folder, let home = home(s) else { return }
    let agreed = s.wish == .tidy ? s.agreed : nil
    do {
      if let b = body(s) {
        guard !["working", "blocked"].contains(b.status) else { if s.wish == .tidy { change(n.id) { $0.why = T("ยังไม่ปิด worktree: มีคนทำงานอยู่ในนั้น", "Its worktree stays: somebody is at work in it") } }; return }
        let u = try await reach.unsaved(in: b.id)
        guard u.files == 0, u.commits == 0 else { return change(n.id) { $0.why = T("ยังไม่ปิด worktree: มีไฟล์ที่ไม่อยู่ใน PR \(u.files) ไฟล์ และ commit ที่ยังไม่ push \(u.commits)", "Its worktree stays: \(u.files) files are not in the pull request, and \(u.commits) commits are not pushed") } }
        guard let i = u.ignored else { return change(n.id) { $0.why = T("ยังไม่ปิด worktree: ดูไม่ได้ว่ามีไฟล์ที่ git ไม่เก็บอยู่ในนั้นไหม", "Its worktree stays: what git ignores in it could not be looked at") } }
        guard i.isNone || i.mark == agreed else { return stays(n, i) }
        guard u.beside == 0 else { return change(n.id) { $0.why = T("ยังไม่ปิด worktree: มีหน้าจออื่นเปิดอยู่ในนั้น", "Its worktree stays: another terminal is open in it") } }
        try await reach.sleep(b.id, anyway: false)
      }
      if let i = try await reach.puts(away: folder, of: home.id, agreed: agreed) { return stays(n, i) }
      change(n.id) { ($0.isOut, $0.chat, $0.why, $0.left) = (false, nil, nil, nil) }
    } catch { change(n.id) { $0.why = T("ยังไม่ปิด worktree: ", "Its worktree stays: ") + String(error.localizedDescription.prefix(160)) } }
  }

  // ── the person has looked at it ──
  private var newer: String { T("มีโค้ดใหม่เข้ามาหลังจากที่คุณดู ดู PR อีกครั้งก่อนรวม", "New code came after you looked. Look at the pull request again before you merge") }
  private func merge(_ n: Note, _ s: Split) async {
    guard let (repo, _) = n.issue.flatMap(Clerk.parts), s.pr != nil else { return change(n.id) { $0.wish = nil } }
    do {
      guard let p = try await pull(repo, s) else { throw PurrError(status: 404, message: T("หา PR ไม่เจอ", "there is no such pull request")) }
      if p.state == "MERGED" { return through(n, p) }
      // (never over something red, and only what the person has seen)
      guard let head = p.headRefOid, head == s.agreed else { return change(n.id) { ($0.wish, $0.agreed, $0.top, $0.checks, $0.files, $0.why) = (nil, nil, p.headRefOid, p.checks, p.changedFiles, newer) } }
      if p.checks == "bad" { return change(n.id) { ($0.wish, $0.checks, $0.why) = (nil, "bad", T("ชุดตรวจไม่ผ่าน จึงไม่รวมให้", "A check failed, so it is not merged")) } }
      if p.checks == "runs" { return change(n.id) { ($0.wish, $0.checks, $0.why) = (nil, "runs", T("ชุดตรวจยังไม่เสร็จ ลองอีกครั้งเมื่อเสร็จ", "Its checks still run: try again when they are through")) } }
      _ = try await run(["pr", "merge", "\(p.number)", "--repo", repo, "--squash", "--match-head-commit", head])
      through(n, p)
      next[n.id] = 0
    } catch { fails(n.id, error) }
  }
  private func more(_ n: Note, _ s: Split) async {
    guard let (repo, number) = n.issue.flatMap(Clerk.parts), let words = s.more, !words.isEmpty else { return change(n.id) { $0.wish = nil } }
    do {
      let head = try await pull(repo, s)?.headRefOid
      _ = try await run(["issue", "comment", number, "--repo", repo, "--body=" + words])
      // (its folder is still there, and somebody in it: they get the words)
      // (or it sleeps there: the words wake it)
      if s.isOut == true, let b = body(s) ?? s.chat.flatMap({ c in reach.board.souls.lazy.flatMap(\.bodies).first { $0.spot == c } }) {
        var again = s; again.round += 1
        try await reach.type(self.words(n, again, n.issue ?? "", number), into: b.id)
        change(n.id) { ($0.step, $0.round, $0.head, $0.wish, $0.more, $0.why, $0.left) = (.working, s.round + 1, head, nil, nil, nil, nil) }
      } else { change(n.id) { ($0.step, $0.round, $0.head, $0.wish, $0.why, $0.pane, $0.chat, $0.folder, $0.left) = (.queued, s.round + 1, head, nil, nil, nil, nil, nil, nil) } }
    } catch { fails(n.id, error) }
  }
  /// called off: nobody begins it any more. An issue that was opened stays open, and somebody who is at it is not stopped by this
  private func stop(_ n: Note, _ s: Split) async { files.note(n.id) { n in if n.issue == nil { n.state = .dropped }; if var x = n.split { (x.step, x.wish, x.why, x.ended) = (.stopped, nil, nil, Note.now); n.split = x } } }
}
#endif

extension Reach {
  /// a worktree on a branch that is there already; nil: on a new one that is called like its folder
  public func branch(off s: String, called name: String, on branch: String?) async throws -> NewPane {
    guard let branch else { return try await self.branch(off: s, called: name) }
    guard branch.range(of: "^[A-Za-z0-9][A-Za-z0-9._/-]{0,150}$", options: .regularExpression) != nil, !branch.contains("..") else { throw PurrError(status: 400, message: "bad branch") }
    let b = try pane(s), folder = Worktree.folder(name, of: b.cwd), agent = String("\(Worktree.slug(name))-\(Worktree.owner(b.cwd))".prefix(32)).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    guard var r = Reading.pane(try await shell.run(Scripts.branch(b, folder, agent, on: branch), in: b.account, wait: 100), b.account, b.hsession) else { throw PurrError(status: 502, message: "no answer") }
    r.made = folder
    remember(r)
    return r
  }
  /// The folder of a worktree goes, whose terminal is closed already. Nothing here is forced: git refuses when something it knows of is nowhere else. What it ignores comes back from here, and the
  /// folder stays, unless the person agreed to just that. nil: it is gone
  public func puts(away folder: String, of s: String, agreed: String? = nil) async throws -> Ignored? {
    let b = try pane(s)
    guard folder.range(of: "^[A-Za-z0-9][A-Za-z0-9._-]{0,200}$", options: .regularExpression) != nil else { throw PurrError(status: 400, message: "bad folder") }
    let d = try await shell.run(Scripts.tidy(b, folder, agreed: agreed), in: b.account, wait: 90)
    if !String(decoding: d, as: UTF8.self).split(separator: "\n").contains("@@TIDY") { guard let i = Reading.ignored(d) else { throw PurrError(status: 502, message: "no answer") }; return i }
    // (whoever slept in it has no folder to wake in. What was said stays where it is)
    book.change { all in for (k, n) in all where n.cwd.hasSuffix("/wt/" + folder) { all[k] = nil } }
    await look(b.account)
    return nil
  }
}
