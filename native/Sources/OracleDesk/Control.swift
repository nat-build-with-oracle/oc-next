import AppKit
import OracleCore
import OracleKit

// How an AI on this Mac works this app: `desk pin homekeeper@studio` in a terminal, or the same as tools (MCP). The app listens on a socket in its own
// folder (OracleKit/Mac/Control.swift). It arranges what one sees. It opens no session until
// the person presses the button (unless they allowed it in the settings), never says that a folder may be trusted, and lets nobody sleep without the person's yes but whoever asks for it
// themselves. To wake somebody is free (Sleep.swift), and so is a word to one who has nothing to do. What it does
// with notes is in NoteWords.swift, with the cards of the board in CardWords.swift, and with its canvas in SlateWords.swift.

/// what is asked for. from: the folder of the one who asks, and by that its name
struct Wish: Codable, Sendable { var `do`: String; var who: String?; var level: String?; var on: String?; var team: String?; var oracle: String?; var first: String?; var from: String?; var note: NoteWords?; var card: CardWords?; var canvas: SlateWords?; var chat: String?; var beside: Bool?; var wakes: Bool?; var now: Bool?; /// with what a new one runs (AgentKind.Way)
  var runs: String? }

/// What became of words for somebody (`desk tell`), for a program that does not read sentences. session: the id of the conversation in which they are, and the answer will be
struct Handed: Codable, Sendable {
  enum Did: String, Codable, Sendable, CaseIterable {
    case told, woken, works, asks, asleep, nobody, several
    /// nothing went in, and say tells why · the line broke while they went: they may be there · the person does not let an AI work this app · the app is not open
    case failed, unknown, off, closed
    /// for a script: 0 only when the words are there (2 is a command that was not understood)
    var code: Int32 { switch self { case .told, .woken: 0; case .failed: 1; case .works: 3; case .asks: 4; case .asleep: 5; case .nobody: 6; case .several: 7; case .unknown: 8; case .off: 9; case .closed: 10 } }
  }
  var did: Did, session: String?, who: String?, say: String
  /// whom the word may mean, each as one says it exactly
  var these: [String]?
  init(_ did: Did, _ say: String, session: String? = nil, who: String? = nil, these: [String]? = nil) { (self.did, self.say, self.session, self.who, self.these) = (did, say, session, who, these) }
  /// (session and who are always there, also as null)
  func encode(to e: Encoder) throws {
    var c = e.container(keyedBy: CodingKeys.self)
    try c.encode(did, forKey: .did); try c.encode(session, forKey: .session); try c.encode(who, forKey: .who); try c.encode(say, forKey: .say); try c.encodeIfPresent(these, forKey: .these)
  }
  var data: Data { let e = JSONEncoder(); e.outputFormatting = [.withoutEscapingSlashes, .sortedKeys]; return (try? e.encode(self)) ?? Data() }
}

/// the answer, as JSON
enum Reply: Sendable {
  case fine(String), no(String, [String]), all(Data)
  var data: Data {
    struct Fine: Encodable { var ok = true; var said: String }
    struct No: Encodable { var error: String; var these: [String]? }
    let e = JSONEncoder()
    // (sorted: the word "error" stands first, and by that the other end knows a no)
    e.outputFormatting = [.withoutEscapingSlashes, .sortedKeys]
    switch self {
    case .fine(let s): return (try? e.encode(Fine(said: s))) ?? Data()
    case .no(let s, let these): return (try? e.encode(No(error: s, these: these.isEmpty ? nil : these))) ?? Data()
    case .all(let d): return d
    }
  }
}

extension Control {
  @MainActor static var path: String { ProcessInfo.processInfo.environment["OC_NEXT_DESK_SOCK"] ?? Boot.shared.store.files.folder.appending(path: Lab.desk + ".sock").path }
  /// nil: another copy of the app has it
  static func desk(_ path: String, answer: @escaping @Sendable (Wish) async -> Reply) -> Control? {
    Control(path) { d in guard let w = try? JSONDecoder().decode(Wish.self, from: d) else { return Reply.no("not understood", []).data }; return await answer(w).data }
  }
}

