import Foundation
import Observation
import OracleCore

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
}
enum Deed: Sendable {
  case register(Bot, token: String, people: [String]), token(String, String)
  case hold(String, Bool), now(String), again(String, String), takeOut(String, String), rule(String, Rule?)
}
struct BotNow: Identifiable, Equatable { var bot: Bot; var name: String; var line: Gateway.Line; var doing: Doing; var waits: Int; var id: String { bot.id } }
/// one oracle, and what waits for it
struct Lane: Identifiable, Equatable { var bot: Bot; var name: String; var doing: Doing; var why: Why?; var waits: [Mail]; var open: [Mail]; var isHeld: Bool; var id: String { bot.id } }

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
  @ObservationIgnored private let pace: Pace
  @ObservationIgnored private var all: [Bot] = []
  @ObservationIgnored private var seats: [String: Seat] = [:]
  /// for whom something goes on just now, and who is to be looked at once more after it
  @ObservationIgnored private var busy: Set<String> = []
  @ObservationIgnored private var again: Set<String> = []
  @ObservationIgnored private var timers: [String: Task<Void, Never>] = [:]
  @ObservationIgnored private var rising: Set<String> = []
  @ObservationIgnored private var wakes: [String: (tries: Int, at: Double)] = [:]
  @ObservationIgnored private var whys: [String: Why] = [:]
  @ObservationIgnored private var looker: Task<Void, Never>?
  @ObservationIgnored let command: String
  private static var now: Double { Date.now.timeIntervalSince1970 }

  init(folder: URL, reach: Reach, vault: Vault, script: URL?, api: String?, pace: Pace) throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    buffer = try Buffer(folder.appending(path: "buffer.sqlite"))
    gateway = Gateway(folder: folder, script: script, api: api, vault: vault)
    (self.folder, way, self.vault, self.pace) = (folder, Way(reach), vault, pace)
    command = folder.appending(path: "discord").path
  }
  func start() {
    // the command an oracle answers with. It names this app where it lies now
    let me = Bundle.main.executablePath ?? CommandLine.arguments[0]
    let words = "#!/bin/sh\n# answers a message from Discord by way of Oracle Discord\nOC_NEXT_DISCORD_SOCK='\(folder.path)/answer.sock' exec '\(me)' tell \"$@\"\n"
    try? words.write(toFile: command, atomically: true, encoding: .utf8)
    try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: command)
    try? buffer.tidy(Self.now)
    rules = (try? buffer.rules()) ?? [:]
    all = (try? buffer.bots()) ?? []
    gateway.changed = { [weak self] in self?.show() }
    for b in all { sit(b) }
    Task { await gateway.start(all) }
    Task { [weak self] in
      guard let events = self?.way.reach.events() else { return }
      do { for try await _ in events { self?.tickAll() } } catch {}
    }
    show(); tickAll()
  }
  func stop() { for s in seats.values { s.close() }; gateway.drop() }

  private func sit(_ b: Bot) {
    seats[b.id]?.close()
    let s = Seat(b, door: { [weak self] in self?.gateway.door }) { [weak self] m in
      guard let self, (try? self.buffer.add(m)) != nil else { return false }
      self.tick(b.id); return true
    }
    s.changed = { [weak self] in self?.show() }
    seats[b.id] = s; s.open()
  }
  func rule(_ bot: String) -> Rule { rules[bot] ?? rules[""] ?? Rule() }

  // ── the dispatcher at work: one thing at a time for each oracle ──
  private func tickAll() { for b in all { tick(b.id) }; show() }
  private func tick(_ id: String) {
    guard let b = all.first(where: { $0.id == id }) else { return }
    guard busy.insert(id).inserted else { again.insert(id); return }
    Task {
      repeat { again.remove(id); await turn(b) } while again.contains(id)
      busy.remove(id); show(); looks()
    }
  }
  private func after(_ id: String, until t: Double) {
    timers[id]?.cancel()
    timers[id] = Task { try? await Task.sleep(for: .seconds(max(0.05, t - Self.now + 0.05))); if !Task.isCancelled { tick(id) } }
  }
  private func turn(_ b: Bot) async {
    do {
      await follow(b)
      let r = rule(b.id), now = Self.now
      for m in Dispatcher.expired(try buffer.mails(b.id, [.waits]), r, now: now) {
        try buffer.giveUp(m, at: now)
        // (the sign stands on the message in Discord: whoever wrote it sees that nobody took it)
        _ = await seats[b.id]?.call("react", ["chat_id": m.chat, "message_id": m.id, "emoji": "⌛"])
      }
      let waiting = try buffer.mails(b.id, [.waits])
      if !waiting.isEmpty { await way.reads(b.folder, now: now) }
      let isOpen = try !buffer.mails(b.id, [.given, .heard]).filter { !$0.isQuiet }.isEmpty
      let doing = rising.contains(b.id) ? Doing.waking : way.doing(b.folder, now: now)
      whys[b.id] = nil
      switch Dispatcher.decide(waiting, isOpen: isOpen, doing, r, now: now, wakeAt: wakes[b.id]?.at, pace: pace) {
      case .nothing: break
      case .wait(let why, let until): whys[b.id] = why; if let until { after(b.id, until: until) }
      case .wake: whys[b.id] = .waking; wake(b)
      case .go(let piece): await give(piece, to: b)
      }
    } catch { trouble = (error as? Buffer.Trouble)?.words ?? "\(error)" }
  }
  private func give(_ mails: [Mail], to b: Bot) async {
    guard let body = way.body(b.folder) else { return }
    let n = Letter.number()
    do {
      try buffer.give(mails, as: n, at: Self.now)
      way.forgets(b.folder); wakes[b.id] = nil
      show()
      do { try await way.reach.type(Letter.words(mails, piece: n, command: command), into: body.id) } catch let e as PurrError where e.status == 409 || e.status == 404 {
        // it asks something, or is not in that pane any more: nothing went in
        try buffer.back(n, at: Self.now)
      } catch {
        // it may be there all the same: `follow` looks
      }
      after(b.id, until: Self.now + 0.3)
    } catch { trouble = (error as? Buffer.Trouble)?.words ?? "\(error)" }
  }
  /// what became of the pieces that went out
  private func follow(_ b: Bot) async {
    let now = Self.now
    for (n, mails) in Dictionary(grouping: (try? buffer.mails(b.id, [.given, .heard])) ?? [], by: { $0.piece ?? "" }) where !n.isEmpty {
      guard let m = mails.first, !m.isQuiet else { continue }
      let doing = way.doing(b.folder, now: now)
      if m.stand == .given {
        switch await way.sees(n, b.folder) {
        case .there: try? buffer.move(n, to: .heard, at: now); again.insert(b.id)
        case .not:
          guard case .free = doing, now - m.moved > pace.lost else { after(b.id, until: max(now + 0.5, m.moved + pace.lost)); continue }
          try? buffer.back(n, at: now)
        case .unknown: break
        }
      } else if case .free(let since) = doing {
        // its turn is over
        let end = max(since, m.moved) + pace.quiet
        if now >= end { try? buffer.move(n, to: .heard, quiet: true, at: now) } else { after(b.id, until: end) }
      } else if doing == .asleep || doing == .away { try? buffer.move(n, to: .heard, quiet: true, at: now) }
    }
  }
  private func wake(_ b: Bot) {
    guard let body = way.body(b.folder), rising.insert(b.id).inserted else { return }
    Task {
      var isUp = false
      do { if case .ready = try await way.reach.rouse(body.id).opened { isUp = true } } catch {}
      rising.remove(b.id)
      if isUp { wakes[b.id] = nil } else {
        let n = wakes[b.id]?.tries ?? 0
        wakes[b.id] = (n + 1, n < pace.wakes.count ? Self.now + pace.wakes[n] : .greatestFiniteMagnitude)
      }
      tick(b.id)
    }
  }
  /// While something is on its way the oracles are looked at every few seconds, and else once a minute: herdr says nothing by itself
  private func looks() {
    let isOpen = lanes.contains { l in !l.open.isEmpty || l.why.map { [.works, .before, .asks, .waking].contains($0) } ?? false }
    guard isOpen else { looker?.cancel(); looker = nil; return }
    guard looker == nil else { return }
    let every = pace.settle < 2 ? 0.5 : 4.0
    looker = Task { [weak self] in while !Task.isCancelled { self?.way.look(); try? await Task.sleep(for: .seconds(every)); self?.tickAll() } }
  }

  // ── the answer ──
  func answer(_ piece: String, _ words: String) async -> Seat.Said {
    let all = (try? buffer.piece(piece.uppercased())) ?? []
    guard let last = all.last, let seat = seats[last.bot] else { return .init(ok: false, text: "there is no message #\(piece)") }
    guard !words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .init(ok: false, text: "there are no words") }
    let r = await seat.call("reply", ["chat_id": last.chat, "text": words, "reply_to": last.id])
    if r.ok { try? buffer.move(piece.uppercased(), to: .answered, at: Self.now); tick(last.bot); show() }
    return r
  }

  // ── what a person does ──
  func act(_ d: Deed) async -> String? {
    do {
      switch d {
      case .register(var b, let token, let people):
        guard b.id.range(of: "^[A-Za-z0-9_-]{1,40}$", options: .regularExpression) != nil else { return "name" }
        guard let real = realpath(b.folder, nil) else { return "folder" }
        b.folder = String(cString: real); free(real)
        if all.contains(where: { $0.folder == b.folder && $0.id != b.id }) { return "taken" }
        guard !people.isEmpty, people.allSatisfy({ $0.range(of: "^[0-9]{1,20}$", options: .regularExpression) != nil }) else { return "people" }
        let t = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !t.contains(where: \.isWhitespace) else { return "token" }
        try vault.keep(t, for: b.id)
        try Gateway.allow(people, for: b.id, in: folder)
        try buffer.register(b, at: Self.now)
        all = try buffer.bots()
        await gateway.start(all); sit(b)
      case .token(let id, let t): try vault.keep(t.trimmingCharacters(in: .whitespacesAndNewlines), for: id); await gateway.start(all)
      case .hold(let id, let on): var r = rule(id); r.isHeld = on; try buffer.set(r, for: id)
      case .now(let id): try buffer.hurry(id); wakes[id] = nil
      case .again(let bot, let id): try buffer.again(bot, id, at: Self.now)
      case .takeOut(let bot, let id): if let m = try buffer.mails(bot, [.waits]).first(where: { $0.id == id }) { try buffer.giveUp(m, at: Self.now) }
      case .rule(let id, let r): try buffer.set(r, for: id)
      }
      rules = try buffer.rules()
      tickAll()
      return nil
    } catch { return (error as? Buffer.Trouble)?.words ?? "\(error)" }
  }
  func others(in folder: String) async -> Int {
    let script = "for p in $(ps -axww -o pid=,command= | grep 'plugin:discord' | grep -v grep | awk '{print $1}'); do lsof -a -p \"$p\" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p'; done"
    let said = await Task.detached { () -> String in
      let p = Process(), out = Pipe()
      (p.executableURL, p.arguments, p.standardOutput, p.standardError) = (URL(fileURLWithPath: "/bin/bash"), ["-c", script], out, FileHandle.nullDevice)
      guard (try? p.run()) != nil else { return "" }
      let d = (try? out.fileHandleForReading.readToEnd()) ?? Data(); p.waitUntilExit()
      return String(decoding: d, as: UTF8.self)
    }.value
    return said.split(separator: "\n").filter { $0 == folder }.count
  }
  var homes: [(name: String, folder: String)] {
    let had = Set(all.map(\.folder))
    return way.reach.board.souls.compactMap { s in s.bodies.first { $0.account.isHere && $0.worktree == nil && !had.contains($0.cwd) }.map { (s.name, $0.cwd) } }
  }

  // ── what the pages see ──
  private func show() {
    let now = Self.now, day = Calendar.current.startOfDay(for: .now).timeIntervalSince1970
    var bs: [BotNow] = [], ls: [Lane] = [], ends: [Mail] = []
    for b in all {
      let waits = (try? buffer.mails(b.id, [.waits])) ?? [], out = (try? buffer.mails(b.id, [.given, .heard, .givenUp])) ?? []
      let doing = rising.contains(b.id) ? Doing.waking : way.doing(b.folder, now: now), name = way.reach.board.souls.first { $0.id == Soul.key(b.folder) }?.name ?? OracleStore.title((b.folder as NSString).lastPathComponent)
      let open = out.filter { $0.stand != .givenUp && !$0.isQuiet }
      bs.append(BotNow(bot: b, name: name, line: gateway.lines[b.id] ?? .away, doing: doing, waits: waits.count))
      if !waits.isEmpty || !open.isEmpty { ls.append(Lane(bot: b, name: name, doing: doing, why: whys[b.id], waits: waits, open: open, isHeld: rule(b.id).isHeld)) }
      ends += out.filter { $0.stand == .givenUp || $0.isQuiet }
    }
    if bots != bs { bots = bs }
    if lanes != ls { lanes = ls }
    if left != ends { left = ends }
    let n = (try? buffer.count(.answered, since: day)) ?? 0
    if answered != n { answered = n }
    if trouble != gateway.trouble { trouble = gateway.trouble }
  }
  /// for a check: every message and where it stands, a line for each
  func told() -> [String] { all.flatMap { b in ((try? buffer.mails(b.id, [.waits, .given, .heard, .answered, .givenUp])) ?? []).map { "MAIL \(b.id) \($0.stand.rawValue)\($0.isQuiet ? " quiet" : "") \($0.id) \(whys[b.id].map { "\($0)" } ?? "-")" } } + bots.map { "BOT \($0.id) \($0.line) \($0.doing)" } }
}
