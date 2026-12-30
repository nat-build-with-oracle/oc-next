#if os(macOS)
import Foundation

/// What Oracle One of the Mac does for the notes (Notes.swift): it asks GitHub for the open issues, tells the reader that something waits, and does what a note wishes.
///
/// A note may come from a device or from an AI, so nothing of it becomes a command: of what stands in one only the number of an issue and its own id go anywhere, and both
/// have to look like that. Every command is a list of words for `gh`, no shell reads them. The reader is told how many notes there are, never what is in them.
@MainActor public final class Clerk {
  /// runs gh with these words, and gives back what it printed. A check has its own
  public typealias Run = @Sendable (_ words: [String]) async throws -> Data
  /// in seconds: how often it looks, how long nothing new was written before the reader hears of it, when it hears of the same ones again, and how often GitHub is asked
  public struct Pace: Sendable {
    var look = 2.0, calm = 20.0, again = 900.0, ask = 600.0, late = 60.0
    public static let usual = Pace(), check = Pace(look: 0.3, calm: 2, again: 12, ask: 4, late: 1)
  }
  private let files: Files, reach: Reach, run: Run, pace: Pace, T: (String, String) -> String
  private var loop: Task<Void, Never>?
  /// whom the reader was told of, and how often. On the disk: the app may start anew many times a day
  private struct Told: Codable, Equatable { var at: Double; var times: Int }
  private struct Kept: Codable, Equatable { var reader: String?; var told: [String: Told] = [:] }
  private var kept: Kept { didSet { if kept != oldValue { try? JSONEncoder().encode(kept).write(to: file, options: .atomic) } } }
  private var file: URL { files.folder.appending(path: "clerk.json") }
  /// nobody could be told a moment ago
  private var later = 0.0
  /// GitHub: when it is asked again, which repositories it was asked for, and which issues the notes had then
  private var next = 0.0, asked: Set<String> = [], linked: Set<String> = [], isAsking = false

  /// T: Thai or English, as the app is
  public init(files: Files, reach: Reach, run: @escaping Run, pace: Pace = .usual, T: @escaping (String, String) -> String) {
    (self.files, self.reach, self.run, self.pace, self.T) = (files, reach, run, pace, T)
    kept = (try? JSONDecoder().decode(Kept.self, from: Data(contentsOf: files.folder.appending(path: "clerk.json")))) ?? Kept()
  }
  public func start() {
    loop?.cancel()
    loop = Task { [weak self, pace] in while !Task.isCancelled { await self?.round(); try? await Task.sleep(for: .seconds(pace.look)) } }
  }
  private func round() async {
    // Oracle Desk writes into the same file. (Not `reload`: that would keep from the app itself what another one pinned)
    files.note([], told: true)
    for n in files.notes.values.filter({ $0.wish != nil }).sorted(by: { $0.changed < $1.changed }) { await grant(n) }
    await tellReader()
    askGitHub()
  }

