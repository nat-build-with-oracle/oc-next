import OracleCore
import OracleKit
import SwiftUI

// The level "Tasks": what the person or an oracle wrote down, and what became of it (OracleCore/Notes.swift). Here is what the page knows and does; how it looks is in
// TasksPage.swift. A view only ever changes a note: what that sets off (an issue on GitHub, a word to the reader) is the work of Oracle One of the Mac

/// One line of what is open: a task, or an issue, with whatever notes led to it
struct Job: Identifiable, Equatable {
  let id: String, issue: Issue?, notes: [Note]
  /// "demo-co/solis-oracle#12"
  let name: String?
  var isIssue: Bool { name != nil }
  var note: Note? { notes.first }
  var title: String { issue?.title ?? note?.title ?? note?.text ?? "" }
  var repo: String? { name.map { String($0.split(separator: "#").first ?? "") } ?? note?.repo }
  var at: Double { issue?.at ?? note?.at ?? 0 }
  /// The words it began with. (A note that only remembers whom an issue was given to has none of its own)
  var origins: [Note] { notes.filter { !isIssue || $0.reads || !$0.by.isEmpty } }
  /// whom it was given to (Desk.holder finds them)
  var given: String? { notes.lazy.compactMap(\.given).first }
  /// Only a page of GitHub is opened: the address came from elsewhere
  var url: URL? {
    guard let name else { return nil }
    return (issue.flatMap { URL(string: $0.url) } ?? URL(string: "https://github.com/" + name.replacingOccurrences(of: "#", with: "/issues/"))).flatMap { $0.scheme == "https" && $0.host() == "github.com" ? $0 : nil }
  }
  /// what an oracle reads first when it is given to it
  @MainActor var firstWords: String {
    var out = [title]
    if let name { out.append(["Issue: \(name)", url?.absoluteString].compactMap { $0 }.joined(separator: "\n")) }
    for n in origins where n.text != title { out.append((n.by.isEmpty ? L("คำที่ผมเขียนไว้เอง:", "In my own words:") : L("คำที่ \(n.by) เขียนไว้:", "In the words of \(n.by):")) + "\n" + n.text) }
    return out.joined(separator: "\n\n")
  }
}

/// what stands on the page beside the notes themselves: nothing of it is told to another device
@MainActor @Observable final class TaskPad {
  enum Only: CaseIterable { case all, tasks, issues; @MainActor var words: String { switch self { case .all: L("ทั้งหมด", "All"); case .tasks: L("สิ่งที่ต้องทำ", "Tasks"); case .issues: L("Issue", "Issues") } } }
  /// so many lines stand there until one asks for more
  static let most = 8
  var draft = ""
  /// the small field over a page is open, and so many were written in it since (Idea.swift)
  var hasIdea = false { didSet { if hasIdea != oldValue { jotted = 0 }; if !hasIdea, gives != nil { gives = nil } } }
  /// what is written there is a task for this one (its menu: OracleMenu.swift)
  var gives: Session?
  var jotted = 0
  /// the field on the page itself has the cursor
  var isJotting = false
  /// the last task that went out from there, by the id of its line
  var gave: String?
  /// an AI reads what is written now; off: it is a task at once
  var sorts: Bool { didSet { if remembers { UserDefaults.standard.set(sorts, forKey: "sorts") } } }
  var only = Only.all
  /// the same as columns (Board.swift), and what stands there: whose cards alone, how many of a column, the card that is open, an oracle that was given it and is on several
  /// computers, and the small page that makes a file of it all
  /// pieces of work with a worktree of their own (SplitPage.swift): from whom, and what is being written
  var isSplit = false { didSet { if remembers { UserDefaults.standard.set(isSplit, forKey: "split") } } }
  var splitFrom: String? { didSet { if remembers { UserDefaults.standard.set(splitFrom, forKey: "splitFrom") } } }
  var splitWords = ""
  let splitFocus = ComposerFocus()
  var isBoard: Bool { didSet { if remembers { UserDefaults.standard.set(isBoard, forKey: "board") } } }
  var whose: String?
  var many: [Column: Int] = [:]
  private(set) var card: String?
  var wants: Soul?
  var shares = false { didSet { if shares { card = nil } } }
  var privates = false
  var isOver: Bool { isBoard && (card != nil || shares) }
  func look(_ id: String?) { (card, wants) = (id, nil); if id != nil { shares = false } }
  var showsAll = false
  var showsDone = false
  /// lines whose own words, or whose whole text, can be read
  var opened: Set<String> = []
  /// answers that are being written, by note
  var answers: [String: String] = [:]
  /// ticked or thrown away a moment ago, as they were before: they stay where they are for some seconds, so that one can have them back
  private(set) var gone: [String: Note] = [:]
  /// what is on its way to an oracle, by the id of its line
  var givings: [String: Giving] = [:]
  @ObservationIgnored private let remembers: Bool
  @ObservationIgnored private var turns: [String: UUID] = [:]
  init(remembers: Bool) { self.remembers = remembers; isBoard = remembers && UserDefaults.standard.bool(forKey: "board"); sorts = !remembers || UserDefaults.standard.object(forKey: "sorts") as? Bool ?? true; if remembers { isSplit = UserDefaults.standard.bool(forKey: "split"); splitFrom = UserDefaults.standard.string(forKey: "splitFrom") } }
  func open(_ id: String) { opened.formSymmetricDifference([id]) }
  func leaves(_ n: Note) {
    let turn = UUID()
    (gone[n.id], turns[n.id]) = (n, turn)
    Task { try? await Task.sleep(for: .seconds(7)); if turns[n.id] == turn { back(n.id) } }
  }
  @discardableResult func back(_ id: String) -> Note? { turns[id] = nil; return gone.removeValue(forKey: id) }
}

