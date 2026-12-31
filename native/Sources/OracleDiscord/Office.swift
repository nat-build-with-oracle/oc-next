import Foundation
import Observation
import OracleCore
import OracleKit

/// What the pages ask for, and all they know. A package of Oracle Desk would ask for the same
@MainActor protocol PostOffice: AnyObject, Observable {
  var bots: [BotNow] { get }
  var lanes: [Lane] { get }
  /// what was given up, or heard without an answer: for a person to look at
  var left: [Mail] { get }
  var answered: Int { get }
  var trouble: String? { get }
  /// "": everybody's
  var rules: [String: Rule] { get }
  /// nil: done. Else what went wrong
  func act(_ d: Deed) async -> String?
  /// who else on this Mac runs a Discord plugin in this folder
  func others(in folder: String) async -> Int
  /// oracles of this account that a bot can belong to
  var homes: [(name: String, folder: String)] { get }
  /// what an oracle answers with: the path of a small program of ours
  var command: String { get }
}
enum Deed: Sendable {
  /// register: a bot without an id gets one from its folder. retry: the same tokens once more, after something was put right on Discord's page
  case register(Bot, token: String, people: [String]), token(String, String), retry
  case hold(String, Bool), now(String), again(String, String), rule(String, Rule?)
  /// takeOut: one that waits, or one that got no answer: it does not stand anywhere any more. look: this oracle's chat in Oracle One, where its question can be answered
  case takeOut(String, String), look(String)
}
struct BotNow: Identifiable, Equatable { var bot: Bot; var name: String; var face: Face? = nil; var isHeld = false; var line: Gateway.Line; var doing: Doing; var waits: Int; var id: String { bot.id } }
/// one oracle, and what waits for it
/// goesTogether: all that wait will go in one piece
struct Lane: Identifiable, Equatable { var bot: Bot; var name: String; var face: Face? = nil; var goesTogether = true; var doing: Doing; var why: Why?; var waits: [Mail]; var open: [Mail]; var isHeld: Bool; var id: String { bot.id } }

/// The office: seat → buffer → dispatcher → oracle, and the answer back
@MainActor @Observable final class Office: PostOffice {
  private(set) var bots: [BotNow] = []
  private(set) var lanes: [Lane] = []
  private(set) var left: [Mail] = []
  private(set) var answered = 0
  private(set) var trouble: String?
  private(set) var rules: [String: Rule] = [:]

  @ObservationIgnored let way: Way
  @ObservationIgnored private let buffer: Buffer
  @ObservationIgnored private let gateway: Gateway
  @ObservationIgnored private let vault: Vault
  @ObservationIgnored private let folder: URL
  /// the pictures the person, or an oracle itself, has chosen: the other apps show the same
  @ObservationIgnored private let pictures: URL?
  @ObservationIgnored private var tidied = 0.0
  /// where each lives and what it did, when the core looked round last
  @ObservationIgnored private var known: [String: String] = [:]
  @ObservationIgnored private let pace: Pace
  @ObservationIgnored private var all: [Bot] = []
  @ObservationIgnored private var seats: [String: Seat] = [:]
  /// for whom something goes on just now, and who is to be looked at once more after it
  @ObservationIgnored private var busy: Set<String> = []
  @ObservationIgnored private var again: Set<String> = []
  /// the one next moment at which something is due, for each
  @ObservationIgnored private var timers: [String: Task<Void, Never>] = [:]
  @ObservationIgnored private var nexts: [String: Double] = [:]
  @ObservationIgnored private var waiters: [String: Waiter] = [:]
  @ObservationIgnored private var held: Set<String> = []
  /// pieces for which a lost Return was pressed, and those whose answer is on its way at this moment
  @ObservationIgnored private var pressed: Set<String> = []
  @ObservationIgnored private var answering: Set<String> = []
  /// what was answered while the app was closed goes out just now
  @ObservationIgnored private var isLate = false
  /// since when nobody is seen there, and since when a bot is online and its messages do not come in
  @ObservationIgnored private var gone: [String: Double] = [:]
  @ObservationIgnored private var deaf: [String: Double] = [:]
  /// since when something holds it up that herdr does not know of: words in its field, a question on its screen
  @ObservationIgnored private var unseen: [String: Double] = [:]
  /// (while something is on its way macOS shall not put this app aside because nobody looks at it)
  @ObservationIgnored private var activity: NSObjectProtocol?
  @ObservationIgnored private var rising: Set<String> = []
  @ObservationIgnored private var wakes: [String: (tries: Int, at: Double)] = [:]
  /// those that stand at "do you trust this folder?" when one wakes them
  @ObservationIgnored private var trusts: Set<String> = []
  @ObservationIgnored private var whys: [String: Why] = [:]
  /// what went wrong here (what went wrong at the gateway it says itself)
  @ObservationIgnored private var broke: String?
  /// somebody can see the window
  @ObservationIgnored var isSeen = true { didSet { if isSeen, !oldValue { Task { await way.look(); tickAll() } }; rests() } }
  @ObservationIgnored let command: String
  private static var now: Double { Date.now.timeIntervalSince1970 }