extension Desk {
  /// whom a word means: "homekeeper", "homekeeper@studio", "homekeeper@studio/home", or the id of a session
  func find(_ word: String, asleep: Bool = false) -> [Placed] {
    let all = machines.flatMap { m in (asleep ? m.asleep : m.sessions).map { Placed(session: $0, machine: m) } }, names = names
    if let one = all.first(where: { $0.id == word }) { return [one] }
    func plain(_ s: String) -> String { let t = s.lowercased().split { !$0.isLetter && !$0.isNumber }.joined(separator: "-"); return t.hasSuffix("-oracle") ? String(t.dropLast(7)) : t }
    let p = word.split(separator: "@", maxSplits: 1).map(String.init), place = p.count > 1 ? p[1].split(separator: "/", maxSplits: 1).map { $0.lowercased() } : [], who = plain(p.first ?? "")
    return all.filter { x in
      [names[x.id] ?? "", (x.session.soul as NSString).lastPathComponent, x.session.name ?? ""].contains { plain($0) == who }
        && (place.isEmpty || x.machine.id.lowercased() == place[0]) && (place.count < 2 || x.session.hsession.lowercased() == place[1])
    }
  }
  /// how one says whom exactly
  func address(_ p: Placed) -> String { "\((names[p.id] ?? p.session.soul).lowercased().replacingOccurrences(of: " ", with: "-"))@\(p.machine.id)/\(p.session.hsession)" }