extension Desk {
  // ── what there is ──
  private static func newest(_ a: Note, _ b: Note) -> Bool { a.at == b.at ? a.id < b.id : a.at > b.at }
  /// the reader is not through with them, the newest first
  var justWritten: [Note] { files.notes.values.filter { pad.gone[$0.id]?.isNew ?? $0.isNew }.sorted(by: Self.newest) }
  /// so many ask the person something, or want a yes. One that was answered is out of the count at once
  var notesForMe: Int { files.notes.values.count { ($0.state == .asking || $0.state == .proposed) && $0.wish == nil } }
  /// Tasks and issues in one list, the newest first. An issue that came from a note, or from several, stands there once
  var jobs: [Job] {
    let open = files.notes.values.filter { pad.gone[$0.id].map { !$0.isNew } ?? ($0.state == .open) }.sorted(by: Self.newest)
    let of = Dictionary(grouping: open.filter { $0.issue != nil }) { $0.issue!.lowercased() }, known = Dictionary(files.issues.issues.map { ($0.id.lowercased(), $0) }, uniquingKeysWith: { a, _ in a })
    let issues = Set(of.keys).union(known.keys).map { k in Job(id: k, issue: known[k], notes: of[k] ?? [], name: known[k]?.id ?? of[k]?.first?.issue) }
    return (issues + open.filter { $0.issue == nil }.map { Job(id: $0.id, issue: nil, notes: [$0], name: nil) }).sorted { $0.at == $1.at ? $0.id < $1.id : $0.at > $1.at }
  }
  /// for the number on top: without what was just ticked
  var openCount: (issues: Int, tasks: Int, repos: Int) {
    let all = jobs.filter { pad.gone[$0.id] == nil }, issues = all.count(where: \.isIssue)
    return (issues, all.count - issues, Set(all.compactMap { $0.repo?.lowercased() }).count)
  }
  var doneToday: [Note] {
    let since = Calendar.current.startOfDay(for: .now).timeIntervalSince1970 * 1000
    return files.notes.values.filter { $0.state == .done && $0.changed >= since && pad.gone[$0.id] == nil }.sorted { $0.changed == $1.changed ? $0.id < $1.id : $0.changed > $1.changed }
  }