  init(folder: URL, reach: Reach, vault: Vault, script: URL?, api: String?, pace: Pace, pictures: URL? = nil) throws {
    self.pictures = pictures
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    buffer = try Buffer(folder.appending(path: "buffer.sqlite"))
    gateway = Gateway(folder: folder, script: script, api: api, vault: vault)
    (self.folder, way, self.vault, self.pace) = (folder, Way(reach), vault, pace)
    command = folder.appending(path: "discord").path
  }
  func start() {
    // the command an oracle answers with. It names this app where it lies now
    let me = Bundle.main.executablePath ?? CommandLine.arguments[0]
    let words = "#!/bin/sh\n# answers a message from Discord by way of Oracle Discord\nOC_NEXT_DISCORD_SOCK=\(Self.quoted(folder.path + "/answer.sock")) exec \(Self.quoted(me)) tell \"$@\"\n"
    try? words.write(toFile: command, atomically: true, encoding: .utf8)
    try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: command)
    rules = (try? buffer.rules()) ?? [:]
    all = (try? buffer.bots()) ?? []
    held = (try? buffer.held()) ?? []
    way.holder = (try? buffer.holders()) ?? [:]
    gateway.changed = { [weak self] in self?.show() }
    // (a seat is taken when the gateway is there, and nobody knocks at a door that is not)
    gateway.isUp = { [weak self] in guard let self else { return }; for b in self.all { self.sit(b) } }
    Task { await gateway.start(all) }
    Task { [weak self] in
      guard let events = self?.way.reach.events() else { return }
      do { for try await _ in events { self?.hears() } } catch {}
    }
    show(); tickAll()
  }
  private static func quoted(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }
  func stop() { for s in seats.values { s.close() }; for w in waiters.values { w.end() }; gateway.drop() }

  private func sit(_ b: Bot) {
    seats[b.id]?.close()
    let s = Seat(b, door: { [weak self] in self?.gateway.door }) { [weak self] m in
      guard let self else { return false }
      do { try self.buffer.add(m) } catch { self.broke = (error as? Buffer.Trouble)?.words ?? "\(error)"; self.show(); return false }
      self.tick(b.id); return true
    }
    s.changed = { [weak self] in self?.show(); self?.late() }
    seats[b.id] = s; s.open()
  }
  func rule(_ bot: String) -> Rule { var r = rules[bot] ?? rules[""] ?? Rule(); r.isHeld = held.contains(bot); return r }

  // ── the dispatcher at work: one thing at a time for each oracle ──
  /// Something has changed somewhere: most of it is another oracle's transcript that has grown. Only whose own terminal is another one, or does something else, is looked at
  private func hears() {
    for b in all {
      let x = way.body(b), now = "\(x?.hsession ?? "") \(x?.pane ?? "") \(x?.session ?? "") \(x?.status ?? "")"
      if known[b.id] != now || whys[b.id] == .away || whys[b.id] == .asleep { known[b.id] = now; tick(b.id) }
    }
    show()
  }
  private func tickAll() {
    if Self.now - tidied > 43_200 { tidied = Self.now; try? buffer.tidy(tidied); forgetRefused() }
    for b in all { tick(b.id) }
    show()
  }
  private func face(_ b: Bot) -> Face? {
    let key = Soul.key(b.folder), f = way.reach.board.faces[key], name = (key as NSString).lastPathComponent.lowercased()
    let own = pictures.flatMap { p in ["png", "jpg", "jpeg", "webp"].map { p.appending(path: "\(name).\($0)") }.first { FileManager.default.fileExists(atPath: $0.path) } }
    return own.map { Face(emoji: f?.emoji ?? "", color: f?.color ?? OracleStore.colour(key), image: $0) } ?? f
  }
  private func tick(_ id: String) {
    guard let b = all.first(where: { $0.id == id }) else { return }
    guard busy.insert(id).inserted else { again.insert(id); return }
    Task {
      repeat { again.remove(id); await turn(b) } while again.contains(id)
      busy.remove(id); show(); rests()
    }
  }
  /// something is due then. Of several moments the first one counts, and after it everything is looked at anew
  private func next(_ id: String, _ t: Double) { nexts[id] = min(nexts[id] ?? .infinity, t) }
  private func setClock(_ id: String) {
    timers[id]?.cancel(); timers[id] = nil
    guard let t = nexts[id], t.isFinite else { return }
    timers[id] = Task { try? await Task.sleep(for: .seconds(min(max(0.05, t - Self.now + 0.05), 86_400))); if !Task.isCancelled { tick(id) } }
  }
  private func open(_ b: Bot) throws -> [Mail] { try buffer.mails(b.id, [.given, .heard]).filter { !$0.isQuiet } }
  private func turn(_ b: Bot) async {
    nexts[b.id] = nil
    defer { setClock(b.id) }
    do {
      let r = rule(b.id)
      for m in Dispatcher.expired(try buffer.mails(b.id, [.waits]), r, now: Self.now) {
        try buffer.giveUp(m, at: Self.now)
        // (the sign stands on the message in Discord: whoever wrote it sees that nobody took it)
        let seat = seats[b.id]
        Task { _ = await seat?.call("react", ["chat_id": m.chat, "message_id": m.id, "emoji": "⌛"]) }
      }
      let old = try buffer.mails(b.id, [.waits])
      guard try !old.isEmpty || !open(b).isEmpty else { whys[b.id] = nil; waiters[b.id]?.end(); return }
      if let first = old.map(\.at).min() { next(b.id, first + r.hours * 3600 + 1) }
      if rising.contains(b.id) { whys[b.id] = .waking; return }
      // (held, and nothing on its way: what its terminal shows makes no difference)
      if r.isHeld, !old.contains(where: \.isNow), try open(b).isEmpty { whys[b.id] = .held; waiters[b.id]?.end(); return }
      // its own terminal is looked at now: what is known of it from before may be a minute old
      let s = await way.sight(b)
      // (nobody has said yet who is there: a moment more. herdr does not run here: that is looked at once a minute)
      guard way.knows else { whys[b.id] = .away; next(b.id, Self.now + (way.isMute ? 60 : 2)); return }
      await follow(b, s)
      // (read now, when nobody has to be waited for any more: the person may have taken one out meanwhile, or held them all)
      let waiting = try buffer.mails(b.id, [.waits]), isOpen = try !open(b).isEmpty
      switch Dispatcher.decide(waiting, isOpen: isOpen, s.doing, rule(b.id), now: Self.now, wakeAt: wakes[b.id]?.at, pace: pace) {
      case .nothing: whys[b.id] = nil
      case .wait(let why, let until): whys[b.id] = why == .wakeFailed(until: nil) && trusts.contains(b.id) ? .trust : why; if let until { next(b.id, until) }
      case .wake(let piece): if let x = s.body { whys[b.id] = .waking; wake(b, x, with: piece); return }
      case .go(let piece): whys[b.id] = nil; if let x = s.body { await give(piece, to: b, x); return }
      }
      watch(b, s)
      broke = nil
    } catch { broke = (error as? Buffer.Trouble)?.words ?? "\(error)"; next(b.id, Self.now + 30) }
  }
  /// herdr tells when it does something else. A question on the screen and words in the field it does not know of: for these one looks again now and then, at this one terminal
  private func watch(_ b: Bot, _ s: Way.Sight) {
    let w = waiters[b.id] ?? { let w = Waiter(); waiters[b.id] = w; return w }()
    guard let x = s.body, let g = s.glance else {
      w.end()
      // (its terminal is there and says nothing; or it sleeps, or is not there, and somebody else may bring it back)
      next(b.id, Self.now + (s.body?.pane.isEmpty == false ? 20 : 60))
      return
    }
    switch s.doing {
    case .works, .asks, .typing:
      // (words may stand in a field for days: the longer something goes on that herdr does not know of, the more seldom one looks, up to five minutes)
      let isTold = g.status == "working" || g.status == "blocked", since = isTold ? nil : unseen[b.id] ?? Self.now
      unseen[b.id] = since
      w.wait(x, from: g.status, atMost: since.map { min(300, max(pace.field, (Self.now - $0) / 8)) } ?? 60) { [weak self] in self?.tick(b.id) }
    default: unseen[b.id] = nil; w.end()
    }
  }
  private func give(_ mails: [Mail], to b: Bot, _ x: Body) async {
    let n = Letter.number()
    do {
      // (written down before the words go out: whoever finds it later looks whether they arrived)
      let mails = try buffer.give(mails, as: n, at: Self.now), who = "\(x.hsession) \(x.pane) \(x.session)"
      guard !mails.isEmpty else { next(b.id, Self.now); return }
      if way.holder[b.id] != who { way.holder[b.id] = who; try? buffer.holds(b.id, who) }
      wakes[b.id] = nil
      show()
      do { try await way.reach.type(Letter.words(mails, piece: n, command: command), into: x.id) } catch let e as PurrError where [8, 9, 404, 409].contains(e.status) || e.message.contains("agent_not_ready") {
        // It asks something, or is not in that pane any more: nothing went in. Or herdr takes no words for it, and the core has tried that for twenty seconds: then not again at once
        try buffer.back(n, at: Self.now); next(b.id, Self.now + (e.message.contains("agent_not_ready") ? 60 : 2)); return
      } catch {
        // it may be there all the same: `follow` looks
      }
      // (from now on one waits for it: to type it in may have taken long)
      try buffer.move(n, to: .given, at: Self.now)
      next(b.id, Self.now + 0.3)
    } catch { broke = (error as? Buffer.Trouble)?.words ?? "\(error)"; next(b.id, Self.now + 30) }
  }
  /// what became of the pieces that went out
  private func follow(_ b: Bot, _ s: Way.Sight) async {
    let all = Dictionary(grouping: (try? open(b)) ?? [], by: { $0.piece ?? "" }).filter { !$0.key.isEmpty }
    guard !all.isEmpty else { return }
    // (its terminal is there and could not be read: that says nothing about what became of them)
    if s.doing == .away, s.body?.pane.isEmpty == false { next(b.id, Self.now + 20); return }
    // (one look may miss it: only who stays away is gone)
    if s.doing == .away || s.doing == .asleep { gone[b.id] = gone[b.id] ?? Self.now } else { gone[b.id] = nil }
    let given = all.filter { $0.value[0].stand == .given }.map(\.key)
    let heard = given.isEmpty ? [] : await way.hears(given, b)
    for (n, mails) in all.sorted(by: { $0.value[0].moved < $1.value[0].moved }) {
      let m = mails[0], now = Self.now
      if m.stand == .given {
        guard let heard else { next(b.id, now + 10); continue }
        if heard.contains(n) { goes(b) { try buffer.move(n, to: .heard, at: now) }; continue }
        guard now - m.moved > pace.lost else { next(b.id, min(m.moved + pace.lost + 0.1, now + max(0.4, now - m.moved))); continue }
        switch s.doing {
        // (it may stand in its line: that is seen when its turn is over)
        case .works, .asks, .waking: break
        case .typing:
          // our own words, and nobody sent them: a Return got lost. Pressed once, and only while it is these words that stand there
          if case .words(let w) = s.glance?.field, Glance.isOurs(w, Letter.words(mails, piece: n, command: command)), let x = s.body, pressed.insert(n).inserted { await way.enter(x); next(b.id, now + 1) }
        default: goes(b) { try buffer.back(n, at: now) }
        }
        continue
      }
      switch s.doing {
      case .works, .asks, .waking: break
      // it could not even begin: these words wait until it can
      case .limit, .signedOut: goes(b) { try buffer.back(n, at: now) }
      case .free, .typing, .asleep, .away:
        // its turn is over
        let end = max(s.glance?.said ?? gone[b.id] ?? now, m.moved) + pace.quiet
        if now >= end { goes(b) { try buffer.move(n, to: .heard, quiet: true, at: now) } } else { next(b.id, end) }
      }
    }
  }
  /// it went on, and one looks at once what comes next. When it could not be written down, not at once
  private func goes(_ b: Bot, _ what: () throws -> Void) { do { try what(); next(b.id, Self.now + 0.2) } catch { broke = (error as? Buffer.Trouble)?.words ?? "\(error)"; next(b.id, Self.now + 30) } }
  /// The words themselves wake it: the core puts them in when its prompt is there, and what the person had begun to write there comes back after them
  private func wake(_ b: Bot, _ x: Body, with mails: [Mail]) {
    guard rising.insert(b.id).inserted else { return }
    Task {
      let n = Letter.number()
      var isIn = false
      do {
        let mails = try buffer.give(mails, as: n, at: Self.now)
        if mails.isEmpty { rising.remove(b.id); tick(b.id); return }
        show()
        do { try await way.reach.type(Letter.words(mails, piece: n, command: command), into: x.id); isIn = true } catch let e as PurrError where e.status == 0 {
          // (nobody knows: `follow` looks whether they are there)
          isIn = true
        } catch let e as PurrError where e.status == 422 {
          // it asks whether it may trust its folder. To try again answers nothing: that is the person's
          trusts.insert(b.id)
        } catch {}
        if isIn { try buffer.move(n, to: .given, at: Self.now) } else { try buffer.back(n, at: Self.now) }
      } catch { broke = (error as? Buffer.Trouble)?.words ?? "\(error)" }
      await way.look()
      if isIn, let y = way.body(b), !y.pane.isEmpty { let who = "\(y.hsession) \(y.pane) \(y.session)"; way.holder[b.id] = who; try? buffer.holds(b.id, who) }
      rising.remove(b.id)
      // (somebody else may have woken it in the same moment, or it stands there and asks something: then it does not sleep any more, and that is seen at the next look)
      if isIn || way.body(b)?.pane.isEmpty == false { wakes[b.id] = nil; trusts.remove(b.id) } else {
        let k = wakes[b.id]?.tries ?? 0
        wakes[b.id] = (k + 1, k < pace.wakes.count && !trusts.contains(b.id) ? Self.now + pace.wakes[k] : .infinity)
      }
      tick(b.id)
    }
  }
  /// who is there is looked up once a minute while that matters to somebody, and else hardly ever
  private func rests() {
    // (those that are only held go nowhere)
    let isStill = !lanes.contains { !$0.isHeld || !$0.open.isEmpty }
    way.rests(!isSeen && isStill)
    if isStill { activity.map(ProcessInfo.processInfo.endActivity); activity = nil } else if activity == nil { activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "messages are on their way") }
  }

  // ── the answer ──
  /// more: it is answered already, and the oracle has something to add
  func answer(_ piece: String, _ words: String, more: Bool = false) async -> Seat.Said {
    // (what comes by way of <<'…' ends with a line break that nobody said)
    let n = piece.uppercased(), all = (try? buffer.piece(n)) ?? [], words = words.trimmingCharacters(in: .newlines)
    guard let last = all.last else { return .init(ok: false, text: "there is no message #\(n)") }
    if let no = Letter.refuses(words) { return .init(ok: false, text: no) }
    // (once: an oracle that is not sure whether its answer went out says it again, and it would stand there twice)
    if !more, all.allSatisfy({ $0.stand == .answered }) { return .init(ok: false, text: "#\(n) is answered already, and nothing was sent. If you have something to add: \(command) more \(n) \"your words\"") }
    guard answering.insert(n).inserted else { return .init(ok: false, text: "an answer to #\(n) is on its way at this moment; nothing was sent now") }
    defer { answering.remove(n) }
    // (the gateway starts anew when a bot is registered: a moment, and it is there again)
    for _ in 0..<60 where seats[last.bot]?.isThere != true { try? await Task.sleep(for: .milliseconds(250)) }
    guard let seat = seats[last.bot], seat.isThere else { return .init(ok: false, text: "the gateway is not there. Nothing was sent: try again in some minutes") }
    let r = await seat.call("reply", ["chat_id": last.chat, "text": words, "reply_to": last.id])
    // (r.isIn: the gateway has it in its book, and what becomes of it there is its own work)
    if r.ok || r.isIn {
      try? buffer.move(n, to: .answered, at: Self.now); tick(last.bot); show()
      // (its turn ends in a moment, and nobody waits for that any more: else the page would say "at work" until the next look round)
      if isSeen { Task { try? await Task.sleep(for: .seconds(pace.quiet)); await way.look(); show() } }
    }
    return r
  }
  /// The files that came with a piece: the gateway fetches them, and the oracle is told where they lie. Only from Discord, and only those of this piece
  func files(_ piece: String) async -> Seat.Said {
    let n = piece.uppercased(), all = ((try? buffer.piece(n)) ?? []).filter { Letter.hasFiles($0) }
    guard let bot = all.last?.bot else { return .init(ok: false, text: "no files came with #\(n)") }
    guard let seat = seats[bot], seat.isThere else { return .init(ok: false, text: "the gateway is not there: try again in some minutes") }
    var said: [String] = [], isOk = true
    for m in all {
      let r = await seat.call("download_attachment", ["chat_id": m.chat, "message_id": m.id], within: 45, late: .init(ok: false, text: "it takes too long: try again"))
      said.append(r.text); isOk = isOk && r.ok
    }
    return .init(ok: isOk, text: said.joined(separator: "\n"))
  }
  /// What oracles answered while this app was closed: `discord answer` left it in a folder (Tell.keep). They go out when the seat is there again, one after the other. One that cannot go is put aside
  private func late() {
    guard !isLate else { return }
    isLate = true
    Task {
      defer { isLate = false }
      let f = folder.appending(path: "answers")
      for u in ((try? FileManager.default.contentsOfDirectory(at: f, includingPropertiesForKeys: nil)) ?? []).filter({ $0.pathExtension == "json" }).sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
        guard let w = (try? Data(contentsOf: u)).flatMap({ try? JSONDecoder().decode(Wish.self, from: $0) }) else { aside(u); continue }
        // (the buffer cannot be read just now: another time)
        guard let asked = try? buffer.piece(w.piece.uppercased()) else { return }
        guard let bot = asked.last?.bot else { aside(u); continue }
        guard seats[bot]?.isThere == true else { continue }
        let r = await answer(w.piece, w.words, more: w.does == "more")
        if r.ok || r.text.contains("answered already") { try? FileManager.default.removeItem(at: u) } else if seats[bot]?.isThere == true { aside(u) }
      }
    }
  }
  /// (as long as the buffer keeps what is through)
  private func forgetRefused() {
    let f = folder.appending(path: "answers/refused")
    for u in (try? FileManager.default.contentsOfDirectory(at: f, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] where (try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate).flatMap({ $0 }).map({ $0.timeIntervalSinceNow < -7 * 86_400 }) == true { try? FileManager.default.removeItem(at: u) }
  }
  private func aside(_ u: URL) {
    let f = u.deletingLastPathComponent().appending(path: "refused")
    try? FileManager.default.createDirectory(at: f, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    try? FileManager.default.moveItem(at: u, to: f.appending(path: u.lastPathComponent))
  }

  // ── what a person does ──
  func act(_ d: Deed) async -> String? {
    do {
      switch d {
      case .register(var b, let token, let people):
        guard let real = realpath(b.folder, nil) else { return "folder" }
        b.folder = String(cString: real); free(real)
        // (two oracles may have folders of the same name)
        if b.id.isEmpty { b.id = try all.first { $0.folder == b.folder }?.id ?? buffer.name(for: b.folder) }
        guard b.id.range(of: "^[A-Za-z0-9_-]{1,40}$", options: .regularExpression) != nil else { return "name" }
        if all.contains(where: { ($0.folder == b.folder) != ($0.id == b.id) }) { return "taken" }
        guard !people.isEmpty, people.allSatisfy({ $0.range(of: "^[0-9]{1,20}$", options: .regularExpression) != nil }) else { return "people" }
        let t = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if let no = refuses(t, for: b.id) { return no }
        try vault.keep(t, for: b.id)
        try Gateway.allow(people, for: b.id, in: folder)
        try buffer.register(b, at: Self.now)
        all = try buffer.bots()
        await way.look()
        await gateway.start(all)
      case .token(let id, let token):
        let t = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if let no = refuses(t, for: id) { return no }
        try vault.keep(t, for: id); await gateway.start(all)
      case .retry: await gateway.start(all)
      case .hold(let id, let on): try buffer.hold(id, on); held = try buffer.held()
      case .now(let id): try buffer.hurry(id); wakes[id] = nil; trusts.remove(id)
      case .again(let bot, let id): try buffer.again(bot, id, at: Self.now)
      case .takeOut(let bot, let id): try buffer.drop(bot, id, at: Self.now)
      case .look(let id): if let b = all.first(where: { $0.id == id }), let x = way.body(b) { Sister.one.open(x.chat) }
      case .rule(let id, let r): try buffer.set(r, for: id)
      }
      rules = try buffer.rules()
      tickAll()
      return nil
    } catch {
      let words = (error as? Buffer.Trouble)?.words ?? "\(error)"
      broke = words; show()
      return words
    }
  }
  /// A letter nobody sees, copied along with a token, would be told in an error and stand in a log: so only what a token is made of. And no token twice: both oracles would hear everything, and answer
  private func refuses(_ t: String, for id: String) -> String? {
    guard t.range(of: "^[A-Za-z0-9._-]{1,200}$", options: .regularExpression) != nil else { return "token" }
    // (what stands before the first dot is the bot, also when its token was made anew)
    func bot(_ t: String) -> Substring { t.prefix { $0 != "." } }
    return all.contains { $0.id != id && vault.token($0.id).map(bot) == bot(t) } ? "twice" : nil
  }
  func others(in folder: String) async -> Int {
    // (the plugin stands in a folder of its own, and it signs in whenever it finds a token, also in a Claude Code that was started without --channels: so whose it is says the folder of its parent)
    let script = "ps -axww -o pid=,ppid=,command= | grep -E '/plugins/cache/[^ ]*/discord/|plugin:discord' | grep -v grep | while read -r p pp c; do for x in $p $pp; do lsof -a -p $x -d cwd -Fn 2>/dev/null | sed -n 's/^n//p'; done; done"
    let said = await Task.detached { () -> String in
      let p = Process(), out = Pipe()
      (p.executableURL, p.arguments, p.standardOutput, p.standardError) = (URL(fileURLWithPath: "/bin/bash"), ["-c", script], out, FileHandle.nullDevice)
      guard (try? p.run()) != nil else { return "" }
      let d = (try? out.fileHandleForReading.readToEnd()) ?? Data(); p.waitUntilExit()
      return String(decoding: d, as: UTF8.self)
    }.value
    // (one in a worktree below it has the same token as a rule)
    return said.split(separator: "\n").filter { $0 == folder || $0.hasPrefix(folder + "/") }.count
  }
  var homes: [(name: String, folder: String)] {
    let had = Set(all.map(\.folder))
    return way.reach.board.souls.compactMap { s in s.bodies.first { $0.account.isHere && $0.worktree == nil && !had.contains($0.cwd) }.map { (s.name, $0.cwd) } }
  }

  // ── what the pages see ──
  private func show() {
    let day = Calendar.current.startOfDay(for: .now).timeIntervalSince1970
    var bs: [BotNow] = [], ls: [Lane] = [], ends: [Mail] = []
    for b in all {
      let waits = (try? buffer.mails(b.id, [.waits])) ?? [], out = (try? buffer.mails(b.id, [.given, .heard, .givenUp])) ?? []
      let doing = rising.contains(b.id) ? Doing.waking : way.doing(b), name = way.reach.board.souls.first { $0.id == Soul.key(b.folder) }?.name ?? OracleStore.title((b.folder as NSString).lastPathComponent)
      let open = out.filter { $0.stand != .givenUp && !$0.isQuiet }
      var line = gateway.lines[b.id] ?? .away
      // (online, and nothing comes in here: a green light would say too much)
      if line == .live, seats[b.id]?.isThere != true {
        let t = deaf[b.id] ?? Self.now
        if deaf[b.id] == nil { deaf[b.id] = t; Task { try? await Task.sleep(for: .seconds(21)); show() } }
        line = Self.now - t > 20 ? .deaf : .connecting
      } else { deaf[b.id] = nil }
      let face = face(b), r = rule(b.id)
      bs.append(BotNow(bot: b, name: name, face: face, isHeld: r.isHeld, line: line, doing: doing, waits: waits.count))
      if !waits.isEmpty || !open.isEmpty { ls.append(Lane(bot: b, name: name, face: face, goesTogether: r.together && Set(waits.map(\.chat)).count == 1 && waits.count <= Dispatcher.most, doing: doing, why: whys[b.id], waits: waits, open: open, isHeld: rule(b.id).isHeld)) }
      ends += out.filter { $0.stand == .givenUp || $0.isQuiet }
    }
    if bots != bs { bots = bs }
    if lanes != ls { lanes = ls }
    if left != ends { left = ends }
    let n = (try? buffer.count(.answered, since: day)) ?? 0
    if answered != n { answered = n }
    let t = broke ?? gateway.trouble
    if trouble != t { trouble = t }
  }
  /// for a check: every message and where it stands, a line for each
  func told() -> [String] { all.flatMap { b in ((try? buffer.mails(b.id, [.waits, .given, .heard, .answered, .givenUp])) ?? []).map { "MAIL \(b.id) \($0.stand.rawValue)\($0.isQuiet ? " quiet" : "") \($0.id) \(whys[b.id].map { "\($0)" } ?? "-")" } } + bots.map { "BOT \($0.id) \($0.line) \($0.doing)" } }
}