  nonisolated static func isID(_ s: String) -> Bool { s.range(of: "^[A-Za-z0-9][A-Za-z0-9-]{0,39}$", options: .regularExpression) != nil && !s.hasSuffix("\n") }
  nonisolated static func isRepo(_ s: String) -> Bool { s.range(of: #"^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$"#, options: .regularExpression) != nil && !s.hasPrefix("-") && !s.hasSuffix("\n") }
  /// "demo-co/solis-oracle#12" in two
  nonisolated static func parts(_ issue: String) -> (repo: String, number: String)? {
    guard issue.range(of: #"^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+#[0-9]+$"#, options: .regularExpression) != nil, let i = issue.firstIndex(of: "#") else { return nil }
    let repo = String(issue[..<i]), number = String(issue[issue.index(after: i)...])
    return isRepo(repo) && number.allSatisfy(\.isNumber) ? (repo, number) : nil
  }

  // ── what a note wishes ──
  private func grant(_ n: Note) async {
    switch n.wish {
    case .approve:
      guard Self.isID(n.id), n.issue == nil, n.isOpen else { files.note(n.id) { $0.wish = nil }; return }
      // while the reader sleeps the wish stays, and is tried again
      guard later <= Note.now else { return }
      if await tell(T("โน้ต \(n.id) อนุมัติแล้ว เปิดอิสชูตามที่เสนอไว้ได้เลย แล้วบอกเลขอิสชูด้วย `desk note issue`", "The person said yes to note \(n.id): open the issue you proposed, then say which one it is with `desk note issue`.")) {
        files.note(n.id) { ($0.wish, $0.state) = (nil, .reading) }
      }
    case .undo:
      /// a task like any other: the reader does not get it again
      func plain(_ n: inout Note) { (n.wish, n.state, n.issue, n.joined, n.question, n.choices) = (nil, .open, nil, nil, nil, nil) }
      // an issue that is older than the note was not opened for it, whatever the note says
      guard let issue = n.issue, n.joined != true, files.issues.issues.first(where: { $0.id == issue }).map({ $0.at > n.at - 60_000 }) != false else { files.note(n.id, plain); return }
      do {
        guard let (repo, number) = Self.parts(issue) else { throw PurrError(status: 0, message: T("เลขอิสชูไม่ถูกต้อง", "that is no issue")) }
        _ = try await run(["issue", "close", number, "--repo", repo, "--reason", "not planned"])
        // (another one may stand there by now: then that is what is wished for in the next round)
        files.note(n.id) { if $0.issue == issue { plain(&$0) } }
        next = 0
      } catch {
        let why = Self.trouble(error, T) ?? String(error.localizedDescription.split(separator: "\n").first?.prefix(200) ?? "")
        files.note(n.id) { ($0.wish, $0.question, $0.choices) = (nil, T("ปิดอิสชูไม่ได้: ", "The issue could not be closed: ") + why, nil) }
      }
    case nil: break
    }
  }

  // ── the reader ──
  private func tellReader() async {
    guard let reader = files.reader else { return }
    if kept.reader != reader { kept = Kept(reader: reader) }
    let all = files.notes.values.filter { $0.state == .waiting && $0.reads && $0.wish == nil }, now = Note.now
    // (one that was answered is news)
    func key(_ n: Note) -> String { n.answer == nil ? n.id : "\(n.id) \(People.sum(n.answer!))" }
    let keys = Set(all.map(key)), told = kept.told.filter { keys.contains($0.key) }
    if told != kept.told { kept.told = told }
    // Several that are written one after the other are one message. And whoever does not come to them hears of them less and less often: every message costs an answer
    guard later <= now, all.allSatisfy({ now - $0.changed >= pace.calm * 1000 }), keys.contains(where: { k in told[k].map { now - $0.at >= pace.again * 1000 * pow(2, Double(min($0.times, 7) - 1)) } ?? true }) else { return }
    if await tell(T("มีโน้ตรออ่าน \(all.count) รายการ ดูได้ด้วย `desk note list` แล้วตัดสินทีละรายการ: เปิดเป็นอิสชู เป็นงาน รวมกับอิสชูที่มีอยู่ หรือถามกลับ", "\(all.count == 1 ? "1 note waits" : "\(all.count) notes wait") for you: `desk note list` shows what there is. Make each an issue or a task, join it to an issue that is there, or ask back.")) {
      for k in keys { kept.told[k] = Told(at: now, times: (told[k]?.times ?? 0) + 1) }
    }
  }
  /// One message to the reader, where it is awake and asks nothing itself: on this Mac before any other, and in its own folder before a worktree. false: nobody got it
  private func tell(_ words: String) async -> Bool {
    let board = reach.board, silent = Set(board.accounts.filter { $0.silent != nil }.map(\.account)), here = board.accounts.first { $0.account.isHere }?.host.lowercased() ?? ""
    let all = (board.souls.first { $0.id == files.reader }?.bodies ?? []).filter { !$0.pane.isEmpty && $0.status != "blocked" && !silent.contains($0.account) }
    func rank(_ b: Body) -> (Int, Int, Int) { (b.account.isHere ? 0 : 1, b.worktree == nil ? 0 : 1, b.status == "working" ? 1 : 0) }
    // (as agents say who they are: the chat then does not count it as the person's own words)
    let from = here.range(of: "^[a-z][a-z0-9]{0,24}$", options: .regularExpression) != nil ? here : "mac"
    for b in all.sorted(by: { rank($0) < rank($1) }) {
      do { try await reach.type("[\(from): Oracle One] \(words)", into: b.id); return true } catch {
        // the line broke, and nobody knows whether it arrived: not a second time
        if error as? PurrError == .noConnection { return true }
      }
    }
    later = Note.now + pace.late * 1000
    return false
  }

  // ── the open issues ──
  /// where the oracles of this app live; those that did something last come first
  private var repos: [String] {
    let all = reach.board.souls.filter { Self.isRepo($0.id) }.map { s in (s.id, s.bodies.map { reach.board.sizes[$0.id]?.changed ?? $0.changed }.max() ?? 0) }
    return all.sorted { ($1.1, $0.0) < ($0.1, $1.0) }.prefix(40).map(\.0)
  }
  private func askGitHub() {
    let repos = repos, links = Set(files.notes.values.compactMap(\.issue)), now = Note.now
    guard !isAsking, reach.board.looked != nil, !repos.isEmpty else { return }
    // At once when a note became an issue. (After a start the computers come one after the other: a new repository does not wait five minutes, either)
    guard now >= next || !links.isSubset(of: linked) || (!asked.isSuperset(of: repos) && now >= next - (pace.ask - pace.ask / 10) * 1000) else { return }
    (isAsking, next, linked) = (true, now + pace.ask * 1000, links)
    asked.formUnion(repos)
    Task { await look(in: repos); isAsking = false }
  }
  private func look(in repos: [String]) async {
    let began = Note.now, got: Result<(open: [Issue], closed: [Issue]), Error>
    do { got = .success(try await Self.issues(repos, run)) } catch { got = .failure(error) }
    switch got {
    // what was heard last stays, and `at` says from when it is
    case .failure(let e): files.issue { $0.trouble = Self.trouble(e, T) ?? T("GitHub ไม่ตอบ", "GitHub does not answer") }
    case .success(let (open, closed)):
      files.issue { b in
        // (what a card command changed a moment ago is not in GitHub's search yet)
        let mine = (b.issues + (b.closed ?? [])).filter { ($0.told ?? 0) > began - 60_000 }, ids = Set(mine.map(\.id))
        func all(_ new: [Issue], _ own: [Issue]) -> [Issue] { (new.filter { !ids.contains($0.id) } + own).sorted { ($1.at, $0.id) < ($0.at, $1.id) } }
        (b.issues, b.closed) = (all(open, mine.filter { $0.closed == nil }), all(closed, mine.filter { $0.closed != nil }))
        (b.at, b.trouble) = (Note.now, nil)
      }
      await close(Dictionary(uniqueKeysWithValues: repos.map { r in (r, open.filter { $0.repo == r }) }))
    }
  }
  /// An issue that was closed on GitHub takes its note along. One that is only missing from the list is asked for: the list ends after a thousand, and a new one may be younger than it
  private func close(_ open: [String: [Issue]]) async {
    let missing = files.notes.values.filter { n in n.state == .open && n.wish == nil && n.issue.flatMap(Self.parts).map { p in open[p.repo].map { !$0.contains { $0.id == n.issue } } ?? false } ?? false }
    struct Row: Decodable { var state: String }
    for (issue, notes) in Dictionary(grouping: missing, by: { $0.issue! }).sorted(by: { $0.key < $1.key }).prefix(20) {
      guard let (repo, number) = Self.parts(issue), let d = try? await run(["issue", "view", number, "--repo", repo, "--json", "state"]), (try? JSONDecoder().decode(Row.self, from: d))?.state == "CLOSED" else { continue }
      for n in notes { files.note(n.id) { if $0.state == .open, $0.issue == issue, $0.wish == nil { $0.state = .done } } }
    }
  }
  /// All repositories in one question: the open issues, and those that were finished within seven days. (One that this account cannot see is passed over)
  private nonisolated static func issues(_ repos: [String], _ run: Run) async throws -> (open: [Issue], closed: [Issue]) {
    let of = repos.map { "repo:" + $0 }.joined(separator: " "), week = Date.now.addingTimeInterval(-7 * 86_400).formatted(.iso8601.year().month().day())
    var open = try await search("is:issue is:open \(of)", run)
    let closed = try await search("is:issue is:closed reason:completed closed:>=\(week) \(of)", run)
    // Who took it and why it waits stands in the comments: only those of the few that are taken or wait are read. (Without an answer to this nothing is missing but a name)
    if open.contains(where: { $0.labels?.isEmpty == false }), let said = try? await search("is:issue is:open label:\(([Issue.doing] + Issue.waits).joined(separator: ",")) \(of)", comments: true, run) {
      let by = Dictionary(said.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
      for i in open.indices { if let s = by[open[i].id] { (open[i].taker, open[i].why) = (s.taker, s.why) } }
    }
    func named(_ all: [Issue]) -> [Issue] { let own = Dictionary(repos.map { ($0.lowercased(), $0) }, uniquingKeysWith: { a, _ in a }); return all.map { i in var i = i; if let r = own[i.repo.lowercased()] { i.id = r + i.id.dropFirst(i.repo.count) }; return i } }
    return (named(open), named(closed))
  }
  private nonisolated static func search(_ words: String, comments: Bool = false, _ run: Run) async throws -> [Issue] {
    struct Some<N: Decodable>: Decodable { var nodes: [N?]? }
    struct Who: Decodable { var login: String }; struct Label: Decodable { var name: String }; struct Pull: Decodable { var number: Int }
    struct Repo: Decodable { var nameWithOwner: String; var isPrivate: Bool }; struct Sub: Decodable { var total: Int; var completed: Int }
    struct Row: Decodable {
      var number: Int?; var title: String?; var url: String?; var createdAt: String?; var updatedAt: String?; var closedAt: String?; var repository: Repo?
      var assignees: Some<Who>?; var labels: Some<Label>?; var closedByPullRequestsReferences: Some<Pull>?; var subIssuesSummary: Sub?; var comments: Some<Comment>?
    }
    struct Page: Decodable { var hasNextPage: Bool; var endCursor: String? }
    struct Answer: Decodable { struct D: Decodable { var search: S }; struct S: Decodable { var pageInfo: Page; var nodes: [Row?] }; var data: D }
    let fields = "number title url createdAt updatedAt closedAt repository{nameWithOwner isPrivate} assignees(first:3){nodes{login}} labels(first:20){nodes{name}} closedByPullRequestsReferences(first:1,includeClosedPrs:false){nodes{number}} subIssuesSummary{total completed}"
      + (comments ? " comments(last:30){nodes{body createdAt authorAssociation}}" : "")
    let ask = "query($q:String!,$a:String){search(query:$q,type:ISSUE,first:\(comments ? 50 : 100),after:$a){pageInfo{hasNextPage endCursor} nodes{... on Issue{\(fields)}}}}"
    let time = ISO8601DateFormatter()
    func ms(_ s: String?) -> Double? { s.flatMap(time.date).map { $0.timeIntervalSince1970 * 1000 } }
    var all: [Issue] = [], after: String?
    // (GitHub tells a thousand at most)
    for _ in 0..<10 {
      let s = try JSONDecoder().decode(Answer.self, from: await run(["api", "graphql", "-f", "query=" + ask, "-f", "q=" + words] + (after.map { ["-f", "a=" + $0] } ?? []))).data.search
      for r in s.nodes {
        guard let r, let n = r.number, let repo = r.repository, isRepo(repo.nameWithOwner) else { continue }
        func some<N>(_ s: Some<N>?) -> [N] { s?.nodes?.compactMap { $0 } ?? [] }
        let id = "\(repo.nameWithOwner)#\(n)", pr = some(r.closedByPullRequestsReferences).first?.number, who = some(r.assignees).map(\.login), said = Said(some(r.comments))
        var i = Issue(id: id, title: String((r.title ?? "").prefix(300)), url: r.url?.hasPrefix("https://") == true ? r.url! : "https://github.com/\(repo.nameWithOwner)/issues/\(n)", at: ms(r.createdAt) ?? 0, hasPR: pr == nil ? nil : true)
        (i.pr, i.labels, i.who, i.isPrivate) = (pr, some(r.labels).map(\.name), who.isEmpty ? nil : who, repo.isPrivate)
        (i.sub, i.changed, i.closed) = (r.subIssuesSummary.flatMap { $0.total > 0 ? [$0.completed, $0.total] : nil }, ms(r.updatedAt), ms(r.closedAt))
        (i.taker, i.why) = (said.taker, said.why)
        all.append(i)
      }
      guard s.pageInfo.hasNextPage, let next = s.pageInfo.endCursor else { break }
      after = next
    }
    return all
  }
  /// what the person can do something about
  nonisolated static func trouble(_ e: Error, _ T: (String, String) -> String) -> String? {
    guard let e = e as? PurrError else { return nil }
    if e.status == 127 { return T("Mac เครื่องนี้ยังไม่มีคำสั่ง gh", "gh is not on this Mac") }
    return e.status == 4 || e.message.contains("gh auth login") || e.message.contains("HTTP 401") ? T("gh ยังไม่ได้เข้าสู่ระบบ: สั่ง gh auth login", "gh is signed out: run gh auth login") : nil
  }

  /// The one that is installed here, or a stand-in for a check. An app that was not started from a terminal has a short PATH
  public nonisolated static func gh(_ only: String? = nil) -> Run {
    { words in
      let env = ProcessInfo.processInfo.environment, home = FileManager.default.homeDirectoryForCurrentUser.path
      let places = only.map { [$0] } ?? ((env["PATH"] ?? "").split(separator: ":").map(String.init) + ["\(home)/.local/bin", "\(home)/bin", "/opt/homebrew/bin", "/usr/local/bin"]).map { $0 + "/gh" }
      guard let at = places.first(where: { $0.hasPrefix("/") && FileManager.default.isExecutableFile(atPath: $0) }) else { throw PurrError(status: 127, message: "no gh") }
      let p = Process(), out = Pipe(), err = Pipe()
      (p.executableURL, p.arguments) = (URL(fileURLWithPath: at), words)
      (p.standardInput, p.standardOutput, p.standardError) = (FileHandle.nullDevice, out, err)
      p.environment = env.filter { !["GH_REPO", "GH_FORCE_TTY", "GH_DEBUG"].contains($0.key) }.merging(["GH_PROMPT_DISABLED": "1", "GH_NO_UPDATE_NOTIFIER": "1", "NO_COLOR": "1"]) { $1 }
      return try await withCheckedThrowingContinuation { c in
        DispatchQueue.global(qos: .utility).async {
          do { try p.run() } catch { return c.resume(throwing: PurrError(status: 127, message: "no gh")) }
          let late = DispatchWorkItem { if p.isRunning { p.terminate() } }
          DispatchQueue.global().asyncAfter(deadline: .now() + 40, execute: late)
          // both at once: a full pipe that nobody empties would hold the other one up
          nonisolated(unsafe) var said = Data()
          let read = DispatchGroup()
          read.enter()
          DispatchQueue.global().async { said = (try? err.fileHandleForReading.readToEnd()) ?? Data(); read.leave() }
          let d = (try? out.fileHandleForReading.readToEnd()) ?? Data()
          p.waitUntilExit()
          late.cancel()
          _ = read.wait(timeout: .now() + 1)
          guard p.terminationReason == .exit, p.terminationStatus == 0 else {
            let words = String(decoding: said.prefix(2000), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            return c.resume(throwing: PurrError(status: p.terminationReason == .exit ? Int(p.terminationStatus) : 504, message: words.isEmpty ? "no answer" : words))
          }
          c.resume(returning: d)
        }
      }
    }
  }
}
#endif