  // ── what one does with them ──
  @discardableResult func jot(_ words: String) -> Bool {
    let t = words.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty else { return false }
    let n = Note(t, reads: pad.sorts)
    files.note([n])
    playReader(n.id)
    // (a text that is far too long is not taken: it stays in the field)
    return files.notes[n.id] != nil
  }
  /// With made-up data nobody reads the notes, and one would wait for ever: here the reader makes a task of it, and opens what one said yes to
  private func playReader(_ id: String) {
    #if os(iOS)
    guard Boot.shared.isDemo, !Boot.shared.isStage else { return }
    Task {
      try? await Task.sleep(for: .seconds(2))
      files.note(id) { if $0.state == .waiting { $0.state = .reading } }
      try? await Task.sleep(for: .seconds(2))
      files.note(id) { if $0.state == .reading { ($0.state, $0.question, $0.choices) = (.open, nil, nil) } else if $0.wish == .approve { ($0.state, $0.wish, $0.issue) = (.open, nil, ($0.repo ?? "") + "#4") } }
    }
    #endif
  }
  func jotDraft() {
    if let s = pad.gives { return giveDraft(to: s) }
    if jot(pad.draft) { pad.draft = ""; pad.jotted += 1 }
  }
  /// a task that is written for somebody goes there at once, as one of the list does: a worktree beside its folder on that computer, and a session in it
  private func giveDraft(to s: Session) {
    let t = pad.draft.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty else { return }
    let n = Note(t, reads: false), home = reach.board.soul(of: s.chat).flatMap { homes($0).first { $0.computer == s.computer } } ?? s
    files.note([n])
    guard files.notes[n.id] != nil else { return }
    (pad.draft, pad.gave) = ("", n.id)
    pad.jotted += 1
    give(Job(id: n.id, issue: nil, notes: [n], name: nil), to: home)
  }
  /// the reader may have gone on meanwhile: only a question that still stands is answered
  func answer(_ n: Note, _ words: String) {
    let w = words.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !w.isEmpty else { return }
    files.note(n.id) { if $0.state == .asking, $0.question == n.question { ($0.answer, $0.state) = (w, .waiting) } }; playReader(n.id)
    pad.answers[n.id] = nil
  }
  /// the yes is for what one has read, and for nothing that came in its place
  func approve(_ n: Note) { files.note(n.id) { if $0.state == .proposed, ($0.repo, $0.title, $0.body) == (n.repo, n.title, n.body) { $0.wish = .approve } }; playReader(n.id) }
  func keep(_ n: Note) { files.note(n.id) { if $0.isNew { ($0.state, $0.wish, $0.question, $0.choices) = (.open, nil, nil, nil) } } }
  func unmake(_ n: Note) { files.note(n.id) { if $0.state == .open, $0.issue != nil { $0.wish = .undo } } }
  func leave(_ n: Note, as s: Note.State) {
    guard let was = files.notes[n.id], was.isOpen else { return }
    withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.15)) { pad.leaves(was); files.note(n.id) { $0.state = s } }
  }
  /// back to what it was; also hours later, out of what was done today
  func putBack(_ n: Note) { let was = pad.back(n.id)?.state ?? .open; files.note(n.id) { if !$0.isOpen { $0.state = was } } }
  func visit(_ j: Job) {
    if let u = j.url { goes(to: u.absoluteString) }
  }
  /// a page of GitHub, and nothing else
  func goes(to s: String) {
    guard let u = URL(string: s), u.scheme == "https", u.host() == "github.com" else { return }
    // (a picture or a check opens no browser)
    if Boot.shared.isStage { print("VISIT \(u)"); return }
    #if os(iOS)
    // (made-up issues have no page: GitHub would say 404)
    if Boot.shared.isDemo { told = Told(face: Face(emoji: "🎭", color: "#4E6470"), who: L("ตัวอย่าง:", "Made up:"), what: L("issue นี้ไม่มีหน้าใน GitHub", "this issue has no page on GitHub"), undo: nil); return }
    #endif
    #if os(macOS)
    Mac.open(u)
    #else
    UIApplication.shared.open(u)
    #endif
  }

  // ── whom one can ask ──
  /// oracles that have a repository and are there now
  var oracles: [Soul] { reach.board.souls.filter { s in s.id.contains("/") && s.bodies.contains { !$0.pane.isEmpty } } }
  /// (one that nobody has seen since the start is called after its folder)
  func soul(called id: String) -> Soul { if let p = Note.plugin(id) { return Soul(id: id, name: L("ปลั๊กอิน \(p)", "Plugin \(p)"), bodies: []) }; return reach.board.souls.first { $0.id == id } ?? Soul(id: id, name: Soul.plainName(id), bodies: []) }
  /// a plugin has no face of its own, and looks like no oracle
  static func face(ofPlugin id: String) -> Face { Face(emoji: "🧩", color: "#4E6470") }
  func face(of id: String) -> Face { if let p = Note.plugin(id) { return Self.face(ofPlugin: p) }; return soul(called: id).face(reach.board) }
  /// where a worktree of it can be made: one chat on each computer, its own folder before a worktree
  func homes(_ s: Soul) -> [Session] { var seen: Set<String> = []; return s.bodies.filter { !$0.pane.isEmpty }.sorted { ($0.worktree == nil ? 0 : 1) < ($1.worktree == nil ? 0 : 1) }.filter { seen.insert($0.computer).inserted } }
  func give(_ j: Job, to b: Session) {
    guard pad.givings[j.id]?.isBusy != true else { return }
    let g = Giving(j, to: b, self)
    pad.givings[j.id] = g
    g.start()
  }
  /// who has it, also when a new chat has begun there meanwhile
  func holder(_ j: Job) -> Session? { j.given.flatMap { g in reach.board.body(g) ?? reach.board.souls.lazy.flatMap(\.bodies).first { $0.spot == g && !$0.pane.isEmpty } } }
  /// It is written down where every device sees it. An issue nobody wrote a note for gets one, which says no more than that
  func gave(_ j: Job, to chat: ChatID) {
    let chat = reach.board.body(chat)?.spot ?? chat
    if let n = j.notes.first(where: { files.notes[$0.id] != nil }) { files.note(n.id) { $0.given = chat }; return }
    guard let name = j.name else { return }
    var n = Note(j.title, reads: false)
    (n.issue, n.given) = (name, chat)
    files.note([n])
  }
}