  func answer(_ w: Wish) async -> Reply {
    guard Allow.shared.commands else { let no = "the person does not let an AI work this app (Settings)"; return w.do == "tell" ? .all(Handed(.off, no).data) : .no(no, []) }
    // the window may just have been opened (the notes need no computer to answer)
    let ofNotes = w.do.hasPrefix("note_") || w.do.hasPrefix("card_") || w.do.hasPrefix("canvas_") || w.do == "board_share"
    for _ in 0..<60 where !ofNotes && machines.allSatisfy(\.isAsking) { try? await Task.sleep(for: .milliseconds(200)) }
    // (a worktree of herdr says only "solis-oracle": it is the one soul of that name)
    let key = w.from.map(Soul.key), by = key.flatMap { k in let all = reach.board.souls, like = all.filter { $0.id.hasSuffix("/" + k) }; return all.first { $0.id == k } ?? (like.count == 1 ? like[0] : nil) }
    func tell(_ what: String, _ undo: (() -> Void)? = nil) { told = Told(face: by?.face(reach.board) ?? Face(emoji: "AI", color: "#4E6470", image: nil), who: by?.name ?? (ofNotes ? key.map { ($0 as NSString).lastPathComponent } : nil) ?? "AI", what: what, undo: undo) }
    if let c = w.canvas { return await slated(w.do, c, key: key, soul: by, chat: w.chat) }
    if let c = w.card { return await carded(w.do, c, by: by?.name ?? key.map { soul(called: $0).name }, id: by?.id ?? key ?? "AI") { tell($0) } }
    if ofNotes { return noted(String(w.do.dropFirst(5)), w.note ?? NoteWords(), by: by?.id ?? key ?? "AI", tell: tell) }
    /// one, and not several
    func one() -> (Placed?, Reply) {
      guard let word = w.who, !word.isEmpty else { return (nil, .no("whom? for example homekeeper@studio", [])) }
      let hits = find(word)
      return hits.count == 1 ? (hits[0], .fine("")) : (nil, hits.isEmpty ? .no("nobody is called \(word)", []) : .no("\(word) is more than one: say which", hits.map { "\(address($0)) \($0.id)" }))
    }
    switch w.do {
    case "list": return .all(everything())
    case "pin", "unpin":
      let (p, no) = one(), on = w.do == "pin"
      guard let p else { return no }
      guard isPinned(p.session) != on else { return .fine("\(address(p)) \(on ? "is" : "is not") pinned already") }
      pin(p.session, on)
      tell(on ? L("ปักหมุด \(names[p.id] ?? "") ที่ \(p.machine.id)", "pinned \(names[p.id] ?? "") on \(p.machine.id)") : L("เลิกปักหมุด \(names[p.id] ?? "") ที่ \(p.machine.id)", "unpinned \(names[p.id] ?? "") on \(p.machine.id)")) { [weak self] in self?.pin(p.session, !on) }
      return .fine("\(on ? "pinned" : "unpinned") \(address(p))")
    case "show":
      let (p, no) = one()
      guard let p else { return no }
      guard opener == nil else { return .no("the person is opening a session right now", []) }
      if w.beside == true {
        // (never in the place of a card in whose field the person has begun to write)
        if looked(p.session) == nil, let last = opened.last, areTwo || !fitsTwo, !last.draft.isEmpty { return .no("the person is writing to \(last.session.flatMap { names[$0.id] } ?? "somebody") there right now", []) }
        let who = opened.first { $0.focus.isOn && !$0.draft.isEmpty }
        beside(p.session)
        who?.focus.take()
        tell(L("เปิด \(names[p.id] ?? "") ที่ \(p.machine.id) คู่กัน", "opened \(names[p.id] ?? "") on \(p.machine.id) beside"))
        NSApp.requestUserAttention(.informationalRequest)
        return .fine("open: \(address(p))" + (areTwo ? ", beside \(opened.first { $0.session?.id != p.id }?.session.flatMap { names[$0.id] } ?? "another one")" : ""))
      }
      point(at: p.session)
      tell(L("ให้ดู \(names[p.id] ?? "") ที่ \(p.machine.id)", "shows you \(names[p.id] ?? "") on \(p.machine.id)"))
      NSApp.requestUserAttention(.informationalRequest)
      return .fine("showing \(address(p))")
    case "level":
      // (where nothing lies on a canvas there is none to look at)
      let there = packs.filter { $0.page != nil && (hasCanvas || $0.id != Level.canvas.rawValue) }.map(\.id) + ["apps"]
      guard let p = w.level.flatMap(Page.init), there.contains(p.id) else { return .no("which level?", there) }
      let was = (level, turned, page), l: Level? = if case .level(let l) = p { l } else { nil }, name = pack(p.id)?.name ?? L("แอปทั้งหมด", "all apps")
      // (the first page stays as the person has chosen it)
      if let l { show(l, walks: true) } else { show(p) }
      tell(l.flatMap { $0.isList ? L("กางถึงระดับ\($0.words)", "unfolded as far as \($0.words.lowercased())") : nil } ?? L("เปิดหน้า\(name)", "opened \(name)")) { [weak self] in self?.show(was.0, turned: was.1, walks: true); if self?.page != was.2 { self?.show(was.2) } }
      return .fine("showing \(p.id)")
    case "new": return await ready(w, tell: { tell($0) })
    case "sleep": return doze(w, by: by) { told = $0 }
    case "wake": return await rouse(w, by: by) { tell($0) }
    case "tell": return .all(await hand(w, by: by) { tell($0) }.data)
    default: return .no("I know list, pin, unpin, show, level, new, sleep, wake, tell, note, card, board and canvas", [])
    }
  }
  /// The page for a new session, filled in. The button is the person's
  private func ready(_ w: Wish, tell: (String) -> Void) async -> Reply {
    guard opener == nil else { return .no("the person is opening a session right now", []) }
    let there = machines.filter { !$0.isLost && !$0.crews.isEmpty }
    guard let m = there.first(where: { $0.id.lowercased() == w.on?.lowercased() }) else { return .no("on which computer?", there.map(\.id)) }
    var crew: Crew?
    if let t = w.team?.lowercased() { crew = m.crews.first { $0.session.lowercased() == t }; if crew == nil { return .no("in which team of \(m.id)?", m.crews.map(\.session)) } }
    guard let o = w.oracle, !o.isEmpty else { return .no("which oracle?", []) }
    start(m, crew)
    guard let page = opener else { return .no("not now", []) }
    for _ in 0..<150 where page.isLooking { try? await Task.sleep(for: .milliseconds(100)) }
    if let r = w.runs, !r.isEmpty {
      for _ in 0..<150 where !page.knowsWays { try? await Task.sleep(for: .milliseconds(100)) }
      guard let way = page.ways.first(where: { $0.id == r.lowercased() || $0.name.lowercased() == r.lowercased() }) else { let all = page.ways.map(\.id); leave(); return .no("\(r) is not on \(m.id): with what then?", all) }
      page.pick(way: way.id)
    }
    page.search = o
    let hits = page.found, exact = hits.filter { $0.soul.lowercased() == o.lowercased() || ($0.soul as NSString).lastPathComponent.lowercased() == o.lowercased() || $0.name.lowercased() == o.lowercased() }
    guard let f = exact.count == 1 ? exact[0] : hits.count == 1 ? hits[0] : nil else { leave(); return .no(hits.isEmpty ? "\(m.id) has no folder of \(o)" : "\(o) is more than one: say which", hits.prefix(12).map(\.soul)) }
    (page.folder, page.words) = (f, w.first ?? "")
    NSApp.requestUserAttention(.informationalRequest)
    guard Allow.shared.opens else {
      tell(L("เตรียม session ของ \(f.name) บน \(m.id) ไว้ให้ กดเปิดเมื่อพร้อม", "prepared a session of \(f.name) on \(m.id). Press Open when you are ready"))
      return .fine("the page is filled in: \(f.soul) on \(m.id)\(page.way == AgentKind.way(nil) ? "" : ", with \(page.way.name)"). The person opens it, or not")
    }
    page.open()
    tell(L("เปิด session ของ \(f.name) บน \(m.id)", "opens a session of \(f.name) on \(m.id)"))
    for _ in 0..<700 where page.isBusy { try? await Task.sleep(for: .milliseconds(100)) }
    if opener == nil, let id = fresh, let s = machines.flatMap(\.sessions).first(where: { $0.id == id }) { return .fine("open: \(address(Placed(session: s, machine: m))) \(id)") }
    return .no("it is not open: the person has to look at the page", [])
  }
  /// Whoever asks for itself sleeps when its turn is over. For anybody else the person is asked: the yes is a press in the app
  private func doze(_ w: Wish, by: Soul?, ask: (Told) -> Void) -> Reply {
    let all = machines.flatMap { m in m.sessions.map { Placed(session: $0, machine: m) } }, me = w.chat.flatMap { c in all.first { $0.session.session == c } }
    let word = w.who ?? "", hits = word.isEmpty || word == "me" ? me.map { [$0] } ?? [] : find(word)
    guard let p = hits.count == 1 ? hits[0] : hits.first(where: { $0.id == me?.id }) else { return hits.isEmpty ? .no(word.isEmpty || word == "me" ? "whom? You are nobody this app sees at work" : "nobody awake is called \(word)", []) : .no("\(word) is more than one: say which", hits.map { "\(address($0)) \($0.id)" }) }
    guard canSleep(p.session) else { return .no("\(address(p)) cannot be let sleep from here", []) }
    if p.id == me?.id {
      Task { [weak self] in
        for _ in 0..<600 {
          try? await Task.sleep(for: .milliseconds(500))
          guard let self, let s = self.machines.flatMap(\.sessions).first(where: { $0.id == p.id }) else { return }
          if Mood(s) != .works { Resting.shared.ask(s.id, [.works]); Resting.shared.knows(s.id, Resting.Serves([])); self.letSleep(s, sure: true); return }
        }
      }
      return .fine("good night: \(address(p)) sleeps when this turn is over. Whoever writes to you wakes you, in the same conversation. A server that you have started goes on: end it before, if nobody needs it")
    }
    ask(Told(face: by?.face(reach.board) ?? Face(emoji: "AI", color: "#4E6470", image: nil), who: by?.name ?? "AI", what: L("อยากให้ \(names[p.id] ?? "") ที่ \(p.machine.id) หลับ", "wants \(names[p.id] ?? "") on \(p.machine.id) to sleep"), undo: nil, yes: (Resting.sleep, { [weak self] in self?.letSleep(p.session, sure: true) }), seconds: 60, waits: true))
    NSApp.requestUserAttention(.informationalRequest)
    return .fine("the person is asked: \(address(p)) sleeps when they press, or not")
  }
  private func rouse(_ w: Wish, by: Soul?, tell: (String) -> Void) async -> Reply {
    guard let word = w.who, !word.isEmpty else { return .no("whom? for example homekeeper@studio", []) }
    let hits = find(word, asleep: true)
    guard hits.count == 1 else { let up = find(word); return hits.isEmpty ? up.isEmpty ? .no("nobody is called \(word)", []) : .no("\(address(up[0])) is awake", []) : .no("\(word) is more than one: say which", hits.map { "\(address($0)) \($0.id)" }) }
    let p = hits[0], words = (w.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    tell(L("ปลุก \(names[p.id] ?? "") ที่ \(p.machine.id)", "wakes \(names[p.id] ?? "") on \(p.machine.id)"))
    do {
      if words.isEmpty { if !(await Resting.shared.wake(p.id, reach)) { if Resting.shared.stands[p.id] != nil { read(p.session) }; return .no(Resting.shared.trouble[p.id] ?? "it comes up, and asks the person something first", []) } }
      else { try await reach.type(marked(words, by: by), into: p.id) }
    } catch { return .no(Say.problem(error.localizedDescription), []) }
    return .fine("awake: \(address(p))" + (words.isEmpty ? "" : ", and it has your words"))
  }
  /// whose words they are stands before them, as when agents write to each other
  /// (and on which computer they were said: this one. It was the one of whoever reads them)
  private func marked(_ words: String, by: Soul?) -> String { "[\(machines.first(where: \.isHere)?.id ?? "this Mac"): \(by?.name ?? "an agent"), desk] " + words }
  /// Words for somebody, the way the app itself sends them (Reach.type): what a person has begun to write there is put aside and comes back. Who is awake comes before one of that name who sleeps.
  /// One that asks the person something never gets them, they would be its answer; one that works only with now, and one that sleeps only with wakes
  private func hand(_ w: Wish, by: Soul?, tell: (String) -> Void) async -> Handed {
    let words = (w.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    guard let word = w.who, !word.isEmpty else { return Handed(.failed, "whom? for example homekeeper@studio") }
    guard !words.isEmpty else { return Handed(.failed, "what shall I tell \(word)?") }
    func who() -> [Placed] { let up = find(word); return up.isEmpty ? find(word, asleep: true) : up }
    // (the window may just have been opened, and this one is on a computer that has not answered yet)
    for _ in 0..<60 where who().isEmpty && machines.contains(where: \.isAsking) { try? await Task.sleep(for: .milliseconds(200)) }
    let hits = who()
    guard hits.count < 2 else { return Handed(.several, "\(word) is more than one: say which", these: hits.map { "\(address($0)) \($0.id)" }) }
    guard let p = hits.first else {
      let lost = machines.filter(\.isLost).map(\.id), place = word.split(separator: "@", maxSplits: 1).dropFirst().first?.split(separator: "/").first?.lowercased()
      if let m = lost.first(where: { $0.lowercased() == place }) { return Handed(.failed, "\(m) does not answer: nobody can say whether \(word) is there") }
      return Handed(.nobody, "nobody is called \(word)" + (lost.isEmpty ? "" : ". No answer from \(lost.joined(separator: ", "))"))
    }
    let to = address(p), name = names[p.id] ?? "", sleeps = p.session.isAsleep
    func said(_ did: Handed.Did, _ say: String) -> Handed { Handed(did, say, session: p.session.session, who: to) }
    let asleep = said(.asleep, "\(to) sleeps: with --wake it is woken, and hears your words"), asks = said(.asks, "\(to) asks the person something: your words would be taken for the answer, and were not sent")
    if sleeps, w.wakes != true { return asleep }
    if Mood(p.session) == .needs { return asks }
    do { try await reach.tell(marked(words, by: by), into: p.id, wakes: w.wakes == true, now: w.now == true) } catch {
      let e = error as? PurrError, why = Say.problem(e?.message ?? error.localizedDescription)
      switch e?.message {
      case PurrError.atWork: return said(.works, "\(to) is at work: with --now it gets your words all the same, and reads them in between")
      case PurrError.asks, PurrError.notReady: return asks
      case PurrError.trust: return said(.asks, "\(to) comes up, and asks the person first whether it may trust its folder: your words were not sent")
      case "it sleeps": return asleep
      default: return e?.status == 0 ? said(.unknown, "nobody can say whether \(to) has your words: \(why)") : said(.failed, "\(to) does not have your words: \(why)")
      }
    }
    tell(sleeps ? L("ปลุก \(name) ที่ \(p.machine.id) แล้วฝากข้อความให้", "woke \(name) on \(p.machine.id) with a message") : L("เขียนถึง \(name) ที่ \(p.machine.id)", "wrote to \(name) on \(p.machine.id)"))
    return said(sleeps ? .woken : .told, sleeps ? "awake: \(to), and it has your words" : "\(to) has your words")
  }
  /// every computer, team and session, for a program
  private func everything() -> Data {
    struct S: Encodable { var oracle, state, about, at, id: String; var pinned: Bool }
    struct T: Encodable { var name, account: String; var sessions: [S]; var asleep: [S]? }
    struct C: Encodable { var name: String; var kind: String?; var here, answers: Bool; var why: String?; var teams: [T] }
    struct A: Encodable { var sessions: Int; var working, waiting, asleep: Int; var computers: [C] }
    let all = machines, names = names, words = ["waiting", "working", "finished", "free"]
    let out = A(sessions: all.flatMap(\.sessions).count, working: all.flatMap(\.sessions).count(.works), waiting: all.flatMap(\.sessions).count(.needs), asleep: all.flatMap(\.asleep).count, computers: all.map { m in
      C(name: m.id, kind: m.accounts.lazy.compactMap(\.kind).first?.rawValue, here: m.isHere, answers: !m.isLost, why: m.isLost ? m.troubles.first?.why : nil, teams: m.crews.map { c in
        T(name: c.session, account: c.user, sessions: c.sessions.map { S(oracle: names[$0.id] ?? $0.soul, state: words[Mood($0).rawValue], about: $0.about(me), at: address(Placed(session: $0, machine: m)), id: $0.id, pinned: isPinned($0)) },
          asleep: c.asleep.isEmpty ? nil : c.asleep.map { S(oracle: names[$0.id] ?? $0.soul, state: "asleep", about: $0.about(me), at: address(Placed(session: $0, machine: m)), id: $0.id, pinned: isPinned($0)) })
      })
    })
    let e = JSONEncoder()
    e.outputFormatting = [.withoutEscapingSlashes, .sortedKeys]
    return (try? e.encode(out)) ?? Data()
  }
}

/// what the person lets an AI do here
@MainActor @Observable final class Allow {
  static let shared = Allow()
  private let d = UserDefaults.standard
  /// arrange the page
  var commands: Bool { didSet { d.set(commands, forKey: "aiCommands") } }
  /// lay something on its canvas
  var canvas: Bool { didSet { d.set(canvas, forKey: "aiCanvas") } }
  /// open a session without a press of the button
  var opens: Bool { didSet { d.set(opens, forKey: "aiOpens") } }
  private init() { (commands, canvas, opens) = (UserDefaults.standard.object(forKey: "aiCommands") as? Bool ?? true, UserDefaults.standard.object(forKey: "aiCanvas") as? Bool ?? true, UserDefaults.standard.bool(forKey: "aiOpens")) }
}