/// A task on its way to an oracle: a worktree beside its own folder, a session there, and the task as its first words. The same steps as in Oracle One (Branching.swift)
@MainActor @Observable final class Giving {
  enum Step: Equatable {
    case making, saying
    /// Claude Code asks whether it may trust the folder
    case trust(NewPane)
    /// something else stands on its screen, or nobody could look
    case asks(NewPane, String)
    /// it is there, but the first words did not go out, and why
    case half(NewPane, Session, String)
    case failed(String)
  }
  let job: Job, home: Session, name: String
  var step = Step.making
  @ObservationIgnored private let desk: Desk
  @ObservationIgnored private let words: String
  init(_ j: Job, to b: Session, _ desk: Desk) { (job, home, self.desk, words) = (j, b, desk, j.firstWords); name = desk.names[b.id] ?? b.soul }
  var isBusy: Bool { step == .making || step == .saying }
  /// "issue-12-fence-post", or its first words. Nothing in Thai can stand in the name of a branch: a name is made up then
  private var called: String { Worktree.slug((job.name.map { "issue \($0.split(separator: "#").last ?? "") " } ?? "") + job.title.split(whereSeparator: \.isWhitespace).prefix(3).joined(separator: " ")) }
  func start() { step = .making; run { try await self.go(on: self.desk.reach.branch(off: self.home.id, called: self.called)) } }
  func trust(_ r: NewPane) { step = .making; run { try await self.desk.reach.trust(r); try await self.go(on: r) } }
  /// (it is looked at anew, also when only the words are missing: whoever signed in meanwhile gets them, and nobody else)
  func again(_ r: NewPane) { step = .making; run { try await self.go(on: r) } }
  /// a no is a no: its terminal goes again
  func drop(_ r: NewPane) { step = .making; run { try await self.desk.reach.discard(r); self.end() } }
  func end() { if desk.pad.givings[job.id] === self { desk.pad.givings[job.id] = nil } }
  private func run(_ it: @escaping () async throws -> Void) { Task { do { try await it() } catch { step = .failed(Say.problem(error.localizedDescription)) } } }
  private func go(on r: NewPane) async throws {
    let now: Opened
    do { now = try await desk.reach.settle(r) } catch { step = .asks(r, Say.problem(error.localizedDescription)); return }
    switch now {
    case .trust: step = .trust(r)
    case .asks(let s): step = .asks(r, s)
    case .signedOut(let b): step = .half(r, b, L("ยังไม่มีใคร login Claude บนเครื่องนั้น พิมพ์ /login ในเทอร์มินัลของมันก่อน", "Nobody is signed in to Claude on that computer. Type /login in its terminal first."))
    case .ready(let b):
      step = .saying
      do { try await desk.reach.type(words, into: b.id) } catch { step = .half(r, b, Say.problem(error.localizedDescription)); return }
      desk.files.wrote(to: b)
      desk.gave(job, to: b.chat)
      end()
    }
  }
}

/// Notes and issues for the made-up computers: a line of every kind. They are only ever written into the temporary folder of a demo
enum DemoTasks {
  @MainActor static func seed(_ f: Files) {
    let tmp = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().path
    guard Boot.shared.store.isDemo, f.folder.resolvingSymlinksInPath().path.hasPrefix(tmp), f.notes.isEmpty, f.issues.at == 0 else { return }
    let now = Note.now, r = "demo-co/"
    func n(_ id: Int, _ min: Double, _ th: String, _ en: String, _ change: (inout Note) -> Void) -> Note {
      var n = Note(L(th, en))
      n.id = "demo-\(id)"; n.at = now - min * 60_000; n.state = .open
      change(&n)
      n.changed = n.at
      return n
    }
    f.note([
      n(1, 1, "จอหน้าบ้านดับตอนฝนตกหนักเมื่อคืน", "The screen by the door went dark in last night's rain") { $0.state = .reading },
      n(2, 6, "กราฟไฟควรดูย้อนหลังได้", "The solar chart should go further back") { $0.state = .asking; $0.question = L("ย้อนหลังได้ไกลแค่ไหน", "How far back?"); $0.choices = [L("หนึ่งเดือน", "One month"), L("หนึ่งปี", "One year"), L("ทั้งหมดที่มี", "All there is")] },
      n(3, 14, "บอกวิธีติดตั้งสถานีอากาศให้คนอื่นทำตามได้", "Write down how to set up the weather station, so that others can follow it") {
        $0.state = .proposed; $0.repo = r + "weather-station"; $0.title = L("เขียนวิธีติดตั้งตั้งแต่ต้นจนจบ", "Describe the setup from start to finish")
        $0.body = L("README บอกแค่ว่าใช้อุปกรณ์อะไร ยังไม่บอกว่าต่ออย่างไร\n\n- รายการอุปกรณ์และสาย\n- รูปการต่อสายทีละขั้น\n- วิธีดูว่าค่าแรกมาถึงแล้ว\n- ปัญหาที่พบบ่อย: ไม่มีค่า ค่าค้าง เวลาไม่ตรง", "The README names the parts, but not how they go together.\n\n- the parts and the wires\n- a picture for each step\n- how to see that the first reading has arrived\n- what often goes wrong: no reading, a reading that stands still, a wrong clock")
      },
      n(4, 25, "ซื้อสายกันน้ำ 5 เมตร", "Buy five metres of waterproof cable") { $0.reads = false },
      n(5, 48, "ทำพยากรณ์แดดของสัปดาห์หน้า ส่งให้ Homekeeper ก่อนวันจันทร์", "Make next week's sun forecast and send it to Homekeeper before Monday") { $0.title = L("พยากรณ์แดดสัปดาห์หน้า", "Sun forecast for next week"); $0.given = "s:00000000-0000-4000-8000-000000000002" },
      n(6, 80, "ใบรับรองของเว็บจะหมดอายุใน 12 วัน", "The certificate of the web page ends in 12 days") { $0.by = r + "homekeeper-oracle" },
      n(7, 130, "ถามเพื่อนบ้านเรื่องรั้ว", "Ask the neighbours about the fence") { $0.reads = false },
      n(8, 400, "เลือกรูปสามรูปไปอัดกรอบ", "Choose three photos to be framed") { $0.reads = false },
      n(9, 35, "เมื่อวานกราฟแม่น้ำหายไปสองชั่วโมง น่าจะตอนเครื่องรีสตาร์ต", "Two hours are missing in yesterday's river chart, I think when the computer restarted") { $0.title = L("กราฟแม่น้ำขาดช่วงหลังรีสตาร์ต", "The river chart has a hole after a restart"); $0.issue = r + "river-oracle#31" },
      n(10, 70, "ปลอกคอแมวแบตหมดแล้วไม่มีใครรู้", "The cat's collar ran out of battery and nobody knew") { $0.title = L("เตือนเมื่อแบตปลอกคอเหลือน้อย", "Warn when the collar's battery is low"); $0.issue = r + "petkeeper-oracle#8"; $0.joined = true },
      n(11, 1, "จ่ายค่าโดเมน", "Pay for the domain") { $0.reads = false; $0.state = .done },
      n(12, 1, "ส่งแบบโปสเตอร์ให้โรงพิมพ์", "Send the poster to the printer") { $0.reads = false; $0.state = .done },
    ], told: true)
    func i(_ name: String, _ hours: Double, _ th: String, _ en: String) -> Issue { Issue(id: name, title: L(th, en), url: "https://github.com/" + name.replacingOccurrences(of: "#", with: "/issues/"), at: now - hours * 3_600_000) }
    var b = IssueBook()
    // (one that was opened a moment ago, river-oracle#31, is not among them yet)
    b.issues = [
      i(r + "petkeeper-oracle#8", 1.2, "เตือนเมื่อแบตปลอกคอเหลือน้อย", "Warn when the collar's battery is low"), i(r + "solis-oracle#12", 3, "ตัวเลขของวันพุธไม่ตรงกับมิเตอร์", "Wednesday's numbers differ from the meter"),
      i("harbour-works/tide-oracle#4", 9, "ตารางน้ำขึ้นน้ำลงของเดือนหน้า", "The tide table for next month"), i(r + "homekeeper-oracle#19", 26, "ไฟทางเดินติดตอนกลางวัน", "The lights on the path are on by day"),
      i(r + "solis-oracle#9", 50, "ส่งออกรายงานเป็น PDF", "Export the report as a PDF"), i(r + "river-oracle#27", 75, "กล้องริมน้ำส่งภาพมืด", "The river camera sends dark pictures"),
      i("harbour-works/tide-oracle#2", 120, "ปุ่มย้อนกลับไม่ทำงานบนมือถือ", "The back button does nothing on a phone"), i(r + "pigment-oracle#5", 200, "สีของโปสเตอร์เพี้ยนตอนพิมพ์", "The poster's colours change in print"),
    ]
    // what the board makes of them: something in every column
    func more(_ name: String, _ change: (inout Issue) -> Void) { if let k = b.issues.firstIndex(where: { $0.id == r + name || $0.id == name }) { b.issues[k].isPrivate = true; change(&b.issues[k]); b.issues[k].changed = b.issues[k].changed ?? b.issues[k].at } }
    more("petkeeper-oracle#8") { ($0.labels, $0.taker, $0.sub) = (["doing"], "Petkeeper", [2, 5]) }
    more("solis-oracle#12") { $0.isPrivate = false }
    more("harbour-works/tide-oracle#4") { $0.isPrivate = false }
    more("homekeeper-oracle#19") { ($0.labels, $0.taker, $0.why, $0.changed) = (["doing", "waiting"], "Homekeeper", L("ให้ไฟดับกี่โมงดี", "At what time shall they go off?"), now - 40 * 60_000) }
    more("solis-oracle#9") { ($0.pr, $0.hasPR, $0.taker, $0.labels, $0.changed) = (14, true, "Solis", ["doing"], now - 5 * 3_600_000) }
    more("river-oracle#27") { ($0.labels, $0.taker, $0.changed) = (["doing"], "River", now - 20 * 60_000) }
    more("harbour-works/tide-oracle#2") { ($0.pr, $0.hasPR, $0.isPrivate) = (6, true, false) }
    more("pigment-oracle#5") { ($0.who, $0.sub) = (["kim"], [1, 3]) }
    b.closed = [("solis-oracle#7", 6.0, "แจ้งเตือนเมื่ออินเวอร์เตอร์เงียบ", "Say so when the inverter falls silent"), ("river-oracle#22", 28, "ส่งภาพทุกห้านาที", "Send a picture every five minutes"), ("homekeeper-oracle#16", 70, "รายงานเช้ามาก่อนเจ็ดโมง", "The morning report comes before seven")].map { (name, hours, th, en) in
      var c = i(r + name, hours + 90, th, en)
      (c.closed, c.isPrivate) = (now - hours * 3_600_000, !name.hasPrefix("river"))
      return c
    }
    b.at = now
    f.issue(b)
    f.reads(r + "solis-oracle", told: true)
  }
}
