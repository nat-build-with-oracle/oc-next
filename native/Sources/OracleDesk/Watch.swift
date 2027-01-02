import OracleCore
import OracleKit
import SwiftUI

/// Whoever is looked at now. They stand in a sidebar, and the page makes room for it: read there, and written back to. A window too small for both has them over the page
@MainActor @Observable final class Watch: Identifiable {
  nonisolated let id = UUID()
  /// the sidebar, a face at a side of the page, or half of one behind the edge
  enum Stand: String { case open, small, away }
  enum Side: String { case left, right }
  /// at which side of the window its face has its place
  var side: Side
  /// At which side its card stands, and which of the two it is (Two.swift). stays: the person put it there, or opened another one beside it, and whoever comes next leaves it
  var edge: Side
  var slot = 0
  @ObservationIgnored var stays = false
  init(_ side: Side) { (self.side, edge) = (side, side) }

  // ── as a face (Sides.swift) ──
  /// how far down its side, 0 at the top and 1 at the foot
  var high: CGFloat = 1
  /// it has a place at a side, and goes back there when it is no longer open
  var isKept = false
  /// how it stands there
  var rest = Stand.small
  /// Two that were left at the same height: the one that came first stands lower, also when it was open meanwhile
  var came = 0
  /// when it was looked at last, counted: of those that are not pinned only the last ones keep a place (Desk.few)
  @ObservationIgnored private(set) var used = 0
  /// it is there because it is pinned
  var isPin = false
  /// since when the computer does not know it any more
  @ObservationIgnored var gone: Date?
  /// a window as wide as this has room for a sidebar beside the page
  static let roomy: CGFloat = 740
  /// it stands open, and has its own place in a window with room for it
  var isBeside: Bool { session != nil && stand == .open }
  private(set) var session: Session? { didSet { if oldValue?.id != session?.id { version += 1 } } }
  var stand = Stand.open { didSet { if stand == .open { news = 0; word = nil; Boot.shared.store.seesNews() } else { Self.count += 1; used = Self.count; if !isKept { came = Self.count }; (isKept, rest, stays) = (true, stand, false) } } }
  private static var count = 0
  private(set) var talk: [Message] = [] { didSet { version += 1 } }

  // ── all its places at once ──
  /// What was said in every place of this oracle, one after the other by the clock; or in one of them alone
  private(set) var isAll = false
  /// a place beside the one that is looked at, as it was read last. trouble: why it could not be read
  private struct Other { var session: Session, talk: [Message] = [], etag: String? = nil, trouble: String? = nil }
  private var others: [String: Other] = [:] { didSet { version += 1 } }
  /// a message, where it was said, and when
  struct Line: Identifiable { let message: Message, from: Session, at: Date; var id: String { message.id } }
  /// its terminal instead of what was said, until one goes back to the chat: of the place the words go to, also while all of them are looked at
  var isScreen = false { didSet { if isScreen { (isCanvas, isMission, isHome) = (false, false, false) } } }
  /// what it is after, and how far it is (MissionView.swift)
  var isMission = false { didSet { if isMission { (isScreen, isCanvas, isHome) = (false, false, false) } } }
  /// its inbox, its notes, its pull requests and issues: in the app of one oracle (HomePage.swift)
  var isHome = false { didSet { if isHome { (isScreen, isCanvas, isMission) = (false, false, false) } } }
  /// which part of that is looked at
  var homePart = "inbox"
  /// its part was pressed in the menu, perhaps once more: what is open there closes
  var homeTurn = 0
  /// the plugin that is open in its home (SoloApps.swift)
  var homeApp: String?
  /// what the map is asked from outside
  var mapAsk: String?
  /// what somebody else wants to have looked up in its memory (a check, the widget)
  var homeAsk: String?
  /// it has no app of its own yet, and the person is asked (OwnApp.swift)
  var offersApp = false
  func toChat() { (isScreen, isCanvas, isMission, isHome) = (false, false, false, false) }
  /// What is written under the mission, the canvas or the screen is read in the chat: sent, it opens there, at its end (Nat, 2 Jan 2027, #148). A command written on the screen stays there, for only the
  /// screen shows what it brings; and an empty field sends nothing
  func followsWords() {
    let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
    guard isScreen || isCanvas || isMission || isHome, !text.isEmpty || !bags.isEmpty, !(isScreen && text.hasPrefix("/")) else { return }
    toChat(); scroller.jump(animated: false)
  }
  /// its card about tokens was asked for by hand (TokenCard.swift)
  var wantsToken = false
  /// what was told to all its places from here, and what became of it in each
  var every: Horn?
  /// so far a finger has drawn what is shown under the head, on its way to the tab beside it
  var slide: CGFloat = 0
  @ObservationIgnored var turning = 0
  /// what lies on its canvas, in the place of what was said
  var isCanvas = false { didSet { if isCanvas { (isScreen, isMission, isHome) = (false, false, false) } } }
  /// How far each chat was read on this screen, for Oracle One may note it later (Unread.swift). One is read here while its words stand open, and not its canvas or its mission in their place
  static var readTo: [String: String] = [:]
  func shows(_ id: String) -> Bool { stand == .open && !isCanvas && !isMission && !isHome && (session?.id == id || isAll && others[id] != nil) }
  private func reads(_ id: String, _ all: [Message]) { if shows(id), Boot.shared.store.isFront { Self.readTo[id] = Transcript.mark(all) } }
  func turn(all: Bool) {
    guard all != isAll else { return }
    (isAll, shown) = (all, Self.some)
    scroller.waitsAbove(false); scroller.jump(animated: false)
  }
  /// how many of its other places were not read yet
  func unread(_ places: [Session]) -> Int { places.count { $0.id != session?.id && others[$0.id] == nil } }
  /// why nothing new can be read there
  func trouble(at p: Session) -> String? { p.id == session?.id ? trouble : others[p.id]?.trouble }
  /// the last thing it began there
  func doing(at p: Session) -> String { Self.doing(p.id == session?.id ? talk : others[p.id]?.talk ?? []) }

  /// counts whatever `everywhere` is made of: it is put together once for each change, and not each time somebody asks
  private var version = 0
  @ObservationIgnored private var joined: (version: Int, lines: [Line])?
  /// Everything by the clock. A place that was read only from some point on says so there: before it something may be missing
  var everywhere: [Line] {
    let now = version
    if let j = joined, j.version == now { return j.lines }
    let all = join()
    joined = (now, all)
    return all
  }
  func join() -> [Line] {
    guard let s = session else { return [] }
    var out: [Line] = [], seen: Set<String> = []
    for (p, all) in [(s, lines)] + others.values.filter({ $0.session.id != s.id }).sorted(by: { $0.session.id < $1.session.id }).map({ ($0.session, $0.talk.filter(Self.isRead)) }) {
      var before = Date.distantPast
      for (i, m) in all.enumerated() {
        // (what has no time of its own stands with what follows it, or else with what came before)
        let at = m.said ?? m.at ?? all[i...].lazy.compactMap { $0.at }.first ?? before
        before = at
        var m = m
        if Self.isCut(m) { m.id += "·" + p.id }
        // (a worktree's conversation may begin as a copy of another one: that part stands there once)
        if seen.insert(m.id).inserted { out.append(Line(message: m, from: p, at: at)) }
      }
    }
    return out.enumerated().sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }.map(\.element)
  }
  /// Reads the places beside this one for as long as all of them are looked at, each by itself: a computer that takes long holds up nobody. One at work is asked
  /// every two seconds and the others now and then; where nothing is new that costs a line
  func followOthers(_ reach: any Reaching, places: @escaping () -> [Session], isSeen: @escaping () -> Bool) async {
    let ids = places().map(\.id).filter { $0 != session?.id }
    if others.keys.contains(where: { !ids.contains($0) }) { others = others.filter { ids.contains($0.key) } }
    await withTaskGroup(of: Void.self) { g in
      for id in ids {
        g.addTask { @MainActor in
          var last = Date.distantPast, fine = true
          while !Task.isCancelled {
            if isSeen(), let p = places().first(where: { $0.id == id }), Date.now.timeIntervalSince(last) > Thrift.shared.wait(!fine ? 20 : Mood(p) == .works ? 1.5 : 12), !fine || self.others[id] == nil || self.isDue(p, reach) {
              self.asks(for: p, reach)
              fine = await self.readOther(p, reach)
              last = .now
            }
            try? await Task.sleep(for: .seconds(Thrift.shared.wait(2)))
          }
        }
      }
    }
  }
  /// false: that did not work
  @discardableResult private func readOther(_ p: Session, _ reach: any Reaching) async -> Bool {
    let was = others[p.id], soul = session?.soul
    var o = was ?? Other(session: p), isNew = was == nil
    do {
      if let got = try await reach.transcript(p.id, etag: o.etag) { (o.etag, o.talk, isNew) = (got.etag, await Self.messages(got.messages), true); Minds.shared.reads(p.id, got.messages) }
      o.trouble = nil
    } catch { o.trouble = (error as? PurrError)?.message ?? error.localizedDescription }
    // (somebody else is looked at by now, or that place itself)
    guard !Task.isCancelled, let s = session, s.soul == soul, s.id != p.id else { return true }
    if isNew || o.trouble != was?.trouble { others[p.id] = o; reads(p.id, o.talk) }
    return o.trouble == nil
  }
  private static func isRead(_ m: Message) -> Bool {
    m.author == .note ? isCut(m) : !m.text.isEmpty || !m.files.isEmpty || m.failure != nil || m.steps.contains { $0.kind == .tool || $0.kind == .say && $0.text?.isEmpty == false }
  }

  /// the question on its screen while it waits for the person
  private(set) var asks: WireMenu?
  /// herdr says that it asks, and no question can be read there: what stands on its screen instead. (Looked at again every few seconds, for one may come)
  private(set) var instead: String?
  /// it works in truth: Claude Code says so at the foot of its screen
  var isAtWork: Bool { asks == nil && instead?.localizedCaseInsensitiveContains("esc to interrupt") == true }
  /// the first look at it is over
  private(set) var isRead = false
  /// steps that are unfolded, and what is unfolded in them (Steplines.swift)
  var unfolded: Set<String> = []
  private(set) var trouble: String?
  /// what its terminal shows, where there is no transcript that could be read
  private(set) var terminal: String?
  /// where the card is scrolled to, and how many of its messages are there by now: further up more of them come
  let scroller = ChatScroller()
  private(set) var shown = Watch.some
  private static let some = 24
  /// what came while the card was not open, and the newest of it for a moment
  private(set) var news = 0
  private(set) var word: String?
  /// how high the bubble with that is
  var tall: CGFloat = 0
  /// what was read last, and of whom: it is asked for again only when it has changed
  @ObservationIgnored private var mark: (of: String, etag: String?) = ("", nil)
  /// a conversation begun anew in the same pane is still the one that is looked at
  /// (those who sleep have no pane: each is one by itself)
  static func seatName(_ s: Session) -> String { seat(s) }
  private static func seat(_ s: Session) -> String { "\(s.place) \(s.pane.isEmpty ? s.session : s.pane)" }

  func look(_ s: Session, opens: Bool = true) {
    if session.map(Self.seat) != Self.seat(s) {
      let known = others[s.id]
      if let old = session { putsAway(old) }
      isApart = Self.aparts.contains(Self.seat(s))
      bags = Self.keptBags.removeValue(forKey: Self.seat(s)) ?? []
      // from one place of an oracle to another: both are there already
      if let old = session, old.soul == s.soul { if isRead { others[old.id] = Other(session: old, talk: talk, etag: mark.of == old.id ? mark.etag : nil, trouble: trouble) }; others[s.id] = nil } else { others = [:] }
      (draft, problem, answering, ticked, terminal) = (Self.drafts[Self.seat(s)] ?? "", nil, nil, [], nil)
      (talk, asks, isRead, trouble, mark, shown) = ([], nil, false, nil, ("", nil), Self.some)
      (mindTurn.trouble, recall, recallTrouble) = (nil, nil, nil)
      (isAloud, heardTo) = (Self.aloud.contains(Self.seat(s)), nil)
      if let known, !known.talk.isEmpty { (talk, isRead, mark) = (known.talk, true, (s.id, known.etag)) }
    }
    session = s
    guard opens else { return }
    if stand != .open || talk.isEmpty { scroller.waitsAbove(false); scroller.jump(animated: false) }
    stand = .open
    // (the cursor goes there by itself only where that brings up no keyboard)
    focus.take()
  }
  func close() { if let old = session { putsAway(old) }; (draft, problem, bags, wantsToken, isApart) = ("", nil, [], false, false); toChat(); focus.drop(); (session, talk, asks, isRead, trouble, news, word, mark) = (nil, [], nil, false, nil, 0, nil, ("", nil)); others = [:] }
  /// what the board says of it by now. It stays as it was last seen when it is there no more
  func meets(_ all: [Session]) { if let s = session, let now = all.first(where: { $0.id == s.id }) ?? all.first(where: { Self.seat($0) == Self.seat(s) }), now != s { session = now } }

  /// What the open line said of a chat when it was asked for last, and when that was
  private struct Heard { var size = 0.0, changed = 0.0, status = "", at = Date.distantPast }
  @ObservationIgnored private var heard: [String: Heard] = [:]
  /// On a device: is there a reason to ask for this chat? The line that is open anyway tells when one that is read here has grown, and each question more keeps the radio awake for seconds. So only when it has
  /// grown or does something else than before, and once in five minutes, because the Mac tells of a chat's growth for ten minutes after it was read. On the Mac itself: always, at the pace it had
  private func isDue(_ s: Session, _ reach: any Reaching, every: Double = 300) -> Bool {
    guard reach is FarReach, let was = heard[s.id] else { return true }
    let now = reach.board.sizes[s.id]
    return now?.size ?? 0 != was.size || now?.changed ?? 0 != was.changed || s.status != was.status || -was.at.timeIntervalSinceNow > every
  }
  /// (written down before it is asked: what comes meanwhile is a reason again)
  private func asks(for s: Session, _ reach: any Reaching) { let now = reach.board.sizes[s.id]; heard[s.id] = Heard(size: now?.size ?? 0, changed: now?.changed ?? 0, status: s.status, at: .now) }
  /// How often the open chat is asked for whether or not the line said something. In sight and at work every two seconds, because one reads along, but not on a phone's line; a question that waits every 20,
  /// because another one may stand there by now; and while something is on its way or did not work, as always
  private var most: Double {
    if trouble != nil || isSending || !mine.isEmpty { return 0 }
    guard let s = session, stand == .open else { return 300 }
    if Mood(s) == .needs { return 20 }
    return Mood(s) == .works && !isScreen && !isCanvas && !isMission && !isHome && !Thrift.shared.saves ? 0 : 300
  }

  /// reads it again and again, for as long as somebody looks: often while it works, seldom while only its face is there
  func follow(_ reach: any Reaching, isSeen: @escaping () -> Bool) async {
    while !Task.isCancelled {
      if let s = session, isSeen(), !isRead || mark.of != s.id || isDue(s, reach, every: most) {
        asks(for: s, reach)
        do {
          try await read(s, reach)
          // hours of work and hardly a word in them: once further up by itself, so that there is something to read
          if lines.count < 8, lines.prefix(2).contains(where: Self.isCut), !isRead, reach.readsMore(s.id) { try await read(s, reach) }
          let asks = Mood(s) == .needs ? try? await reach.menu(s.id) : nil
          let shows = Mood(s) == .needs && asks == nil ? (try? await reach.screen(s.id)).map(Self.trimmed) : nil
          if session?.id == s.id { stands(asks); (isRead, trouble, terminal) = (true, nil, nil); if instead != shows { instead = shows } }
        } catch {
          if Task.isCancelled { return }
          let why = (error as? PurrError)?.message ?? error.localizedDescription, text = why == "no transcript" ? try? await reach.screen(s.id) : nil
          if session?.id == s.id { (isRead, trouble, terminal) = (true, why, text.map(Self.trimmed)) }
        }
      }
      let pause = session?.isAsleep == true && !isSending ? 30.0 : stand != .open ? 8.0 : session.map(Mood.init) == .works ? 2 : 4
      // (a device only looks here whether there is a reason: that wakes no radio. Where something is wrong it asks as seldom as it did)
      try? await Task.sleep(for: .seconds(reach is FarReach && trouble == nil && most > 0 ? 2 : Thrift.shared.wait(pause)))
    }
  }
  private func read(_ s: Session, _ reach: any Reaching) async throws {
    if mark.of != s.id { mark = (s.id, nil) }
    guard let r = try await reach.transcript(s.id, etag: mark.etag), session?.id == s.id else { return }
    let all = await Self.messages(r.messages)
    if let id = session?.id { Minds.shared.reads(id, r.messages) }
    guard session?.id == s.id else { return }
    mark.etag = r.etag
    if isRead, stand != .open, let now = Self.last(all), now != Self.last(talk) { news += 1; word = Transcript.oneLine(Transcript.plain(now), 240) }
    talk = all
    reads(s.id, all)
    // words that went out from here are in the transcript by now
    mine.removeAll { m in
      guard m.seat == Self.seat(s) || m.session == s.session, let there = all.first(where: { $0.author == .me && !m.known.contains($0.id) && Self.same($0.text, m.message.text) && $0.files.isEmpty == m.message.files.isEmpty }) else { return false }
      if !m.message.files.isEmpty { sentFiles[there.id] = m.message.files }
      return true
    }
  }
  /// (hours of work are thousands of lines: they are put together beside the window, not in it)
  static func messages(_ wire: [WireMessage]) async -> [Message] {
    await Task.detached {
      var all = Transcript.messages(wire)
      // what was done on the way is kept of the last answers alone (Steplines.swift): hours of the rest need not lie about
      for i in all.indices.dropLast(30) { if all[i].text.isEmpty { all[i].steps.removeAll { $0.kind != .say } } else { all[i].steps = [] } }
      return all
    }.value
  }

  /// What an oracle said in one turn: its answer, and until there is one the words it wrote between its steps
  static func words(_ m: Message) -> String { m.text.isEmpty ? m.steps.filter { $0.kind == .say }.compactMap(\.text).joined(separator: "\n\n") : m.text }
  static func last(_ all: [Message]) -> String? {
    guard let m = all.last(where: { $0.author == .oracle && !words($0).isEmpty }) else { return nil }
    return m.text.isEmpty ? m.steps.last { $0.kind == .say && $0.text?.isEmpty == false }?.text : m.text
  }

  /// what can be read of it, without what it only did
  var lines: [Message] {
    let seat = session.map(Self.seat)
    return talk.filter(Self.isRead) + mine.filter { $0.seat == seat || $0.session == session?.session }.map(\.message)
  }

  // ── pictures and files for the next message ──
  /// One that waits in the field. It is on its way from the moment it is picked, and the message waits for it
  @MainActor @Observable final class Bag: Identifiable {
    let id = UUID().uuidString
    private(set) var name: String
    private(set) var local: URL?
    private(set) var isUp = false
    /// how much of a large one is there, 0 to 1. And how large it is, when that is worth a word
    private(set) var part: Double?
    private(set) var size: Int?
    /// why it did not get there
    private(set) var trouble: String?
    /// its name on the Mac, of one that was sent before
    let sent: String?
    @ObservationIgnored private let go: (Bag) async throws -> String
    @ObservationIgnored private var way: Task<String, Error>?
    /// sent: it is on the Mac already, under this name, and is not brought there again
    init(_ name: String, _ local: URL?, _ reach: any Reaching, sent: String? = nil, size: Int = 0, for chat: String? = nil, _ fetch: @escaping @Sendable () async -> URL?) {
      (self.name, self.local, self.size, self.sent) = (name, local, size >= 1_000_000 ? size : nil, sent)
      go = { bag in
        // (a film that lies on the Mac is not brought here only to be named)
        if let sent, !bag.file.isImage { return sent }
        if bag.local == nil || !bag.isHere {
          guard let u = await fetch() else { throw PurrError.unreadable }
          // (made ready beside the screen's own work, for the field and for the chat)
          for side in [Bag.side, Shots.large.width] { await Pictures.prepare(u, max: side) }
          (bag.local, bag.name, bag.isHere) = (u, sent == nil ? u.lastPathComponent : bag.name, true)
        }
        if let sent { return sent }
        let n = (try? FileManager.default.attributesOfItem(atPath: bag.local!.path))?[.size] as? Int ?? 0
        if n >= 1_000_000 { bag.size = n }
        return try await reach.upload(bag.local!, name: bag.name, for: chat) { p in Task { @MainActor [weak bag] in if n > 20 << 20, bag?.isUp == false { bag?.part = p } } }.path
      }
      start()
    }
    static let side: CGFloat = 64
    var isFilm: Bool { ["mp4", "mov", "m4v"].contains((name as NSString).pathExtension.lowercased()) }
    private var isHere = false
    var file: Attachment { Attachment(id: id, name: name, path: "", mediaType: Transcript.mediaType(name), local: local) }
    func start() {
      trouble = nil
      way = Task {
        do { let path = try await go(self); isUp = true; return path } catch { trouble = Say.problem((error as? PurrError)?.message ?? error.localizedDescription); throw error }
      }
    }
    /// taken out of the field: it need not go on. (One that is there stays there)
    func stops() { if !isUp { way?.cancel() } }
    /// what the message calls it. One that did not get there is tried once more
    func arrives() async throws -> String { if trouble != nil || way == nil { start() }; return try await way!.value }
  }
  private(set) var bags: [Bag] = []
  /// those that wait in the fields of others, by where they are
  private static var keptBags: [String: [Bag]] = [:]
  func attach(_ urls: [URL], _ reach: any Reaching) { for u in urls { attach(u.lastPathComponent, u, reach) { u } } }
  func attach(_ name: String, _ local: URL?, _ reach: any Reaching, _ fetch: @escaping @Sendable () async -> URL?) {
    guard session != nil else { return }
    // (an answer takes words alone)
    guard asks == nil else { problem = Say.problem(PurrError.asks); return }
    guard bags.count < 10 else { problem = Say.problem(PurrError.tooMany.message); return }
    problem = nil
    bags.append(Bag(name, local, reach, for: session?.id, fetch))
  }
  /// one that was sent before (SentPage.swift)
  func attach(_ p: SentPicture, _ reach: any Reaching) {
    guard session != nil, asks == nil, bags.count < 10 else { return }
    problem = nil
    bags.append(Bag(p.title, nil, reach, sent: p.name, size: p.bytes) { await Boot.shared.store.shown(p.file(small: false)) })
  }
  /// those of them that wait in some field here, whoever's it is: they are not to be deleted
  var sentAgain: Set<String> { Self.sentAgain(bags) }
  static func sentAgain(_ open: [Bag]) -> Set<String> { Set((open + keptBags.values.flatMap { $0 }).compactMap(\.sent)) }
  /// the pictures that were sent stand over the page, to choose from
  var showsSent = false
  func drop(_ b: Bag) { b.stops(); bags.removeAll { $0.id == b.id } }
  /// what was sent from here is shown as it was picked: out of the transcript it would have to be fetched again
  private var sentFiles: [String: [Attachment]] = [:]
  func files(of m: Message) -> [Attachment] { sentFiles[m.id].flatMap { $0.count == m.files.count ? $0 : nil } ?? m.files }

  // ── writing back ──
  let focus = ComposerFocus(), slash = Slash()
  /// what one is writing to them. Everybody has a draft of their own for as long as the app is open
  var draft = ""
  private static var drafts: [String: String] = [:]
  /// The next words go apart from this chat, into an issue and a worktree of their own (Desk.splitsOff), until they went or the person thinks better of it. It goes with the draft: whoever comes back finds both
  var isApart = false
  /// the microphone of its field (VoiceIn.swift)
  let voice = Voice()
  /// what its oracle says from now on is read aloud (Aloud.swift); up to where that was done
  var isAloud = false
  @ObservationIgnored var heardTo: String?
  /// what was found in what was talked about, without waking it (Recalled.swift)
  var recall: Recall?
  var isRecalling = false
  var recallTrouble: String?
  /// another model is on its way, and why that did not work (MindLine.swift)
  let mindTurn = MindTurn()
  private static var aparts: Set<String> = []
  private func putsAway(_ s: Session) { let seat = Self.seat(s); (Self.drafts[seat], Self.keptBags[seat]) = (draft, bags); if isApart { Self.aparts.insert(seat) } else { Self.aparts.remove(seat) } }
  /// words that went out and do not stand in the transcript yet. known: messages of the same words that stood there before
  /// session: one that was asleep has another pane when it has heard them
  private struct Mine { let seat: String, session: String; var message: Message; let known: Set<String> }
  private var mine: [Mine] = [] { didSet { version += 1 } }
  /// words, pictures or an answer are still on their way
  var isSending: Bool { answering != nil || mine.contains { $0.message.delivery == .sending } }
  /// why the last words, or the last answer, did not get there
  var problem: String?
  func tells(_ p: String) { problem = p }
  /// the answer that is on its way, and what is ticked where a question takes several
  private(set) var answering: Int?
  var ticked: Set<Int> = []
  /// since when the question stands there, and the one that was answered just now: its terminal still shows it for a moment
  @ObservationIgnored private var asked = Date.distantPast
  @ObservationIgnored private var done: (question: WireMenu, at: Date)?
  private static func same(_ a: String, _ b: String) -> Bool { a.filter { !$0.isWhitespace } == b.filter { !$0.isWhitespace } }

  private func stands(_ now: WireMenu?) {
    if let d = done, d.at.timeIntervalSinceNow > -4, d.question.asks(now) { return }
    if let now, now.asks(asks) { return }
    if now == nil, asks == nil { return }
    (asks, asked, ticked) = (now, .now, Set(now?.options.filter { $0.on == true }.map(\.n) ?? []))
  }
  /// The same way as from Oracle One: into its terminal, also while it works. While it asks something the words are the answer, if the question takes some
  /// It shall make a picture of itself. What stands in the field stays there
  func asksForFace(_ reach: any Reaching) {
    guard asks == nil, session != nil, !hasAskedForFace else { return }
    toChat()
    says(L("ช่วยตั้งรูปประจำตัวของคุณเองหน่อย ในแอปคุณยังเป็นแค่ตัวอักษรอยู่ ใช้ \(Self.facePart) ถ้ามีรูปเดิมอยู่แล้วใช้รูปนั้นได้เลย ถ้าไม่มีวาดใหม่ให้เป็นตัวคุณ: สี่เหลี่ยมจัตุรัส ตัวเดียวตรงกลาง ไม่มีตัวหนังสือ ดูรูปก่อนแล้วค่อยตั้ง ถ้าไม่มี skill นี้ วางรูปไว้ที่ ~/.config/oc-next/avatars/ ชื่อไฟล์คือชื่อโฟลเดอร์ repo ของคุณ (.png ไม่เกิน 5 MB) ถ้าวาดไม่ได้ บอกว่าติดอะไร",
      "Please set a picture of your own: in the app you are only letters so far. Use \(Self.facePart). If you have a picture already, take that one. If not, draw one that is you: square, one figure in the middle, no words in it. Look at it before you set it. Without that skill, put the picture into ~/.config/oc-next/avatars/, called like the folder of your repo (.png, under 5 MB). If you cannot draw, say what is in the way."), reach)
  }
  /// words that do not come from its field. What stands there stays, unless these did not get through: then they stand there, too
  func says(_ words: String, with files: [Bag] = [], _ reach: any Reaching) {
    guard asks == nil else { return }
    let kept = (draft, bags)
    (draft, bags) = (words, files)
    send(reach)
    (draft, bags) = kept
  }
  private static let facePart = "/oracle-avatar"
  /// within the hour: after that one may ask again
  var hasAskedForFace: Bool { lines.contains { $0.author == .me && $0.text.contains(Self.facePart) && ($0.at ?? .distantPast).timeIntervalSinceNow > -3600 } }
  /// words out of a box, with what lies with them already on the Mac. What stands in the field stays there. false: they did not get there
  func tells(_ text: String, _ paths: [String], _ reach: any Reaching) async -> Bool {
    guard let s = session else { return false }
    var m = Message(id: "mine-\(UUID().uuidString)", author: .me, text: text, at: .now)
    m.delivery = .sending
    m.files = paths.map { Attachment(id: $0, name: ($0 as NSString).lastPathComponent, path: $0, mediaType: Transcript.mediaType($0), local: nil) }
    mine.append(Mine(seat: Self.seat(s), session: s.session, message: m, known: Set(talk.filter { $0.author == .me && Self.same($0.text, text) }.map(\.id))))
    scroller.jump(); problem = nil
    do {
      try await reach.type(text, files: paths, into: s.id)
      Boot.shared.store.files.wrote(to: s)
      if let i = mine.firstIndex(where: { $0.message.id == m.id }) { mine[i].message.delivery = .sent }
      await again(s, reach)
      Task { try? await Task.sleep(for: .seconds(60)); mine.removeAll { $0.message.id == m.id } }
      return true
    } catch {
      mine.removeAll { $0.message.id == m.id }
      problem = Say.problem((error as? PurrError)?.message ?? error.localizedDescription)
      return false
    }
  }
  func send(_ reach: any Reaching) {
    var text = draft.trimmingCharacters(in: .whitespacesAndNewlines), with = bags
    guard !text.isEmpty || !with.isEmpty, let s = session else { return }
    if let q = asks {
      guard !text.isEmpty, !q.takesSeveral, let own = q.options.first(where: { $0.text == true }) else { problem = Say.problem(PurrError.asks); return }
      return answer(own.n, text, reach)
    }
    text = Self.whole(text, alone: with.isEmpty, s)
    (draft, problem, bags) = ("", nil, [])
    let seat = Self.seat(s)
    var m = Message(id: "mine-\(UUID().uuidString)", author: .me, text: text, at: .now)
    m.delivery = .sending
    m.files = with.map(\.file)
    mine.append(Mine(seat: seat, session: s.session, message: m, known: Set(talk.filter { $0.author == .me && Self.same($0.text, text) }.map(\.id))))
    scroller.jump()
    Task {
      do {
        var paths: [String] = []
        for b in with { paths.append(try await b.arrives()) }
        // (a photo may have come out of iCloud only now)
        if !with.isEmpty, let i = mine.firstIndex(where: { $0.message.id == m.id }) { mine[i].message.files = with.map(\.file) }
        try await reach.type(text, files: paths, into: s.id)
        Boot.shared.store.files.wrote(to: s)
        if let i = mine.firstIndex(where: { $0.message.id == m.id }) { mine[i].message.delivery = .sent }
        await again(s, reach)
        // (a command of Claude Code itself never comes back as a message)
        try? await Task.sleep(for: .seconds(60))
        mine.removeAll { $0.message.id == m.id }
      } catch {
        mine.removeAll { $0.message.id == m.id }
        // nothing is lost: words and pictures stand in the field again
        if session.map(Self.seat) == seat || session?.session == s.session {
          draft = draft.isEmpty || text.isEmpty ? text + draft : text + "\n" + draft
          bags = with + bags
          problem = Say.problem((error as? PurrError)?.message ?? error.localizedDescription)
        } else { (Self.drafts[seat], Self.keptBags[seat]) = (text, with + (Self.keptBags[seat] ?? [])) }
      }
    }
  }
  func answer(_ n: Int, _ text: String? = nil, _ reach: any Reaching) { reply(n, reach, ownWords: text != nil) { try await reach.choose($0.id, option: n, several: nil, text: text, cancel: false, of: $1) } }
  /// all that is ticked; words of one's own come from the field
  func answerTicked(_ reach: any Reaching) {
    let all = ticked.sorted(), own = asks?.options.first { $0.text == true }?.n, text = own.map(ticked.contains) == true ? draft.trimmingCharacters(in: .whitespacesAndNewlines) : nil
    guard !all.isEmpty, text != "" else { if text == "" { focus.call() }; return }
    reply(0, reach, ownWords: text != nil) { try await reach.choose($0.id, option: nil, several: all, text: text, cancel: false, of: $1) }
  }
  private func reply(_ n: Int, _ reach: any Reaching, ownWords: Bool, _ go: @escaping (Session, WireMenu) async throws -> Void) {
    // nobody can have read a question that came just now: that click was meant for something else
    guard answering == nil, asked.timeIntervalSinceNow < -0.6, let s = session, let q = asks else { return }
    (answering, problem) = (n, nil)
    Task {
      do {
        // (whatever its terminal asks takes the answer. So this question goes along, and there it is looked at whether it still stands: Reach.choose)
        try await go(s, q)
        Boot.shared.store.files.wrote(to: s)
        done = (q, .now)
        if session?.id == s.id { asks = nil; if ownWords { draft = "" }; scroller.jump() }
        await again(s, reach)
      } catch { if session?.id == s.id { problem = Say.problem(error.localizedDescription) } }
      answering = nil
    }
  }
  private func again(_ s: Session, _ reach: any Reaching) async {
    try? await Task.sleep(for: .milliseconds(700))
    if session?.id == s.id { try? await read(s, reach) }
  }
  /// the end of a long transcript was read, not all of it
  static func isCut(_ m: Message) -> Bool { m.author == .note && (m.text == "cut" || m.text == "gap") }
  var hasOlder: Bool {
    if isAll { let l = everywhere; return l.count > shown || l.contains { Self.isCut($0.message) } }
    let l = lines; return l.count > shown || l.prefix(2).contains(where: Self.isCut)
  }
  /// somebody scrolled up to the first message that is there: first those that are read already, then further up in the transcript
  /// at: where to, when somebody asks for one of several places
  func older(_ reach: any Reaching, at place: Session? = nil) {
    if isAll {
      let all = everywhere
      if place == nil, all.count > shown { shown += Self.some; return }
      // the place that reaches back least comes first: from there on something is missing
      guard let p = (place.map { [$0] } ?? all.reversed().filter { Self.isCut($0.message) }.map(\.from)).first(where: { reach.readsMore($0.id) }) else { scroller.waitsAbove(false); return }
      shown += Self.some
      Task { if p.id == session?.id { try? await read(p, reach) } else { await readOther(p, reach) }; try? await Task.sleep(for: .seconds(0.3)); scroller.waitsAbove(false) }
      return
    }
    if lines.count > shown { shown += Self.some; return }
    guard let s = session, reach.readsMore(s.id) else { scroller.waitsAbove(false); return }
    shown += Self.some
    Task { try? await read(s, reach); try? await Task.sleep(for: .seconds(0.3)); scroller.waitsAbove(false) }
  }
  func hush() { word = nil }
  /// (only the checks say something themselves)
  func says(_ t: String) { word = Transcript.oneLine(Transcript.plain(t), 240) }
  /// without the empty lines and the rules drawn across it
  private static func trimmed(_ s: String) -> String {
    s.split(separator: "\n", omittingEmptySubsequences: false).map { String($0.reversed().drop { " \u{a0}".contains($0) }.reversed()) }.filter { !($0.count > 8 && Set($0).isSubset(of: "─━═ ")) }
      .joined(separator: "\n").replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression).trimmingCharacters(in: .newlines)
  }
  /// "Ask for a picture": it goes out at the press, and what stands in the field stays there. It used to fill the field with half a sentence and wait for Return (1 Jan 2027, #146)
  func asksForPicture(_ reach: any Reaching) {
    toChat()
    // (a question of its own comes first: there one answers)
    guard asks == nil, let s = session, !hasAskedForPicture else { return }
    says(Self.canvasAsk(nil, s), reach)
  }
  /// a second press right behind the first asks for nothing more
  private var hasAskedForPicture: Bool { mine.contains { $0.message.text.contains(Self.canvasPart) && ($0.message.at ?? .distantPast).timeIntervalSinceNow > -20 } }
  private static let canvasPart = "desk canvas put"
  /// how that half sentence began. Somebody may still have it in a field
  static var draws: String { L("ช่วยวาดลงกระดานของคุณให้ดูหน่อย: ", "Please draw this on your canvas: ") }
  private static func whole(_ text: String, alone: Bool, _ s: Session) -> String {
    let start = draws.trimmingCharacters(in: .whitespaces)
    guard text.hasPrefix(start) else { return text }
    let about = text.dropFirst(start.count).trimmingCharacters(in: .whitespacesAndNewlines)
    return canvasAsk(about.isEmpty ? alone ? nil : L("สิ่งที่แนบมานี้", "what comes with this") : about, s)
  }
  /// The whole way, for an oracle that has never heard of the canvas: what it is, a picture as a file, a look at it, where it goes, and a word in the chat. In one line: some terminals send at the first new one.
  /// about: nil is what was talked about last. Away from the Mac of this app there may be no `desk`: then a folder does it (SlateWords.swift)
  static func canvasAsk(_ about: String?, _ s: Session) -> String {
    let folder = "~/.config/oc-next/canvas/" + (Slate.folder(of: s.soul) ?? L("ชื่อรีโปของคุณ", "YOUR-REPO")) + "/" + L("ชื่อภาพ", "ANY-NAME") + "/"
    return L("ช่วยทำภาพหนึ่งภาพที่ดูแล้วเข้าใจทันที แล้ววางบนกระดานของคุณ เรื่อง: \(about ?? "ที่เราเพิ่งคุยกันล่าสุด") (กระดานคือหน้าของคุณในแอป Oracle Desk ที่ผมเปิดดูรูปได้) ทำตามนี้ให้จบเลย ไม่ต้องถามกลับ: 1) ทำเป็นไฟล์ PNG หรือ JPEG กว้างราว 1600 px ตัวหนังสือใหญ่ ใช้เครื่องมือวาดที่คุณมี หรือเขียนหน้า HTML หรือ SVG แล้วถ่ายเป็นรูป 2) เปิดดูรูปเองก่อน ว่าไม่มีอะไรขาดหรือทับกัน 3) วางด้วยคำสั่ง \(canvasPart) ไฟล์.png --title \"ชื่อสั้น ๆ\" ถ้าเครื่องไม่มีคำสั่ง desk ให้สร้างโฟลเดอร์ \(folder) แล้วคัดลอกรูปไปไว้ในนั้น 4) บอกในแชทหนึ่งบรรทัดว่าวางอะไรไว้ ถ้าติดตรงไหน บอกว่าติดอะไร",
      "Please make one picture that one understands at a glance and lay it on your canvas, about: \(about ?? "what we talked about last"). (The canvas is your own page in the app Oracle Desk, where I look at pictures.) Do all of this without asking back: 1) Make a PNG or JPEG file, about 1600 px wide, with large words: with any drawing tool you have, or write a page in HTML or SVG and take a picture of it. 2) Look at the picture yourself: nothing cut, nothing over something else. 3) Lay it there: \(canvasPart) FILE.png --title \"A short title\". If this computer has no command desk, make the folder \(folder) and copy the picture into it. 4) Say in the chat in one line what lies there. If something is in the way, say what.")
  }
  /// what it does at this moment: the last thing it began
  static func doing(_ all: [Message]) -> String {
    guard let last = all.last, last.author == .oracle, let step = last.steps.last(where: { $0.kind == .tool }) else { return L("กำลังทำ", "At work") }
    return [Say.tool(step.tool).now, step.detail ?? ""].filter { !$0.isEmpty }.joined(separator: " ")
  }
  /// the picture that it looks at at this moment: the last thing it began, and nothing else has begun since
  static func looksAt(_ all: [Message]) -> Step? {
    guard let last = all.last, last.author == .oracle, let step = last.steps.last(where: { $0.kind == .tool }), step.tool == "Read", step.state == .running || step.state == .ok else { return nil }
    return step.pictures.isEmpty && !Transcript.mediaType(step.detail ?? "").hasPrefix("image/") ? nil : step
  }
  /// all of it in a line or two: what it does, else what it said last, else what it was asked
  static func gist(_ all: [Message], _ s: Session) -> String {
    if Mood(s) == .works, let m = all.last, words(m).isEmpty, !m.steps.isEmpty { return Transcript.oneLine(doing(all), 150) }
    return (last(all) ?? all.last { $0.author != .oracle && $0.author != .note && !$0.text.isEmpty }?.text).map { Transcript.oneLine(Transcript.plain($0), 150) } ?? L("ยังไม่มีข้อความ", "Nothing was said yet")
  }
}

extension Hand {
  #if os(macOS)
  static let card = CGSize(width: 380, height: 590), corner: CGFloat = 16, art: CGFloat = 188, bubble: CGFloat = 64, bar: CGFloat = 340, barArt: CGFloat = 196, inset: CGFloat = 8
  #else
  static let card = CGSize(width: 440, height: 690), corner: CGFloat = 20, art: CGFloat = 226, bubble: CGFloat = 76, bar: CGFloat = 400, barArt: CGFloat = 280, inset: CGFloat = 10
  #endif
}

/// Whoever is looked at, as a card, and a second one at the other side (Two.swift). As faces they stand at the sides: Sides.swift
struct Corner: View {
  let desk: Desk
  var body: some View {
    GeometryReader { g in
      let ground = desk.ground(g.size.width), isBar = !ground.isOver
      ZStack {
        Color.clear.allowsHitTesting(false)
        // (the page is gone, and with it what one takes the window by)
        if ground.isFull { Color.clear.frame(height: Self.head).dragsWindow().frame(maxHeight: .infinity, alignment: .top) }
        // (a card on its way to the other side: there it will stand)
        if let c = desk.crossing { place(Landing(to: c.to, isOver: c.isOver), c.to, ground, g.size).allowsHitTesting(false).accessibilityHidden(true) }
        TearShade(desk: desk)
        ForEach(desk.cards, id: \.slot) { w in
          if let s = w.session {
            place(WatchCard(desk: desk, w: w, s: s, isBar: isBar, art: min(isBar ? Hand.barArt : Hand.art, max(132, g.size.height * (isBar ? 0.23 : 0.24))), wide: wide(ground, g.size), isTight: Self.isTight(g.size), high: g.size.height), w.edge, ground, g.size, w).zIndex(desk.tear?.w === w ? 1 : 0)
          }
        }
        // one message to many is written where one person is read otherwise
        if let h = desk.horn { place(HornCard(desk: desk, h: h, isBar: isBar), desk.hornEdge, ground, g.size).id(ObjectIdentifier(h)) }
        if desk.hasBoth {
          let x = 2 * Hand.inset + BothBox.tall
          BothBox(desk: desk).frame(width: ground.isFull ? g.size.width - 2 * Hand.inset : 2 * Hand.bar + Hand.inset).padding(.horizontal, Hand.inset).padding(.bottom, Hand.inset).frame(minHeight: x, alignment: .bottom)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: desk.joined == .right && !ground.isFull ? .bottomTrailing : .bottomLeading).transition(.move(edge: .bottom).combined(with: .opacity))
        }
        TwoKeys(desk: desk)
      }
      .moves(.spring(duration: 0.34, bounce: 0.12), "\(ground) \(desk.filled == nil) \(desk.cards.map { "\($0.slot) \($0.edge)" }) \(desk.horn == nil) \(desk.hornEdge)")
      .onChange(of: g.size.width, initial: true) { desk.width = g.size.width }
    }
    .background { ForEach(desk.opened) { Reads(desk: desk, w: $0) }; ShareWatch(desk: desk) }
  }
  private func wide(_ ground: Ground, _ all: CGSize) -> CGFloat { desk.wide(ground, all.width, alone: desk.laidFull != nil) }
  private static func side(_ all: CGSize) -> CGFloat { all.width < 600 ? 12 : Hand.corner }
  /// a phone with its keyboard up
  private static func isTight(_ all: CGSize) -> Bool { Hand.hasTouch && all.width < 600 && all.height < 440 }
  /// Beside the page, as high as the window; two without a page between them have half of it each. Or over the page, where the window is too small for both
  private func place(_ card: some View, _ edge: Watch.Side, _ ground: Ground, _ all: CGSize, _ w: Watch? = nil) -> some View {
    let inner = desk.inner(edge, ground), left = (inner ?? edge) == .left, isBar = !ground.isOver, side = Self.side(all), full = desk.hasMenu ? Self.top(false) : Self.top(true)
    let here = Stand(wide: wide(ground, all), tall: isBar ? nil : min(Hand.card.height, all.height - 2 * side - (Self.isTight(all) ? 0 : 40)), top: desk.hasMenu ? Self.top(false) : isBar ? Self.top(left || desk.areTwo && ground.left > 0 || ground.isFull) : side, foot: isBar ? Hand.inset + (desk.hasBoth ? BothBox.tall + Hand.inset : 0) : side, side: isBar ? Hand.inset : side, inner: inner == nil ? 0 : Hand.bar + Hand.inset)
    return card.modifier(Stands(desk: desk, w: w, left: left, here: here, full: Stand(wide: all.width - 2 * Hand.inset, tall: all.height - full - Hand.inset, top: full, foot: Hand.inset, side: Hand.inset, inner: 0)))
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: left ? .bottomLeading : .bottomTrailing)
      .transition(isBar ? .move(edge: left ? .leading : .trailing).combined(with: .opacity) : .scale(scale: 0.12, anchor: left ? .bottomLeading : .bottomTrailing).combined(with: .opacity))
  }
  /// (on a Mac the window's own buttons are at the left. The heads of two stand at one height)
  private static func top(_ isLow: Bool) -> CGFloat {
    #if os(macOS)
    isLow ? head : Hand.inset
    #else
    0
    #endif
  }
  private static let head: CGFloat = 46
}

/// the place at the other side, as large as the card that comes: it lights up as soon as letting go would leave it there
private struct Landing: View {
  let to: Watch.Side, isOver: Bool
  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 34, style: .continuous)
    shape.fill(T.accent.opacity(isOver ? 0.2 : 0.07)).overlay(shape.strokeBorder(isOver ? T.accent : T.ink(0.28), style: StrokeStyle(lineWidth: isOver ? 2.5 : 1.5, dash: isOver ? [] : [7, 6])))
      // (near the edge, where the card comes last)
      .overlay(alignment: to == .left ? .leading : .trailing) { VStack(spacing: 9) { Image(systemName: to == .left ? "arrow.left.to.line" : "arrow.right.to.line").font(.system(size: 24, weight: .semibold)); Text(L("ย้ายมา\nฝั่งนี้", "Move it\nhere")).font(.system(size: 15, weight: .semibold)).multilineTextAlignment(.center) }.foregroundStyle(isOver ? T.accentText : T.text2).frame(width: 96).padding(.vertical, 16).background(T.page.opacity(0.9), in: .rect(cornerRadius: 20, style: .continuous)).padding(18) }
      .animation(.easeOut(duration: 0.14), value: isOver).transition(.opacity).sensoryFeedback(.selection, trigger: isOver)
  }
}

/// Reads one of them for as long as it is open
private struct Reads: View {
  let desk: Desk, w: Watch
  var body: some View {
    Color.clear.frame(width: 0, height: 0)
      // (opened again it is read at once, not when the slow round of its face is over)
      .task(id: "\(w.session?.pane ?? "") \(w.session?.place ?? "")") { await w.follow(desk.reach) { desk.isSeen } }
      .task(id: w.isAll ? places().map(\.id).joined(separator: " ") + (w.session?.id ?? "") : "") { if w.isAll { await w.followOthers(desk.reach, places: places) { desk.isSeen } } }
  }
  private func places() -> [Session] { w.session.map { desk.spots(of: $0).map(\.session) } ?? [] }
}

extension View {
  /// It goes with the finger that draws it to its edge of the window, from wherever on it. Let go past a third of the way, or with a push, it is gone; else it
  /// comes back. Drawn the other way it goes across the window: past the middle, or with a push, it stands at the other side from then on
  /// wide: how wide it is. nil: there is no other side for it
  /// now: at which side it stands at this moment
  func drawnAway(_ side: Watch.Side, now: @escaping () -> Watch.Side, _ desk: Desk, turns: Turns? = nil, wide: CGFloat? = nil, crosses: @escaping () -> Void = {}, card: Session? = nil, close: @escaping (CGPoint) -> Void = { _ in }, _ gone: @escaping () -> Void) -> some View { modifier(DrawnAway(side: side, now: now, desk: desk, turns: turns, wide: wide, crosses: crosses, gone: gone, card: card, close: close)) }
}
/// a card on its way to the other side, and whether it would stay there if it were let go now
struct Crossing: Equatable { let to: Watch.Side, isOver: Bool }

private struct DrawnAway: ViewModifier {
  let side: Watch.Side, now: () -> Watch.Side, desk: Desk, turns: Turns?, wide: CGFloat?, crosses: () -> Void, gone: () -> Void, card: Session?, close: (CGPoint) -> Void
  @State private var drawn: CGFloat = 0
  /// (a gesture may still hold this view as it was before the card changed sides, and what goes across would be taken for out: so it never uses `side`)
  private func out(_ d: CGSize) -> CGFloat { now() == .left ? -d.width : d.width }
  /// so far it is to the other side
  private var across: CGFloat? { wide.map { desk.width - $0 - 2 * Hand.inset }.flatMap { $0 > 80 ? $0 : nil } }
  private func moves(_ far: CGFloat) {
    guard !Solo.isOn else { return }
    let way = across
    drawn = way == nil ? max(0, far) : max(-(way ?? 0), far)
    let to = way.flatMap { far < -28 ? Crossing(to: now().across, isOver: -far > $0 * 0.5) : nil }
    if desk.crossing != to { desk.crossing = to }
  }
  /// push: how fast it went when it was let go, points a second
  private func ends(_ far: CGFloat, _ push: CGFloat) {
    guard !Solo.isOn else { return }
    if desk.crossing != nil { desk.crossing = nil }
    if far > 120 || (far > 30 && far + push * 0.18 > 220) { gone(); if card != nil, wide == nil { withAnimation(Motion.isLess ? nil : .spring(duration: 0.3, bounce: 0.12)) { drawn = 0 } }; return }
    // (from where the finger left it, in one stroke to its new place: the same spring as that of the cards)
    if let way = across, -far > way * 0.5 || (far < -40 && -(far + push * 0.2) > way * 0.75) { return withAnimation(Motion.isLess ? nil : .spring(duration: 0.34, bounce: 0.12)) { drawn = 0; crosses() } }
    withAnimation(Motion.isLess ? nil : .spring(duration: 0.3, bounce: 0.12)) { drawn = 0 }
  }
  #if os(iOS)
  @State private var fallen = CGPoint.zero
  /// By its head it comes along downwards. A little further, and it is a face under the finger, which stays at the nearer edge when it is let go. (Closed it is from there, over the cross)
  private func falls(_ state: UIGestureRecognizer.State, _ far: CGPoint, _ at: CGPoint, _ push: CGFloat) {
    guard !Solo.isOn else { return }
    let isFace = far.y > 110
    switch state {
    case .began, .changed: fallen = CGPoint(x: far.x, y: max(0, far.y)); desk.falling = isFace ? card.map { ($0, at) } : nil
    case .ended where isFace || far.y > 40 && push > 700: desk.falling = nil; close(at); fallen = .zero
    default: desk.falling = nil; withAnimation(Motion.isLess ? nil : .spring(duration: 0.32, bounce: 0.14)) { fallen = .zero }
    }
  }
  #endif
  func body(content: Content) -> some View {
    #if os(iOS)
    content.background { Finger(now: now, turns: turns, crosses: across != nil, moves: moves, ends: ends, falls: falls) }.offset(x: side == .left ? -drawn : drawn)
      .scaleEffect(1 - min(0.55, fallen.y / 1300), anchor: .top).offset(x: fallen.x, y: fallen.y).opacity(fallen.y > 110 ? 0 : 1)
    #else
    let draws = Draws(moves: { if drawn != 0 || abs($0.width) > max(12, abs($0.height) * 1.4) { moves(out($0)) } }, ends: { ends(drawn != 0 ? out($0) : 0, out($1)) })
    content.environment(\.draws, draws).offset(x: side == .left ? -drawn : drawn)
      .gesture(DragGesture(minimumDistance: 18, coordinateSpace: .global).onChanged { draws.moves($0.translation) }.onEnded { draws.ends($0.translation, $0.velocity) })
    #endif
  }
}
#if os(macOS)
/// what takes the card along: how far the mouse went, and how fast it was at the end
struct Draws { let moves: (_ far: CGSize) -> Void, ends: (_ far: CGSize, _ push: CGSize) -> Void }
extension EnvironmentValues { @Entry var draws: Draws? = nil }
extension Draws {
  /// Its head is taken by the mouse also while another app is in front: SwiftUI's own drag hears nothing then (Holding.swift). Below the head there are words, and a mouse selects them
  func takes(_ r: NSPanGestureRecognizer) {
    let far = r.translation(in: r.view), push = r.velocity(in: r.view), to = CGSize(width: far.x, height: far.y)
    switch r.state {
    case .began, .changed: moves(to)
    case .ended: ends(to, CGSize(width: push.x, height: push.y))
    default: ends(.zero, .zero)
    }
  }
}
#endif

#if os(iOS)
/// A finger anywhere on the card, on a row, a button or a text, too. Those have it from the moment it comes down and never give it up to a gesture of SwiftUI, so
/// this one is UIKit's and listens at the window. Once the finger goes to the edge, whatever it had begun there is broken off: nothing is pressed when it is lifted
private struct Finger: UIViewRepresentable {
  let now: () -> Watch.Side, turns: Turns?, crosses: Bool, moves: (CGFloat) -> Void, ends: (CGFloat, CGFloat) -> Void, falls: (UIGestureRecognizer.State, _ far: CGPoint, _ at: CGPoint, _ push: CGFloat) -> Void
  func makeUIView(context: Context) -> Under { Under() }
  func updateUIView(_ v: Under, context: Context) { (v.now, v.turns, v.crosses, v.moves, v.ends, v.falls) = (now, turns, crosses, moves, ends, falls) }
  final class Under: UIView, UIGestureRecognizerDelegate {
    /// it goes from tab to tab, and the card stays
    private var isTurn = false
    /// taken by its head and drawn down: to the bin
    private var isFall = false
    var falls: (UIGestureRecognizer.State, _ far: CGPoint, _ at: CGPoint, _ push: CGFloat) -> Void = { _, _, _, _ in }
    var turns: Turns?
    var now: () -> Watch.Side = { .right }, crosses = false, moves: (CGFloat) -> Void = { _ in }, ends: (CGFloat, CGFloat) -> Void = { _, _ in }
    private lazy var pan: UIPanGestureRecognizer = { let p = UIPanGestureRecognizer(target: self, action: #selector(goes)); p.delegate = self; p.maximumNumberOfTouches = 1; return p }()
    override func willMove(toWindow new: UIWindow?) { super.willMove(toWindow: new); pan.view?.removeGestureRecognizer(pan); new?.addGestureRecognizer(pan) }
    private func out(_ p: CGPoint) -> CGFloat { now() == .left ? -p.x : p.x }
    /// what lies under the finger, from the smallest to the window
    private var below: [UIView] { window.map { w in Array(sequence(first: w.hitTest(pan.location(in: w), with: nil) ?? w) { $0.superview }) } ?? [] }
    private var down = 0.0
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive t: UITouch) -> Bool { down = CACurrentMediaTime(); return bounds.contains(t.location(in: self)) }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
      guard g === pan else { return super.gestureRecognizerShouldBegin(g) }
      let v = pan.velocity(in: window)
      isFall = turns.map { t in pan.location(in: self).y - pan.translation(in: self).y <= t.head && v.y > 0 && v.y > abs(v.x) * 1.3 } ?? false
      if isFall { isTurn = false; return true }
      guard abs(v.x) > abs(v.y) * 1.4 else { return false }
      isTurn = false
      if let t = turns {
        let y = pan.location(in: self).y - pan.translation(in: self).y
        // (who writes moves the cursor by a finger that rested first, or by the ends of what is marked: then it is not for the card. A swipe is)
        if y > bounds.height - t.foot {
          let far = pan.translation(in: window), rested = CACurrentMediaTime() - down - hypot(far.x, far.y) / max(1, hypot(v.x, v.y)) > 0.2, field = below.lazy.compactMap { $0 as? UITextView }.first
          if out(v) <= 0 || field.map({ $0.isFirstResponder && ($0.selectedRange.length > 0 || rested && $0.hasText) }) == true { return false }
        }
        // (where nothing more comes at that side the finger takes the card out with it; inwards it only gives a little and comes back: to the other side a card goes by its head)
        else if y > t.head { if t.isOff { return false }; isTurn = t.has(v.x < 0 ? 1 : -1) || out(v) <= 0 }
        else { guard out(v) > 0 || crosses else { return false } }
      } else { guard out(v) > 0 || crosses else { return false } }
      // (from the very edge of the card it always goes to the tab beside it, whatever lies there)
      let x = pan.location(in: self).x - pan.translation(in: self).x
      if isTurn, x < 36 || x > bounds.width - 36 { return true }
      // a canvas has no end: a finger moves it only as long as something of it is out of sight on that side
      if let b = below.lazy.compactMap({ $0 as? BoardView }).first { return !b.hides(v.x > 0) }
      // code that is wider than the card goes to its own end first
      return !below.contains { x in (x as? UIScrollView).map { s in let rest = s.contentSize.width - s.bounds.width; return rest > 1 && (v.x > 0 ? s.contentOffset.x > 1 : s.contentOffset.x < rest - 1) } ?? false }
    }
    @objc private func goes() {
      let far = out(pan.translation(in: window))
      if isFall {
        if pan.state == .began { for g in below.flatMap({ $0.gestureRecognizers ?? [] }) where g !== pan && g.isEnabled { g.isEnabled = false; g.isEnabled = true } }
        return falls(pan.state, pan.translation(in: window), pan.location(in: window), pan.velocity(in: window).y)
      }
      if isTurn, let t = turns {
        let x = pan.translation(in: window).x
        switch pan.state {
        case .began: for g in below.flatMap({ $0.gestureRecognizers ?? [] }) where g !== pan && g.isEnabled { g.isEnabled = false; g.isEnabled = true }; t.moves(x)
        case .changed: t.moves(x)
        case .ended: t.ends(x, pan.velocity(in: window).x, max(200, bounds.width))
        default: t.ends(0, 0, max(200, bounds.width))
        }
        return
      }
      switch pan.state {
      case .began: for g in below.flatMap({ $0.gestureRecognizers ?? [] }) where g !== pan && g.isEnabled { g.isEnabled = false; g.isEnabled = true }; moves(far)
      case .changed: moves(far)
      case .ended: ends(far, out(pan.velocity(in: window)))
      default: ends(0, 0)
      }
    }
  }
}
#endif

/// how a finger under the head goes from tab to tab. head: so far down the card itself is taken; has: is there one at that side; moves, ends: points to the right, and how fast
/// isOff: under the head nothing goes sideways. foot: so high the field to write in is: from there a finger that goes out always takes the card (Nat, 1 Jan 2027)
struct Turns { let head: CGFloat, foot: CGFloat, isOff: Bool, has: (Int) -> Bool, moves: (CGFloat) -> Void, ends: (_ far: CGFloat, _ push: CGFloat, _ wide: CGFloat) -> Void }
/// (a view of its own: only this one follows the finger)
private struct Slides: ViewModifier {
  let w: Watch
  func body(content: Content) -> some View { content.offset(x: w.slide).opacity(1 - min(0.5, abs(w.slide) / 700)).clipped() }
}

/// a picture as large as the card, or the letters on their colour
private struct Art: View {
  let face: Face, height: CGFloat
  /// (each layer has this shape itself. Cut to it from outside, the fade was round at its foot as well, and the dark under it stood out in the corners: iOS 27.3)
  private static let top = UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34, style: .continuous)
  var body: some View {
    let c = RGB(face.color)
    ZStack {
      if let url = face.image, let img = Pictures.image(url, max: 460) {
        // a face looks out of the upper half of its picture: so much more is taken from the foot than from the top
        GeometryReader { g in
          let all = g.size.width * img.size.height / max(1, img.size.width)
          Image(platform: img).resizable().interpolation(.high).frame(width: g.size.width, height: max(all, g.size.height)).offset(y: -max(0, all - g.size.height) * 0.3)
        }.clipShape(Self.top)
      }
      else { Self.top.fill(LinearGradient(colors: [c.color, c.mixed(.black, 0.45).color], startPoint: .topLeading, endPoint: .bottomTrailing)); Text(face.emoji).font(.system(size: height * 0.62, weight: .bold)).foregroundStyle(.white.opacity(0.2)).fixedSize() }
    }
    .frame(maxWidth: .infinity).frame(height: height)
    .overlay(Self.top.fill(LinearGradient(stops: [.init(color: .black.opacity(0.32), location: 0), .init(color: .clear, location: 0.34), .init(color: T.float.opacity(0.62), location: 0.68), .init(color: T.float, location: 1)], startPoint: .top, endPoint: .bottom)))
    .accessibilityHidden(true)
  }
}

/// quietly in the head of the card, on the line that says where it is: the same chat in the other app
private struct OpensInOne: View {
  let s: Session
  @State private var over = false
  var body: some View {
    let words = L("เปิดแชทใน Oracle One", "Open its chat in Oracle One")
    Button { Sister.one.open(s.chat) } label: {
      HStack(spacing: 4) { Text("Oracle One").font(Role.small.weight(.medium).font); Image(systemName: "arrow.up.right").font(.system(size: 10.5, weight: .bold)) }
        .foregroundStyle(over ? T.text : T.text2).fixedSize().padding(.trailing, 4).contentShape(Rectangle().inset(by: -10))
    }.buttonStyle(.plain).hand().onHover { over = $0 }.help(words).accessibilityLabel(words)
  }
}

/// Letters stand where a picture could be: a press there writes to it, in this chat, that it shall make one. So one sees what was said, and what came of it
private struct AskForFace: View {
  let w: Watch, name: String, then: () -> Void
  @State private var over = false
  var body: some View {
    let isAsked = w.hasAskedForFace, words = isAsked ? L("ขอรูปไปแล้ว", "Asked for a picture") : L("ขอรูปประจำตัว", "Ask for a picture")
    let go = { if !isAsked, w.asks == nil { then() } }
    // (a tap and no button: a button would keep the card from being drawn away, and from its menu, just where one takes hold of it)
      HStack(spacing: 7) { Image(systemName: isAsked ? "checkmark" : "person.crop.circle.badge.plus").font(.system(size: 14, weight: .semibold)); Text(words).font(Role.small.weight(.semibold).font) }
        .foregroundStyle(.white.opacity(isAsked ? 0.75 : 1)).padding(.horizontal, 14).frame(height: Hand.level + 4).background(.black.opacity(over && !isAsked ? 0.62 : 0.42), in: .capsule)
        // (the letters behind it are the same button)
        .padding(.horizontal, 36).frame(maxHeight: .infinity).contentShape(Rectangle())
        .onTapGesture(perform: go).hand(!isAsked).onHover { over = $0 }.opacity(w.asks == nil ? 1 : 0).accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).accessibilityAction(.default, go).accessibilityHidden(w.asks != nil)
      .help(L("เขียนถึง \(name) ให้ทำรูปของตัวเอง", "Writes to \(name) to make a picture of its own")).accessibilityLabel(words)
  }
}

private struct WatchCard: View {
  let desk: Desk, w: Watch, s: Session, isBar: Bool, art: CGFloat, wide: CGFloat
  /// a phone with its keyboard up: the places make room for the chat and the field
  var isTight = false
  /// so high is the window, or what a keyboard leaves of it
  var high: CGFloat = 2000
  /// So many lines the field may grow to: over a keyboard there is room for fewer, because something of the chat has to stay in sight. Beyond that the words scroll in it
  private func lines(_ hasPlaces: Bool) -> CGFloat {
    let free = high - 24 - head - (hasPlaces ? 68 : 0) - 40 - (w.bags.isEmpty ? 0 : 54) - 60
    return max(2, min(isTight ? 5 : 6, (free / ComposerField.line(Role.chat.size)).rounded(.down)))
  }
  @State private var dropping = false
  /// so high is the field with what stands over it
  @State private var foot: CGFloat = 60
  /// as wide as one reads well
  private var column: CGFloat? { isFilled ? Hand.talk : nil }
  /// it is in two hands: its words keep their width until it snaps
  private var torn: Tear? { desk.tear.flatMap { $0.w === w ? $0 : nil } }
  private var isFilled: Bool { desk.filled === w }
  /// where the way out of full screen leads: beside the page, or to the room one came from
  private var smaller: String { if let r = desk.roomBehind { L("กลับไปห้อง \(r.name)", "Back to the room \(r.name)") } else { L("ย่อกลับ", "Leave full screen") } }
  /// so far down it is the card itself that a finger takes
  private var head: CGFloat { isTight ? Self.low : desk.isPhone ? Self.phone : art }
  private static let low: CGFloat = 60, phone: CGFloat = 200
  var body: some View {
    // (while all its places are read together, the head says how all of them are, and where it goes on: one of them may be at work when the one that hears us is not)
    let all = desk.spots(of: s), hasRow = all.count > 1 && !isTight && !desk.hasMenu, together = w.isAll && !w.isScreen && !w.isCanvas && !w.isMission && !w.isHome && all.count > 1, moods = together ? all.map { $0.id == s.id && w.isAtWork ? .works : Mood($0.session) } : [w.isAtWork ? .works : Mood(s)], name = desk.names[s.id] ?? s.soul, two = desk.areTwo
    let mood = moods.min { $0.rawValue < $1.rawValue } ?? .free, these = together ? all.filter { Mood($0.session) == mood } : []
    let said = these.isEmpty || these.count == all.count ? mood.words : mood.words + " · " + (these.count == 1 ? desk.at(these[0].session) : L("\(these.count) ใน \(all.count) ที่", "\(these.count) of \(all.count)"))
    return VStack(spacing: 0) {
      if isTight { lowHead(name).headText().contentShape(Rectangle()).modifier(FillsByTwo { desk.opens(w) }).holds(desk, s, from: .card) }
      else if desk.isPhone { phoneHead(name, said, mood, together ? all.count : 1).headText().contentShape(Rectangle()).holds(desk, s, from: .card) } else {
      Art(face: desk.face(s), height: art).overlay(alignment: .top) {
        HStack(spacing: 8) {
          if s.isAsleep, !together { HStack(spacing: 7) { Image(systemName: Resting.moon).font(.system(size: 11, weight: .bold)).foregroundStyle(.white); Txt(s.isWaking ? Resting.waking : L("หลับ", "asleep") + (s.slept.map { " · " + Resting.since($0) } ?? ""), .small.weight(.semibold), .white) }.padding(.horizontal, 12).frame(height: Hand.level + 4).background(.black.opacity(0.5), in: .capsule) }
          else { HStack(spacing: 7) { if mood == .works { SpinArc(mood.ink, width: 2, part: 0.7).frame(width: 13, height: 13) } else { Circle().fill(mood == .free ? Color.white.opacity(0.5) : mood.ink).frame(width: 9, height: 9) }; Txt(said, .small.weight(.semibold), .white).lineLimit(1) }
            .padding(.horizontal, 12).frame(height: Hand.level + 4).background(.black.opacity(0.5), in: .capsule) }
          Spacer(minLength: 0)
          if desk.canSleep(s) { let at = desk.place(of: s); round(Resting.moon, at.map { L("ให้ \($0) หลับ", "Let \($0) sleep") } ?? Resting.sleep, at: two ? nil : at, isGoing: Resting.shared.going.contains(s.id)) { desk.letSleep(s) } }
          // (its pin, and the way to the other side, are in its menu: a right click or a hold on this head)
          // (the left one goes to the right one, or back; which of them it is does not change)
          if two, desk.joined == nil ? w.edge == .left : w.edge != desk.joined, desk.hasPage(desk.width) {
            round(desk.joined == nil ? "rectangle.righthalf.inset.filled.arrow.right" : "arrow.left.and.right", desk.joined == nil ? L("ให้ยืนชิดกันทางขวา", "Put both at the right") : L("แยกไว้คนละข้าง", "One at each side")) { desk.joined = desk.joined == nil ? .right : nil }
          }
          #if os(iOS)
          // (there is no page behind it where the settings could be)
          if Solo.isOn, !desk.hasMenu { round("gearshape", L("ตั้งค่า", "Settings")) { desk.showsSettings = true } }
          #endif
          if !Solo.isOn {
          round(isFilled ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right", isFilled ? smaller : two ? L("กาง \(name) เต็มจอ", "\(name) in full screen") : L("เต็มจอ", "Full screen")) { desk.opens(w) }
          round("minus", two ? L("ย่อ \(name) ไว้ที่ขอบ", "Make \(name) small") : L("ย่อไว้ที่ขอบ", "Make it small")) { desk.fold(w) }
          round("xmark", two ? L("ปิด \(name)", "Close \(name)") : L("ปิด", "Close")) { desk.shut(w) }
          }
        }.padding(14)
      }
      // (here a card is taken: one finger draws it, two tear it open. On a canvas this is the only place for that)
      .overlay(alignment: .top) { if Hand.hasTouch, !Solo.isOn { Capsule().fill(.white.opacity(0.55)).frame(width: 40, height: 5).padding(.top, 5).allowsHitTesting(false).accessibilityHidden(true) } }
      .saturation(s.isAsleep ? 0.35 : 1).overlay(alignment: .top) { RestTrouble(desk: desk, s: s).padding(.horizontal, 12).padding(.top, 14 + Hand.level + 4 + 8).moves(.easeOut(duration: 0.16), Resting.shared.trouble[s.id]) }.overlay(alignment: .top) {
        if art >= 160, !s.isAsleep, Resting.shared.trouble[s.id] == nil, desk.face(s).image == nil { AskForFace(w: w, name: name) { w.asksForFace(desk.reach) }.frame(height: art - 134).padding(.top, 14 + Hand.level + 4) }
      }.overlay(alignment: .bottomLeading) {
        VStack(alignment: .leading, spacing: 2) {
          // (a long name leaves room for two signs only)
          ViewThatFits(in: .horizontal) { headed(name, false); headed(name, true) }
          HStack(spacing: 6) {
            if together { Txt(L("อยู่ \(all.count) ที่", "In \(all.count) places"), .body, T.text2).lineLimit(1) } else {
            if s.worktree != nil { Image(systemName: "arrow.triangle.branch").font(.system(size: 13, weight: .semibold)).foregroundStyle(T.worksText) }
            if let what = s.job(desk.me) ?? s.says(desk.me) { Txt(what, .row, s.worktree != nil ? T.worksText : T.text).lineLimit(1).padding(.trailing, 4) }
            Image(systemName: desk.symbol(of: s)).font(.system(size: 12)).foregroundStyle(T.text2); Txt(desk.at(s), .body, T.text2).lineLimit(1).fixedSize()
            }
            Spacer(minLength: 6)
            // (seldom wanted: so not beside the field, where a finger that sends would hit it)
            if OwnApp.canHave(desk.soul(s)) { OpensOwnApp(desk: desk, w: w, s: s) }
            if Sister.one.canOpen { OpensInOne(s: s) }
          }
        }.padding(.horizontal, 20).padding(.bottom, 10)
      }.contentShape(Rectangle()).modifier(FillsByTwo { desk.opens(w) }).holds(desk, s, from: .card)
      }
      if hasRow { places(all) }
      friends
      Group {
        if w.isScreen, !s.isAsleep { WatchScreen(desk: desk, w: w, s: s, held: torn.map { ($0.talk == $0.base ? $0.base : $0.full) - 24 }, hides: torn?.hides == true) } else if w.isHome { HomePage(desk: desk, w: w, s: s, name: name).id(s.id).frame(maxWidth: column).frame(minWidth: 0, maxWidth: .infinity) } else if w.isMission { MissionView(desk: desk, w: w, s: s, name: name).frame(maxWidth: column).frame(width: torn?.talk).opacity(torn?.hides == true ? 0 : 1).frame(minWidth: 0, maxWidth: .infinity) } else if w.isCanvas, let of = canvas { WatchCanvas(desk: desk, w: w, s: s, of: of, width: isBar ? wide : nil, name: name) { w.asksForPicture(desk.reach) } } else { WatchTalk(desk: desk, w: w, s: s).frame(maxWidth: column).frame(width: torn?.talk).opacity(torn?.hides == true ? 0 : 1).frame(minWidth: 0, maxWidth: .infinity) }
      }.modifier(Slides(w: w)).overlay { if let r = w.recall, s.isAsleep { RecallView(w: w, name: name, r: r).frame(maxWidth: column) } }
      Rectangle().fill(T.line).frame(height: 1)
      if s.isAsleep || Resting.shared.stands[s.id] != nil { WakeStrip(desk: desk, w: w, s: s) }
      WriteBack(desk: desk, w: w, s: s, name: name, most: isTight || Hand.hasTouch ? lines(hasRow) : 6).frame(maxWidth: column).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { foot = $0 }
    }
    .offersOwnApp(desk, w, s, name)
    .takesFiles(over: $dropping) { w.attach($0, desk.reach); w.focus.take() }
    .overlay { if dropping { RoundedRectangle(cornerRadius: 34, style: .continuous).fill(T.float.opacity(0.92)).overlay { VStack(spacing: 8) { Image(systemName: "photo.badge.plus").font(.system(size: 28, weight: .medium)); Txt(L("วางเพื่อส่งให้ \(name)", "Drop to send to \(name)"), .row, T.text) }.foregroundStyle(T.text) }.allowsHitTesting(false) } }
    // (cut to its round shape as a whole only in two hands, when its words are wider than it is. At rest its ground is round, and its picture: a card that is cut is put together apart for every step of the smallest ring in it)
    .background(T.float, in: .rect(cornerRadius: 34, style: .continuous)).clipShape(.rect(cornerRadius: torn == nil ? 0 : 34, style: .continuous)).overlay { let has = two && w.focus.hasCursor; RoundedRectangle(cornerRadius: 34, style: .continuous).strokeBorder(T.ink(has ? 0.55 : 0.16), lineWidth: has ? 1.5 : 1).allowsHitTesting(false) }
    // (the card for VoiceOver ends here: with the picture of its shadow in it, that picture lay over every button)
    .accessibilityElement(children: .contain).accessibilityLabel(L("กำลังดู \(name)", "Looking at \(name)"))
    .background { RoundedRectangle(cornerRadius: 34, style: .continuous).fill(T.float).background { PaintedShadow(.box(corner: 34), radius: isBar ? 14 : 36, dark: isBar ? 0.18 : 0.45, y: isBar ? 4 : 16) } }
    .drawnAway(w.edge, now: { w.edge }, desk, turns: turns(all.count > 1 && !desk.hasMenu, all), wide: isFilled ? nil : wide, crosses: { desk.joined = nil; desk.shift(w) }, card: s, close: { desk.circles(w, at: $0) }) { if isFilled { desk.opens(w) } else if desk.inner(w.edge, desk.ground(desk.width)) != nil { desk.joined = nil } else { desk.tuck(w) } }
    .tornOpen(desk, w, isAlone: !two || isFilled, head: w.isCanvas && !w.isScreen && !w.isMission ? head + (hasRow ? 68 : 0) : nil, isOff: desk.menu.open != nil || desk.slate.near != nil || desk.seek != nil)
    .background { if desk.slate.near == nil, desk.seek == nil, desk.inviting == nil, desk.active === w { Button("") { if !desk.menuKey(.escape) { if isFilled { desk.opens(w) } else { desk.fold(w) } } }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true); Button("") { w.isScreen.toggle() }.keyboardShortcut("i", modifiers: [.command, .shift]).opacity(0).accessibilityHidden(true) } }
  }
  /// who else sees this chat: in every tab, so that no other page of it hides that
  @ViewBuilder private var friends: some View {
    let own = desk.shares(on: w), others = desk.sharesBeside(w)
    if !own.isEmpty || !others.isEmpty {
      VStack(spacing: 0) {
        ForEach(own) { sh in ShareStrip(desk: desk, sh: sh, w: desk.session(of: sh)?.id == s.id ? w : nil, isLow: isTight) }
        ForEach(others) { ShareStrip(desk: desk, sh: $0, isLow: isTight) }
      }.frame(maxWidth: column).frame(maxWidth: .infinity).background { Rectangle().fill(T.ink(0.04)) }.overlay(alignment: .top) { Rectangle().fill(T.line).frame(height: 1) }.overlay(alignment: .bottom) { Rectangle().fill(T.line).frame(height: 1) }
    }
  }
  /// everybody has one; where nothing lies yet it says how something gets there
  private var canvas: String? { desk.folder(of: s) }
  private enum Tab { case chat, home, mission, canvas, screen }
  /// as they stand in the head, from the left to the right
  private var tabs: [Tab] { (Solo.isOn ? [.chat, .home, .mission] : [.chat, .mission]) + (canvas == nil ? [] : [.canvas]) + (s.isAsleep ? [] : [.screen]) }
  private var tab: Tab { w.isScreen && !s.isAsleep ? .screen : w.isHome ? .home : w.isMission ? .mission : w.isCanvas && canvas != nil ? .canvas : .chat }
  private func show(_ t: Tab) { switch t { case .chat: w.toChat(); case .home: w.isHome = true; case .mission: w.isMission = true; case .canvas: w.isCanvas = true; case .screen: w.isScreen = true } }
  /// Under the head a finger goes to the next place in the row over the chat, or from tab to tab, or nowhere: that is for the person to say (Swipe). Past the last one, on the head and on the field it takes the card
  private func turns(_ hasPlaces: Bool, _ told: [Spot]) -> Turns {
    let all = told.filter { !$0.isJob } + told.filter(\.isJob), here = w.isAll && !w.isScreen ? -1 : all.firstIndex { $0.id == s.id } ?? -1
    // (with one place alone there is no other to go to: then it goes from tab to tab. Nat, 1 Jan 2027)
    let swipe = desk.swipe == .places && !hasPlaces ? .tabs : desk.swipe
    func beside(_ by: Int) -> (() -> Void)? {
      switch swipe {
      case .off: return nil
      case .places: return hasPlaces && all.indices.contains(here + by) ? { desk.read(all[here + by].session) } : nil
      case .tabs: let t = tabs; return t.firstIndex(of: tab).flatMap { t.indices.contains($0 + by) ? t[$0 + by] : nil }.map { to in { show(to) } }
      }
    }
    // (over a keyboard on a phone their row is not there, and they are all the same)
    return Turns(head: head + (hasPlaces && !isTight ? 68 : 0), foot: foot, isOff: swipe == .off, has: { beside($0) != nil }, moves: { w.turning += 1; w.slide = beside($0 < 0 ? 1 : -1) == nil ? $0 * 0.15 : $0 }, ends: { far, push, wide in
      let to = beside(far < 0 ? 1 : -1), goes = abs(far) > wide * 0.32 || abs(far) > 24 && far * push > 0 && abs(far + push * 0.18) > wide * 0.5
      guard let to, goes else { return withAnimation(Motion.isLess ? nil : .spring(duration: 0.26, bounce: 0.1)) { w.slide = 0 } }
      if Motion.isLess { w.slide = 0; return to() }
      let out = far < 0 ? -wide : wide
      withAnimation(.easeOut(duration: 0.11)) { w.slide = out }
      // (by the clock, and not by the end of the animation: that is not always told, and then nothing at all would stand there)
      w.turning += 1
      let turn = w.turning
      Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(115))
        guard w.turning == turn else { return }
        var t = Transaction(); t.disablesAnimations = true
        withTransaction(t) { to(); w.slide = -out * 0.6 }
        try? await Task.sleep(for: .milliseconds(16))
        withAnimation(.spring(duration: 0.24, bounce: 0.12)) { w.slide = 0 }
      }
    })
  }
  // ── on a phone ──
  /// Its name has a line of its own and stands whole; what one presses is as large as a finger, so the seldom things are behind one button; and the tabs say in words what they are
  private func phoneHead(_ name: String, _ said: String, _ mood: Mood, _ places: Int) -> some View {
    Art(face: desk.face(s), height: Self.phone)
      .overlay(alignment: .top) { if !Solo.isOn { Capsule().fill(.white.opacity(0.55)).frame(width: 40, height: 5).padding(.top, 5).allowsHitTesting(false).accessibilityHidden(true) } }
      .saturation(s.isAsleep ? 0.35 : 1)
      .overlay {
        VStack(alignment: .leading, spacing: 0) {
          HStack(spacing: 6) {
            HStack(spacing: 7) {
              if s.isAsleep { Image(systemName: Resting.moon).font(.system(size: 11, weight: .bold)).foregroundStyle(.white) } else if mood == .works { SpinArc(mood.ink, width: 2, part: 0.7).frame(width: 13, height: 13) } else { Circle().fill(mood == .free ? Color.white.opacity(0.5) : mood.ink).frame(width: 9, height: 9) }
              Txt(s.isAsleep ? s.isWaking ? Resting.waking : L("หลับ", "asleep") + (s.slept.map { " · " + Resting.since($0) } ?? "") : said, .small.weight(.semibold), .white).lineLimit(1)
            }.padding(.horizontal, 12).frame(height: 36).background(.black.opacity(0.5), in: .capsule)
            Spacer(minLength: 0)
            Menu { others } label: { large("ellipsis", isGoing: Resting.shared.going.contains(s.id)) }.menuIndicator(.hidden).buttonStyle(.plain).accessibilityLabel(L("เพิ่มเติม", "More"))
            if !Solo.isOn {
            Button { desk.fold(w) } label: { large("minus") }.buttonStyle(.plain).accessibilityLabel(L("ย่อไว้ในแถบล่าง", "Make it small"))
            Button { desk.shut(w) } label: { large("xmark") }.buttonStyle(.plain).accessibilityLabel(L("ปิด", "Close"))
            }
          }
          Spacer(minLength: 0)
          // (a smaller size where the name is long. Not `minimumScaleFactor`: with larger text iOS then gave it the room of the small letters and drew the large ones, cut)
          ViewThatFits(in: .horizontal) { Txt(name, .title, T.text); Txt(name, .title.plus(-6), T.text); Txt(name, .beside, T.text) }.lineLimit(1).padding(.horizontal, 6)
          HStack(spacing: 6) {
            if places > 1 { Txt(L("อยู่ \(places) ที่", "In \(places) places"), .body, T.text2).lineLimit(1) } else {
              if s.worktree != nil { Image(systemName: "arrow.triangle.branch").font(.system(size: 13, weight: .semibold)).foregroundStyle(T.worksText) }
              if let what = s.job(desk.me) ?? s.says(desk.me) { Txt(what, .row, s.worktree != nil ? T.worksText : T.text).lineLimit(1).padding(.trailing, 4) }
              Image(systemName: desk.symbol(of: s)).font(.system(size: 12)).foregroundStyle(T.text2); Txt(desk.at(s), .body, T.text2).lineLimit(1).fixedSize()
            }
          }.padding(.horizontal, 6).padding(.bottom, 8)
          HStack(spacing: 0) { ForEach(tabs, id: \.self) { wide($0) } }.background(T.ink(0.1), in: .capsule).overlay(PillRim(T.ink(0.14), lineWidth: 1).allowsHitTesting(false))
        }.padding(.horizontal, 14).padding(.top, 14).padding(.bottom, 6)
      }
      .overlay(alignment: .top) { RestTrouble(desk: desk, s: s).padding(.horizontal, 12).padding(.top, 64).moves(.easeOut(duration: 0.16), Resting.shared.trouble[s.id]) }
  }
  /// while one writes: whose chat it is, which place hears it, and as much room as there is for what was said
  private func lowHead(_ name: String) -> some View {
    HStack(spacing: 10) {
      FaceView(desk.face(s), size: 36).opacity(s.isAsleep ? 0.5 : 1)
      VStack(alignment: .leading, spacing: 0) {
        Txt(name, .row.weight(.semibold), T.text).lineLimit(1)
        // (the place first: that is what one has to know, and the end of a long line is cut)
        Txt([desk.at(s), s.job(desk.me) ?? s.says(desk.me)].compactMap { $0 }.joined(separator: " · "), .small, T.text2).lineLimit(1)
      }
      Spacer(minLength: 0)
      Button { w.focus.drop() } label: { large("keyboard.chevron.compact.down", isDark: false) }.buttonStyle(.plain).accessibilityLabel(L("เก็บคีย์บอร์ด", "Put the keyboard away"))
      if !Solo.isOn { Button { desk.shut(w) } label: { large("xmark", isDark: false) }.buttonStyle(.plain).accessibilityLabel(L("ปิด", "Close")) }
    }.padding(.leading, 16).padding(.trailing, 10).frame(height: Self.low - 1).overlay(alignment: .bottom) { Rectangle().fill(T.line).frame(height: 1).offset(y: 1) }.padding(.bottom, 1)
  }
  private func large(_ symbol: String, isDark: Bool = true, isGoing: Bool = false) -> some View {
    Image(systemName: symbol).font(.system(size: 15, weight: .bold)).foregroundStyle(isDark ? .white : T.text).frame(width: 44, height: 44).overlay { if isGoing { SpinArc(.white, width: 2, part: 0.35, seconds: 1.4) } }.background(isDark ? .black.opacity(0.5) : T.ink(0.08), in: .circle).contentShape(Circle())
  }
  private func wide(_ t: Tab) -> some View {
    let on = tab == t, words = switch t { case .chat: L("แชท", "Chat"); case .home: L("บ้าน", "Home"); case .mission: L("ภารกิจ", "Mission"); case .canvas: Level.canvas.words; case .screen: L("หน้าจอ", "Screen") }
    let asks = switch t { case .mission: desk.mission(of: s).map { $0.ask != nil && desk.said(to: $0) == nil } ?? false; case .canvas: canvas.map { desk.files.slateHeads[$0]?.asks == true } ?? false; default: false }
    return Button { show(t) } label: {
      Txt(words, .small.weight(.semibold), on ? T.onText : T.text).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity).frame(height: 44).background(on ? T.text : .clear, in: .capsule)
        .overlay(alignment: .topTrailing) { if asks, !on { Circle().fill(T.needs).frame(width: 8, height: 8).offset(x: -9, y: 9) } }.contentShape(Capsule())
    }.buttonStyle(.plain).accessibilityShowsLargeContentViewer { Text(words) }.accessibilityLabel(words).accessibilityAddTraits(on ? .isSelected : [])
  }
  @ViewBuilder private var others: some View {
    if desk.canSleep(s) { Button { desk.letSleep(s) } label: { Label(desk.place(of: s).map { L("ให้ \($0) หลับ", "Let \($0) sleep") } ?? Resting.sleep, systemImage: Resting.moon) } }
    #if os(iOS)
    if Solo.isOn { Button { desk.showsSettings = true } label: { Label(L("ตั้งค่า", "Settings"), systemImage: "gearshape") } }
    #endif
    if !Solo.isOn { Button { desk.opens(w) } label: { Label(isFilled ? L("ย่อกลับ", "Leave full screen") : L("เต็มจอ", "Full screen"), systemImage: isFilled ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right") } }
    Button { desk.pin(s, !desk.isPinned(s)) } label: { Label(desk.isPinned(s) ? L("เลิกปักหมุด", "Unpin") : L("ปักหมุดไว้ด้านบน", "Pin to the top"), systemImage: desk.isPinned(s) ? "pin.slash" : "pin") }
    if desk.canShare(s) { let f = desk.shared(s)?.friend; Button { desk.invites(s) } label: { Label(f.map { L(around("แชร์กับ", $0, "อยู่"), "Shared with \($0)") } ?? L("แชร์ให้เพื่อน…", "Share with a friend…"), systemImage: f == nil ? "person.badge.plus" : "eye") } }
    if desk.face(s).image == nil, !s.isAsleep, w.asks == nil, !w.hasAskedForFace { Button { w.asksForFace(desk.reach) } label: { Label(L("ขอรูปประจำตัว", "Ask for a picture"), systemImage: "person.crop.circle.badge.plus") } }
    if OwnApp.canHave(desk.soul(s)) { Button { w.goesToApp(desk.soul(s)) } label: { Label(L("เปิดแอปของมันเอง", "Open its own app"), systemImage: "arrow.up.forward.app") } }
    if Sister.one.canOpen { Button { Sister.one.open(s.chat) } label: { Label(L("เปิดแชทใน Oracle One", "Open its chat in Oracle One"), systemImage: "arrow.up.right") } }
  }
  /// its name, and the switch between what was said, its canvas and its terminal
  private func headed(_ name: String, _ isTight: Bool) -> some View {
    HStack(spacing: 12) {
      Txt(name, .title, T.text).lineLimit(1)
      Spacer(minLength: 0)
      if !desk.hasMenu { HStack(spacing: 0) {
        half("bubble.left.fill", L("แชท", "Chat"), isTight, !w.isScreen && !w.isMission && !w.isHome && !(w.isCanvas && canvas != nil)) { w.toChat() }
        if Solo.isOn { half("house.fill", L("บ้าน", "Home"), isTight, w.isHome) { w.isHome = true } }
        half("flag.fill", L("ภารกิจ", "Mission"), isTight, w.isMission, asks: desk.mission(of: s).map { $0.ask != nil && desk.said(to: $0) == nil } ?? false) { w.isMission = true }
        if let canvas { half(Level.canvas.symbol, Level.canvas.words, isTight, w.isCanvas, asks: desk.files.slateHeads[canvas]?.asks == true) { w.isCanvas = true } }
        // (one that sleeps has none)
        if !s.isAsleep { half("terminal", L("หน้าจอ", "Screen"), isTight, w.isScreen) { w.isScreen = true } }
      }.padding(3).background(T.float.opacity(0.6), in: .capsule).background(T.ink(0.1), in: .capsule).overlay(PillRim(T.ink(0.14), lineWidth: 1)).fixedSize() }
    }
  }
  private func half(_ symbol: String, _ words: String, _ isTight: Bool, _ on: Bool, asks: Bool = false, _ then: @escaping () -> Void) -> some View {
    Button(action: then) {
      Group { if isTight { Image(systemName: symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(on ? T.onText : T.text) } else { Txt(words, .small.weight(.semibold), on ? T.onText : T.text) } }
        .padding(.horizontal, isTight ? 10 : 12).frame(height: Hand.level).background(on ? T.text : .clear, in: .capsule).overlay(alignment: .topTrailing) { if asks, !on { Circle().fill(T.needs).frame(width: 7, height: 7).offset(x: -4, y: 4) } }.contentShape(Capsule())
    }.buttonStyle(.plain).hand().help(symbol != "terminal" ? words : words + " ⇧⌘I").accessibilityLabel(words).accessibilityAddTraits(on ? .isSelected : [])
  }
  /// at: of several places it is about this one
  private func round(_ symbol: String, _ words: String, at: String? = nil, about: String? = nil, isGoing: Bool = false, _ then: @escaping () -> Void) -> some View {
    Button(action: then) {
      HStack(spacing: 0) {
        Image(systemName: symbol).font(.system(size: 13, weight: .bold)).frame(width: Hand.level + 4, height: Hand.level + 4).overlay { if isGoing { SpinArc(.white, width: 2, part: 0.35, seconds: 1.4) } }
        if let at { Text(at.count > 12 ? at.prefix(11) + "…" : at).font(Role.small.weight(.semibold).font).fixedSize().padding(.trailing, 11) }
      }.foregroundStyle(.white).background(.black.opacity(0.5), in: .capsule).contentShape(Capsule())
    }.buttonStyle(.plain).hand().help(about ?? words).accessibilityLabel(words)
  }
  /// every computer and worktree it is on: one after another, to read what goes on at each
  @ViewBuilder private func places(_ told: [Spot]) -> some View {
    // (its own chats before those of its worktrees: the first one after the megaphone is the one that is meant most often)
    let all = told.filter { !$0.isJob } + told.filter(\.isJob), isOn = w.isAll && !w.isScreen
    // as many as have room for their words are all to be seen at once; more go past
    let n = CGFloat(all.count), one = ((torn.map { $0.talk == $0.base ? $0.base : $0.full } ?? wide) - 28 - 6 * n - Self.all(isOn)) / n
    if one >= 84 { HStack(spacing: 6) { every(all); ForEach(all) { tile($0, isTight: one < 100) } }.padding(.horizontal, 14).padding(.vertical, 6).moves(.easeOut(duration: 0.18), isOn) } else {
    // (the way to all of them stays where it is)
    HStack(spacing: 8) { every(all).padding(.leading, 14); ScrollViewReader { to in
      ScrollView(.horizontal) {
        HStack(spacing: 8) { ForEach(all) { tile($0).frame(maxWidth: 150).id($0.id) } }.padding(.trailing, 14).thinScrollers()
      }.scrollIndicators(.hidden).padding(.vertical, 6).onAppear { if !w.isAll, s.id != all.first?.id { to.scrollTo(s.id, anchor: .center) } }.onChange(of: s.id) { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { to.scrollTo(s.id, anchor: .center) } }
    } }.fixedSize(horizontal: false, vertical: true)
    }
  }
  /// All of them in one, by the clock: the first tile of the row, small while one place is read, and larger with how many they are when it is on. (It stood round at the other end for an hour, and Nat wanted this one
  /// back, 31 Dec 2026. Whom a word goes to is said by the ring, and by the megaphone beside the arrow. Without a word: closed it is the megaphone alone, and pressed it stretches and has the number beside it. That is the prettier one, he said the same day)
  private static func all(_ on: Bool) -> CGFloat { on ? 72 : 50 }
  private func every(_ all: [Spot]) -> some View {
    let on = w.isAll && !w.isScreen, works = all.contains { Mood($0.session) == .works }, needs = all.contains { Mood($0.session) == .needs }
    return Button { w.toChat(); w.turn(all: !on) } label: {
      HStack(spacing: 7) {
        Image(systemName: "megaphone.fill").font(.system(size: 17, weight: .semibold))
        if on { Text("\(all.count)").font(.system(size: 17, weight: .semibold)).monospacedDigit(); if needs || works { Circle().fill((needs ? Mood.needs : .works).ink).frame(width: 8, height: 8) } }
      }.foregroundStyle(on ? T.onText : T.text2).lineLimit(1).fixedSize().frame(width: Self.all(on), height: 56).background(on ? T.text : T.ink(0.08), in: .rect(cornerRadius: 16, style: .continuous)).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().help(L("อ่านทุกที่รวมกัน และส่งถึงทุกที่", "Read all places together, and tell all of them")).accessibilityLabel(L("ทั้งหมด \(all.count) ที่ เรียงตามเวลา", "All \(all.count) places, by time")).accessibilityAddTraits(on ? .isSelected : [])
  }
  private func tile(_ p: Spot, isTight: Bool = false) -> some View {
    // (all are read together: the one with the ring hears what is written)
    let isAll = w.isAll && !w.isScreen, on = p.id == s.id && !isAll, hears = isAll && desk.goesToAll(w, s) && !p.session.isAsleep
    return Button { if isAll { desk.aims(w, at: p.session) } else { desk.read(p.session) } } label: {
      VStack(alignment: .leading, spacing: 3) {
        Txt(p.what, .small.weight(.semibold), on ? T.onText : T.text).lineLimit(1)
        HStack(spacing: 5) { Circle().fill(Mood(p.session).ink).frame(width: 8, height: 8); if !isTight { Image(systemName: p.symbol).font(.system(size: 11)).foregroundStyle(on ? T.onText.opacity(0.7) : T.text2) }; Txt(p.at, .small, on ? T.onText.opacity(0.7) : T.text2).lineLimit(1) }
      }.padding(.horizontal, isTight ? 9 : 11).frame(minWidth: 84, maxWidth: .infinity, minHeight: 56, alignment: .leading).background(on ? T.text : T.ink(0.08), in: .rect(cornerRadius: 16, style: .continuous)).overlay { if hears { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(T.works, lineWidth: 2) } }.contentShape(Rectangle())
    }.buttonStyle(.plain).hand().accessibilityLabel("\(p.words), \(p.about)").accessibilityAddTraits(on || hears ? .isSelected : [])
  }
}

/// its canvas beside the page: the same rows, laid out for so little room
private struct WatchCanvas: View {
  let desk: Desk, w: Watch, s: Session, of: String
  /// nil: as wide as the card
  var width: CGFloat?
  let name: String, asks: () -> Void
  @State private var wide: CGFloat = 0
  /// its ground was pressed, there in the window
  @State private var pressed: CGPoint?
  var body: some View {
    if desk.files.slateHeads[of] == nil { empty } else { there.overlay { if let p = pressed { GroundMoons(desk: desk, w: w, s: s, name: name, at: p, asks: asks) { pressed = nil } } }.onChange(of: s.id) { pressed = nil } }
  }
  private var empty: some View {
    VStack(spacing: 6) {
      Image(systemName: Level.canvas.symbol).font(.system(size: 30, weight: .medium)).foregroundStyle(T.text3).padding(.bottom, 6)
      Txt(L("ยังไม่มีอะไรบนกระดานของ \(name)", "Nothing lies on \(name)'s canvas yet"), .crew, T.text).multilineTextAlignment(.center)
      Txt(L("บอกในแชทว่าอยากเห็นอะไร แล้วมันวาดมาวางให้ดูที่นี่", "Say in the chat what you want to see, and it lays it here"), .body, T.text2).multilineTextAlignment(.center)
      Button(L("ขอให้วาด", "Ask for a picture"), action: asks).buttonStyle(Pill(kind: .primary, height: 40)).padding(.top, 12)
    }.fixedSize(horizontal: false, vertical: true).padding(.horizontal, 28).frame(maxWidth: .infinity, maxHeight: .infinity)
  }
  private var does: SlateDoes { var d = desk.does(of); d.ground = { pressed = $0 }; return d }
  private var there: some View {
    let w = (width ?? wide) - 16
    return Group {
      if w > 60 { SlateBoard(desk.rows(of: of), width: w, look: T.slate, face: desk.painter(of).face, pad: 10, does: does) } else { Color.clear }
    }.frame(maxWidth: .infinity, maxHeight: .infinity).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { if wide != $0 { wide = $0 } }.reads(of, desk)
  }
}

/// its terminal as it is right now, in the place of the messages
private struct WatchScreen: View {
  let desk: Desk, w: Watch, s: Session
  /// the card is in two hands: so wide its words stay
  var held: CGFloat?, hides = false
  var body: some View {
    VStack(spacing: 10) {
      TerminalWords(of: s.id, least: 9.5, most: 13, edge: 14, wraps: true, isSeen: desk.isSeen, held: held, ink: T.text, danger: T.danger) { [reach = desk.reach] in try await reach.screen($0) }.opacity(hides ? 0 : 1)
        .background(T.well, in: .rect(cornerRadius: 16, style: .continuous)).clipShape(.rect(cornerRadius: 16, style: .continuous)).accessibilityElement(children: .contain).accessibilityLabel(L("หน้าจอเทอร์มินัล", "Its terminal"))
      // (what it asks is answered with the buttons of the chat: a press here cannot reach the terminal)
      if w.asks != nil || Mood(s) == .needs {
        Button { w.isScreen = false } label: { HStack(spacing: 8) { Image(systemName: "exclamationmark.circle.fill").font(.system(size: 15)); Txt(L("รอคำตอบจากคุณ ตอบในแชท", "Waits for you. Answer in the chat"), .body.weight(.semibold), T.needsText) }.foregroundStyle(T.needsText).frame(maxWidth: .infinity, minHeight: 34).contentShape(Rectangle()) }.buttonStyle(.plain).hand()
      }
    }.padding(.horizontal, 12).padding(.vertical, 10).frame(maxHeight: .infinity)
  }
}

/// its last words, and what it does at this moment
struct WatchTalk: View {
  let desk: Desk, w: Watch, s: Session
  var body: some View {
    // (somebody who is in one place only has nothing to be put together)
    let spots = w.isAll ? desk.spots(of: s) : [], mood = Mood(s), all = (w.isAll ? w.everywhere : w.lines.map { Watch.Line(message: $0, from: s, at: $0.said ?? $0.at ?? .distantPast) }).suffix(w.shown), older = w.hasOlder
    let days = Dictionary(zip(all.dropFirst(), all).map { ($0.id, !Calendar.current.isDate($0.at, inSameDayAs: $1.at)) }, uniquingKeysWith: { a, _ in a }), eyes = desk.eyeLines(w)
    ChatScroll(w.scroller, hasOlder: older, short: .top, fills: false, loadOlder: { w.older(desk.reach) }) {
      VStack(alignment: .leading, spacing: 14) {
        if !w.isRead { wait(L("กำลังอ่าน", "Reading")) }
        else if let t = w.terminal, all.isEmpty {
          Txt(L("ไม่มีบทสนทนาให้อ่าน นี่คือจอเทอร์มินัลของมัน", "There is no transcript to read. This is its terminal"), .small, T.text2).fixedSize(horizontal: false, vertical: true)
          Text(t).font(.system(size: 11, design: .monospaced)).lineSpacing(2).foregroundStyle(T.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).padding(12).frame(maxWidth: .infinity, alignment: .leading).background(T.well, in: .rect(cornerRadius: 14, style: .continuous))
        }
        else if let t = w.trouble, all.isEmpty { Txt(Say.problem(t), .body, T.danger).fixedSize(horizontal: false, vertical: true) }
        else if all.isEmpty { if w.unread(spots.map(\.session)) == 0 { Txt(L("ยังไม่มีข้อความ", "Nothing was said yet"), .body, T.text2) } }
        else if older { wait(L("กำลังเปิดข้อความเก่า", "Loading what came before")) }
        else { Txt(L("จุดเริ่มต้นของแชท", "The start of this chat"), .small, T.text3).frame(maxWidth: .infinity) }
        ForEach(all) { l in
          VStack(alignment: .leading, spacing: 5) {
            if let f = eyes.from[l.id] { EyeLine(friend: f, sees: true) }
            // the first one, and the first of every day, say the day too
            let p = spots.first { $0.id == l.from.id }
            if l.message.author != .note, l.at > .distantPast { when(l, days[l.id] ?? true, p) }
            row(l.message, l.from, p)
            if let f = eyes.to[l.id] { EyeLine(friend: f, sees: false) }
          }.message(l.id)
        }
        if w.isAll { let n = w.unread(spots.map(\.session)); if n > 0 { wait(L("กำลังอ่านอีก \(n) ที่", "Reading \(n) more")) } }
        // (without a word about it one would take the others for all there is)
        ForEach(spots.filter { w.trouble(at: $0.session) != nil && ($0.id != s.id || !all.isEmpty) }) { p in
          Txt("\(p.what) · \(p.at): " + (w.trouble(at: p.session) == "no transcript" ? L("ยังไม่มีบทสนทนาให้อ่าน", "there is no transcript to read") : L("ตอนนี้อ่านไม่ได้", "cannot be read at the moment")), .small, T.text2).fixedSize(horizontal: false, vertical: true)
        }
        // what goes on at the other places
        ForEach(spots.filter { $0.id != s.id }) { p in
          if Mood(p.session) == .needs { Button { desk.read(p.session) } label: { note("exclamationmark.circle.fill", L("\(p.what) · \(p.at) รอคำตอบจากคุณ", "\(p.what) · \(p.at) waits for your answer"), T.needsText) }.buttonStyle(.plain).hand() }
          else if Mood(p.session) == .works { wait("\(p.what) · \(p.at): \(w.doing(at: p.session))") }
        }
        if !s.isAsleep, s.can(.tokens), w.wantsToken || isSpent(all) && !Tokens.shared.hasMoved(s.id) || Tokens.shared.going[s.id] != nil { TokenCard(desk: desk, w: w, s: s, isSpent: isSpent(all)) }
        if let q = w.asks { Asking(desk: desk, w: w, q: q) }
        else if mood == .needs, !w.isAtWork {
          note("exclamationmark.circle.fill", L("รอคำตอบจากคุณ", "Waits for your answer"), T.needsText)
          // (a question that we cannot read is shown as it stands there)
          if let there = w.instead, !there.isEmpty {
            Text(there.split(separator: "\n", omittingEmptySubsequences: false).suffix(14).joined(separator: "\n")).font(Role.mono.font).foregroundStyle(T.text).frame(maxWidth: .infinity, alignment: .leading).padding(12).background(T.well, in: .rect(cornerRadius: 14, style: .continuous))
            Button(L("ดูหน้าจอของมัน", "See its screen")) { w.isScreen = true }.buttonStyle(Pill(height: 36))
          }
        }
        else if mood == .works || w.isAtWork, w.isRead {
          let looks = Thrift.shared.saves ? nil : Watch.looksAt(w.talk)
          wait((spots.first { $0.id == s.id }.map { "\($0.what) · \($0.at): " } ?? "") + Watch.doing(w.talk))
          ZStack { if let looks { LiveShot(step: looks, chat: s.chat).id(looks.id).transition(.opacity) } }.frame(maxWidth: .infinity, alignment: .leading).moves(.easeOut(duration: 0.18), looks?.id)
        }
      }.scrollTargetLayout().padding(.horizontal, 20).padding(.vertical, 14).frame(maxWidth: .infinity, alignment: .leading)
    }.id(w.isAll ? "all " + s.soul : s.id).frame(maxHeight: .infinity)
  }
  /// the last thing this one said is that its limit is reached, and that is so still
  private func isSpent(_ all: ArraySlice<Watch.Line>) -> Bool {
    if desk.actsSpent { return true }
    guard Mood(s) != .works, let f = all.last(where: { $0.from.id == s.id && $0.message.author == .oracle })?.message.failure else { return false }
    return f.kind == .limit && !f.isOver
  }
  /// when it was said, and where: a click there reads that place alone
  @ViewBuilder private func when(_ l: Watch.Line, _ isNewDay: Bool, _ p: Spot?) -> some View {
    let mine = l.message.author != .oracle
    HStack(spacing: 6) {
      Txt(isNewDay ? Say.day(l.at) : Say.hour(l.at), .small.weight(.semibold), T.text2).monospacedDigit().fixedSize()
      if let p { Button { desk.read(p.session) } label: { Txt("\(p.what) · \(p.at)", .small, p.isJob ? T.worksText : T.text2).lineLimit(1).contentShape(Rectangle()) }.buttonStyle(.plain).hand().accessibilityLabel(L("ดูเฉพาะ \(p.what) · \(p.at)", "Only \(p.what) · \(p.at)")) }
    }.frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
  }
  private func wait(_ words: String) -> some View { HStack(spacing: 10) { SpinArc(T.works, width: 2, part: 0.7).frame(width: 14, height: 14); Txt(words, .body, T.worksText).lineLimit(2).truncationMode(.middle) } }
  private func note(_ symbol: String, _ words: String, _ ink: Color) -> some View { HStack(spacing: 9) { Image(systemName: symbol).font(.system(size: 15)).foregroundStyle(ink); Txt(words, .body.weight(.semibold), ink) } }
  @ViewBuilder private func row(_ m: Message, _ s: Session, _ p: Spot?) -> some View {
    if m.author == .oracle {
      if let f = m.failure { Txt(f.detail, .body, T.danger).fixedSize(horizontal: false, vertical: true) } else {
        VStack(alignment: .leading, spacing: 10) {
          if m.steps.contains(where: { $0.kind == .tool }) { StepsFold(w: w, m: m, live: Mood(s) == .works && m.text.isEmpty && m.id == w.talk.last?.id, chat: s.chat) }
          if !Watch.words(m).isEmpty { MarkdownView(Watch.words(m), style: T.markdown).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()).passes(Watch.words(m), from: s, isMine: false, desk) }
        }
      }
    } else if m.author == .note {
      Button { w.scroller.waitsAbove(true); w.older(desk.reach, at: p?.session) } label: { Txt((p.map { "\($0.what) · \($0.at): " } ?? "") + "\(Say.note(m)) · \(L("โหลดเพิ่ม", "Load more"))", .small, T.text2).lineLimit(1).frame(maxWidth: .infinity, minHeight: 30).contentShape(Rectangle()) }.buttonStyle(.plain).hand()
    } else {
      let c = RGB(desk.face(s).color)
      VStack(alignment: .trailing, spacing: 5) {
        let files = w.files(of: m), shots = files.filter { $0.isImage && ($0.local != nil || $0.path.hasPrefix("shot:") || m.id.hasPrefix("mine-")) }, rest = files.filter { f in !shots.contains { $0.id == f.id } }
        if !shots.isEmpty { Shots(files: shots) }
        ForEach(rest) { f in HStack(spacing: 6) { Image(systemName: f.isImage ? "photo" : "paperclip").font(.system(size: 12, weight: .medium)); Txt(f.name, .small, T.text2).lineLimit(1).truncationMode(.middle) }.foregroundStyle(T.text2) }
        // (a word that came from a canvas: the mark in front is for the oracle, a person sees the picture that was meant)
        let mark = SlateSays.read(m.text), meant = shots.isEmpty ? mark.flatMap { k in desk.files.slates.values.lazy.flatMap(\.things).first { $0.id == k.id && $0.isPicture } } : nil, to = mark == nil ? Transcript.scope(m.text) : nil, hand = Transcript.hand(m.text), friend: String? = if case .guest(let n) = hand.by { n } else { nil }, text = mark?.words ?? (to == nil && friend == nil ? m.text : hand.words)
        // (somebody else writes here, too: whose words these are)
        if let friend { HStack(spacing: 5) { Image(systemName: "person.fill").font(.system(size: 9.5, weight: .semibold)); Txt(friend, .small.weight(.semibold), T.text2).lineLimit(1) }.foregroundStyle(T.text2) }
        // (to whom a word went that several heard: that stands before it for the oracle, and over it for the person)
        if let to { HStack(spacing: 5) { Image(systemName: "megaphone.fill").font(.system(size: 9.5, weight: .semibold)); Txt(Desk.heard(by: to), .small, T.text2).lineLimit(1) }.foregroundStyle(T.text2) }
        if let t = meant, let sum = t.sum { let h: CGFloat = min(150, 190 / t.aspect); SlatePicture(sum, width: h * t.aspect, height: h, radius: 12, look: T.slate, find: desk.does("").picture) }
        if !text.isEmpty { Txt(text, .chat, T.text).fixedSize(horizontal: false, vertical: true).lineLimit(8).padding(.horizontal, 15).padding(.vertical, 9).background(Color(light: RGB.white.mixed(c, 0.20), dark: RGB("#1B1B1D").mixed(c, 0.30)), in: .rect(cornerRadius: 20, style: .continuous)).opacity(m.delivery == .sending ? 0.55 : 1).passes(text, from: s, isMine: true, desk) }
        if m.delivery == .sending { Txt(L("กำลังส่ง", "Sending"), .small, T.text3) }
      }.frame(maxWidth: .infinity, alignment: .trailing).padding(.leading, 40)
    }
  }
}

/// A hold on what was said (a right click on the Mac): take it along, or give it to somebody else
private extension View {
  func passes(_ words: String, from s: Session, isMine: Bool, _ desk: Desk) -> some View {
    contextMenu {
      if !isMine {
        let m = Mouth.shared, id = Watch.voiced(words)
        if m.reads == id { Button { m.stops() } label: { Label(L("หยุดอ่าน", "Stop reading"), systemImage: "speaker.slash") } } else { Button { m.says(words, id: id) { [reach = desk.reach] in try await reach.speak($0) } } label: { Label(L("อ่านให้ฟัง", "Read it aloud"), systemImage: "speaker.wave.2") } }
      }
      Button { Clip.copy(words) } label: { Label(L("คัดลอก", "Copy"), systemImage: "doc.on.doc") }
      Button { let who = desk.names[s.id] ?? s.soul; desk.passesOn(isMine ? words : L("ส่งต่อจาก \(who):", "Forwarded from \(who):") + "\n\n" + words) } label: { Label(L("ส่งต่อ…", "Forward…"), systemImage: "arrowshape.turn.up.right") }
    } preview: {
      // (an answer may be taller than the screen: its beginning says which one it is)
      Txt(String(words.prefix(420)), .chat, T.text).lineLimit(9).padding(16).frame(width: 340, alignment: .leading).background(T.float)
    }
  }
}

/// what it asks, as it stands on its screen: a click answers. Where several may be chosen they are ticked first
private struct Asking: View {
  let desk: Desk, w: Watch, q: WireMenu
  @State private var isWhole = false
  var body: some View {
    // (a command may have sixty lines. What one answers by stands at its end: why it asks, and the question itself)
    let all = q.question ?? [], cut = all.count > 14 ? all.count - 9 : 0
    VStack(alignment: .leading, spacing: 7) {
      if cut > 0 {
        Button { isWhole.toggle() } label: { HStack(spacing: 6) { Txt(isWhole ? L("ย่อ", "Show less") : L("อีก \(cut) บรรทัดอยู่ข้างบน", "\(cut) more lines above"), .small.weight(.semibold), T.text2); Image(systemName: isWhole ? "chevron.up" : "chevron.down").font(.system(size: 10, weight: .bold)).foregroundStyle(T.text2); Spacer(minLength: 0) }.frame(minHeight: Hand.hasTouch ? 44 : 26).contentShape(Rectangle()) }
          .buttonStyle(.plain).hand()
      }
      Txt(all.dropFirst(isWhole ? 0 : cut).joined(separator: "\n"), .chat.weight(.semibold), T.needsText).fixedSize(horizontal: false, vertical: true).padding(.bottom, 3)
      ForEach(q.options, id: \.n) { o in option(o) }
      if q.takesSeveral { Button { w.answerTicked(desk.reach) } label: { Text(w.answering == nil ? L("ส่งคำตอบ", "Send the answer") : L("กำลังส่ง", "Sending")) }.buttonStyle(Pill(kind: .primary, height: 40)).disabled(w.ticked.isEmpty || w.answering != nil).padding(.top, 4) }
    }.padding(13).frame(maxWidth: .infinity, alignment: .leading).background(T.ink(0.04), in: .rect(cornerRadius: 20, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(T.needs.opacity(0.45), lineWidth: 1))
  }
  private func option(_ o: WireAskOption) -> some View {
    let several = q.takesSeveral, on = several && w.ticked.contains(o.n)
    return Button {
      if several { if on { w.ticked.remove(o.n) } else { w.ticked.insert(o.n); if o.text == true { w.focus.call() } } } else if o.text == true { w.focus.call() } else { w.answer(o.n, nil, desk.reach) }
    } label: {
      HStack(alignment: .firstTextBaseline, spacing: 10) {
        ZStack {
          if w.answering == o.n { SpinArc(T.needs, width: 2, part: 0.7).frame(width: 16, height: 16) }
          else if several { Image(systemName: on ? "checkmark.square.fill" : "square").font(.system(size: 17)).foregroundStyle(on ? T.needs : T.text2) }
          else if o.text == true { Image(systemName: "pencil").font(.system(size: 13, weight: .semibold)).foregroundStyle(T.text2) }
          else { Txt("\(o.n)", .small.weight(.semibold), T.text2) }
        }.frame(width: 24, height: 24).background(T.ink(several ? 0 : 0.09), in: .circle)
        VStack(alignment: .leading, spacing: 1) { Txt(o.label, .chat, T.text).fixedSize(horizontal: false, vertical: true); if let sub = o.sub, !sub.isEmpty { Txt(sub, .small, T.text2).fixedSize(horizontal: false, vertical: true) } }
        Spacer(minLength: 0)
      }.padding(.horizontal, 10).padding(.vertical, 9).frame(minHeight: 44).background(T.ink(0.05), in: .rect(cornerRadius: 13, style: .continuous)).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().disabled(w.answering != nil).accessibilityAddTraits(on ? .isSelected : [])
  }
}

/// The pictures of a message, in boxes that are as large before they are here as after. None is fetched before it has been on the screen; a click shows it large
struct Shots: View {
  let files: [Attachment]
  static let large = CGSize(width: 220, height: 165)
  @State private var isSeen = false
  var body: some View {
    let n = files.count, one = n == 1 ? Self.large : n == 2 ? CGSize(width: 124, height: 110) : CGSize(width: 82, height: 82)
    VStack(alignment: .trailing, spacing: 6) {
      ForEach(Array(stride(from: 0, to: n, by: 3)), id: \.self) { i in
        HStack(spacing: 6) {
          ForEach(files[i..<min(i + 3, n)]) { f in
            if isSeen || f.local != nil { Picture(f, width: one.width, height: one.height, radius: 14) }
            else { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(T.ink(0.06)).frame(width: one.width, height: one.height) }
          }
        }
      }
    }.onScrollVisibilityChange(threshold: 0.01) { if $0 { isSeen = true } }
  }
}

/// a picture or a file that goes with the next message: how far it is, and a way to take it out again
struct BagView: View {
  let b: Watch.Bag, drop: () -> Void
  var body: some View {
    let side = Watch.Bag.side, waits = !b.isUp && b.trouble == nil
    Group {
      if b.file.isImage { ZStack { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(T.ink(0.08)); if b.local != nil { Picture(b.file, width: side, height: side, radius: 14).allowsHitTesting(false) } }.frame(width: side, height: side) } else {
        VStack(alignment: .leading, spacing: 4) { HStack(spacing: 5) { Image(systemName: b.isFilm ? "film" : "doc").font(.system(size: 14, weight: .medium)).foregroundStyle(T.text2); if let n = b.size { Txt(Say.size(Double(n)), .small, T.text2).lineLimit(1) } }; Txt(b.name, .small, T.text).lineLimit(2).truncationMode(.middle) }.padding(8).frame(width: 112, height: side, alignment: .topLeading).background(T.ink(0.08), in: .rect(cornerRadius: 14, style: .continuous))
      }
    }
    .overlay { if waits { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.black.opacity(0.35)); if let p = b.part { VStack(spacing: 4) { ZStack { Circle().stroke(.white.opacity(0.3), lineWidth: 2.5); Circle().trim(from: 0, to: max(0.02, p)).stroke(.white, style: .init(lineWidth: 2.5, lineCap: .round)).rotationEffect(.degrees(-90)) }.frame(width: 20, height: 20); Text("\(Int(p * 100)) %").font(.system(size: 11, weight: .semibold)).monospacedDigit().foregroundStyle(.white) } } else { SpinArc(.white, width: 2.2).frame(width: 20, height: 20) } } else if b.trouble != nil { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.black.opacity(0.5)); Image(systemName: "arrow.clockwise").font(.system(size: 17, weight: .bold)).foregroundStyle(.white) } }
    .contentShape(Rectangle()).onTapGesture { if b.trouble != nil { b.start() } }
    .accessibilityElement(children: .ignore).accessibilityLabel(b.trouble != nil ? L("\(b.name) ยังไปไม่ถึง แตะเพื่อลองอีกครั้ง", "\(b.name) did not get there. Try again") : waits ? L("กำลังอัปโหลด \(b.name)", "Uploading \(b.name)") : b.name).accessibilityAddTraits(b.trouble != nil ? .isButton : [])
    .overlay(alignment: .topTrailing) {
      Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.16)) { drop() } } label: { Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(T.onText).frame(width: 20, height: 20).background(T.text, in: .circle).padding(4).frame(width: 40, height: 40, alignment: .topTrailing).contentShape(Rectangle()) }
        .buttonStyle(.plain).hand().accessibilityLabel(L("เอาออก \(b.name)", "Remove \(b.name)"))
    }
  }
}

/// what became of a word to all its places: one line, and it goes by itself when it got everywhere
private struct EveryWay: View {
  let desk: Desk, w: Watch, h: Horn, spots: [Spot]
  var body: some View {
    let there = h.ways.values.count { $0 == .there }, bad = spots.filter { if case .failed = h.ways[$0.id] { true } else { false } }, left = spots.count - h.ways.count
    HStack(spacing: 7) {
      if h.isGoing { SpinArc(T.works, width: 1.5, part: 0.7).frame(width: 11, height: 11) } else { Image(systemName: bad.isEmpty ? "checkmark" : "exclamationmark.circle.fill").font(.system(size: 11.5, weight: .bold)).foregroundStyle(bad.isEmpty ? T.done : T.danger) }
      Txt(h.isGoing ? L("กำลังส่งให้ \(h.ways.count) ที่", "Telling \(h.ways.count) places") : bad.isEmpty ? L("ถึงแล้ว \(there) ที่", "\(there) places have it") + (left > 0 ? L(" · อีก \(left) ที่รอคำตอบจากคุณอยู่", " · \(left) wait for your answer") : "") : L("ไม่ถึง ", "Did not reach ") + bad.map { "\($0.what) · \($0.at)" }.joined(separator: ", "), .small.weight(.medium), bad.isEmpty ? T.text2 : T.danger).lineLimit(2)
      Spacer(minLength: 4)
      if !bad.isEmpty { Button(L("ดู", "See")) { desk.horn = h; w.every = nil }.buttonStyle(Pill(height: 30)) }
    }.padding(.horizontal, 6).transition(.opacity)
  }
}

/// writes back to whoever is looked at, with pictures and files. On an iPad the keyboard comes up with its microphone. All the rest of a chat is one click further, in Oracle One
private struct WriteBack: View {
  let desk: Desk, w: Watch, s: Session, name: String
  /// so many lines it grows to, then it scrolls
  var most: CGFloat = 6
  /// (of this field alone. Whoever goes to another chat stops speaking to this one)
  private var v: Voice { w.voice }
  var body: some View {
    @Bindable var w = w
    let size = Role.chat.size, line = ComposerField.line(size), isEmpty = w.draft.allSatisfy(\.isWhitespace) && w.bags.isEmpty, tall: CGFloat = 44, hit: CGFloat = desk.isPhone ? 44 : 34, low: CGFloat = desk.isPhone ? 0 : 5
    // (with all its places on the page one has to see which of them hears it)
    let spots = desk.spots(of: s).filter { !$0.session.isAsleep }, isMany = spots.count > 1, to = isMany ? spots.first { $0.id == s.id } : nil
    let isAll = desk.goesToAll(w, s), too = desk.seenToo(s, isAll ? spots : [])
    let hint = w.asks == nil ? too.flatMap { s.isAsleep ? nil : L("ถึง \(name) · \($0)", "To \(name). \($0)") } ?? to.map { L("ถึง \($0.what) ที่ \($0.at)", "To \($0.what) at \($0.at)") } ?? (s.isAsleep ? L("พิมพ์เพื่อปลุก หรือค้นโดยไม่ปลุก", "Write to wake it, or to search") : L("ถึง \(name)", "Message \(name)")) : w.asks?.options.contains { $0.text == true } == true ? L("ตอบด้วยคำของคุณเอง", "Answer in your own words") : L("แตะเลือกคำตอบด้านบน", "Choose an answer above")
    let apart = desk.goesApart(w, s), go = { desk.sends(w) }, speaks = v.step != .rests
    var keys: ComposerKeys { var k = ComposerKeys { go() }; k.escape = { desk.fold(w); return true }; Slash.into(&k, desk, [s.account], w.slash, $w.draft); return k }
    VStack(alignment: .leading, spacing: 8) {
      if let p = w.problem { HStack(alignment: .firstTextBaseline, spacing: 7) { Image(systemName: "exclamationmark.circle.fill").font(.system(size: 13)).foregroundStyle(T.danger); Txt(p, .small, T.danger).fixedSize(horizontal: false, vertical: true) }.padding(.horizontal, 6) }
      if let t = v.trouble { HStack(alignment: .firstTextBaseline, spacing: 7) { Image(systemName: "mic.slash").font(.system(size: 12.5)).foregroundStyle(T.text2); Txt(t, .small, T.text2).fixedSize(horizontal: false, vertical: true) }.padding(.horizontal, 6).task(id: t) { try? await Task.sleep(for: .seconds(6)); if !Task.isCancelled { v.trouble = nil } } }
      if let h = w.every { EveryWay(desk: desk, w: w, h: h, spots: spots) }
      Suggested(desk: desk, w: w, s: s, name: name)
      BoxOf(desk: desk, w: w, s: s, name: name)
      MindLine(desk: desk, w: w, s: s).padding(.vertical, -4)
      SlashList(desk: desk, accounts: [s.account], slash: w.slash, focus: w.focus, words: $w.draft)
      if !w.bags.isEmpty { ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(w.bags) { BagView(b: $0) { [b = $0] in w.drop(b) } } }.padding(.horizontal, 4).thinScrollers() }.scrollIndicators(.hidden).fixedSize(horizontal: false, vertical: true) }
      HStack(alignment: .bottom, spacing: 8) {
        HStack(alignment: .bottom, spacing: desk.isPhone ? 0 : 4) {
          if speaks {
            Button { v.drops() } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .semibold)).foregroundStyle(T.text2).frame(width: 34, height: 34).frame(width: hit, height: hit).contentShape(Circle()) }.buttonStyle(.plain).hand().padding(.bottom, low).help(L("ทิ้งที่พูด", "Throw it away")).accessibilityLabel(L("ทิ้งที่พูด", "Throw it away"))
            Listening(v: v)
          } else {
          FieldPlus(desk: desk, attach: { w.attach($0, desk.reach) }, fetch: { w.attach($0, nil, desk.reach, $1) }, done: { w.focus.take() }, sent: { w.showsSent = true }).padding(.bottom, low).disabled(w.asks != nil && !apart || isAll).opacity((w.asks == nil || apart) && !isAll ? 1 : 0.35)
          ComposerField(text: $w.draft, focus: w.focus, placeholder: apart ? L("ให้ทำอะไรใน worktree ใหม่", "What to do in a new worktree") : isAll ? L("ถึงทั้ง \(spots.count) ที่", "To all \(spots.count) places") + (too.map { L(" · ", ". ") + $0 } ?? "") : hint, size: size, color: T.text, hint: T.text3, maxHeight: line * most, keys: keys, onFiles: { w.attach($0, desk.reach) }).padding(.vertical, (tall - line) / 2)
          }
          if speaks {} else if !isEmpty, v.hasSpoken { FieldEar(desk: desk, v: v, hit: hit, isMore: true, says: says).padding(.bottom, low) } else if apart {
            Button { w.isApart = false; w.focus.take() } label: { Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(T.text2).frame(width: 34, height: 34).frame(width: hit, height: hit).contentShape(Circle()) }
              .buttonStyle(.plain).hand().padding(.bottom, low).help(L("ไม่แยก ส่งในแชทนี้", "Not apart: send it in this chat")).accessibilityLabel(L("ไม่แยก ส่งในแชทนี้", "Not apart: send it in this chat"))
          } else if isMany, w.asks == nil, !w.isScreen {
            Button { w.toChat(); w.turn(all: !w.isAll); w.focus.call() } label: { Image(systemName: isAll ? "xmark" : "megaphone").font(.system(size: isAll ? 12 : 14, weight: .semibold)).foregroundStyle(isAll ? T.worksText : T.text2).frame(width: 34, height: 34).frame(width: hit, height: hit).contentShape(Circle()) }
              .buttonStyle(.plain).hand().disabled(!w.bags.isEmpty).opacity(w.bags.isEmpty ? 1 : 0.35).padding(.bottom, low).help(isAll ? L("ส่งที่เดียว", "Send to one") : L("ส่งถึงทุกที่", "Send to all places")).accessibilityLabel(isAll ? L("ส่งที่เดียว", "Send to one place") : L("ส่งถึงทั้ง \(spots.count) ที่", "Send to all \(spots.count) places"))
          }
          if speaks || isEmpty && desk.hasEar { FieldEar(desk: desk, v: v, hit: hit, says: says).padding(.bottom, low) } else {
          Button { go() } label: { Image(systemName: apart ? "arrow.triangle.branch" : isAll ? "megaphone.fill" : "arrow.up").font(.system(size: isAll || apart ? 14 : 15, weight: .bold)).foregroundStyle(isEmpty ? T.text3 : T.onText).frame(width: 34, height: 34).background(isEmpty ? T.ink(0.1) : apart ? T.done : isAll ? T.works : T.text, in: .circle).frame(width: hit, height: hit).contentShape(Circle()) }
            .holdable().hand(!isEmpty).disabled(isEmpty).accessibilityLabel(apart ? L("เริ่มใน worktree ใหม่", "Begin it in a worktree of its own") : L("ส่ง", "Send")).modifier(SendMoons(desk: desk, w: w, s: s, isOn: !isEmpty && w.asks == nil && !apart, isMany: isMany && w.bags.isEmpty && !isAll)).padding(.bottom, low).help(L("ส่ง · กดค้างเพื่อเก็บไว้ก่อน", "Send. Hold it to keep the words for later"))
          }
        }.padding(.leading, low).padding(.trailing, low).frame(minHeight: tall).fixedSize(horizontal: false, vertical: true).background(T.ink(0.06), in: .rect(cornerRadius: tall / 2, style: .continuous)).overlay(PillRim(speaks ? T.danger : apart ? T.done : isAll ? T.works : T.ink(0.14), lineWidth: speaks || isAll || apart ? 1.5 : 1, corner: tall / 2))
      }
    }.padding(.horizontal, 12).padding(.vertical, 11).moves(.easeOut(duration: 0.18), w.bags.count)
      .onChange(of: s.id) { v.drops(); v.hasSpoken = false }.onChange(of: w.draft.isEmpty) { if w.draft.isEmpty { v.hasSpoken = false } }.onDisappear { v.drops() }
      .sensoryFeedback(.impact(weight: .medium), trigger: speaks)
      .sheet(isPresented: $w.showsSent) { SentPage(w: w, reach: desk.reach) }
      #if os(iOS)
      .modifier(FieldMoons(desk: desk, w: w, s: s))
      #endif
  }
  private func says(_ t: String) { w.draft = Voice.behind(w.draft, t) }
}

/// the microphone of a field, in the place of the arrow: with nothing written there is nothing to send. While it listens, the end of it. isMore: a little more, behind words that came by voice
struct FieldEar: View {
  let desk: Desk, v: Voice, hit: CGFloat
  var isMore = false
  let says: (String) -> Void
  var body: some View {
    if isMore {
      Button { v.begins(desk.reach, says) } label: { Image(systemName: "mic").font(.system(size: 15, weight: .medium)).foregroundStyle(T.text2).frame(width: 34, height: 34).frame(width: hit, height: hit).contentShape(Circle()) }.buttonStyle(.plain).hand().help(L("พูดต่อ", "Say more")).accessibilityLabel(L("พูดต่อ", "Say more"))
    } else {
      let on = v.step == .listens, words = on ? L("หยุด แล้วแปลงเป็นข้อความ", "Stop, and turn it into words") : L("พูดแทนการพิมพ์", "Speak instead of typing")
      Button { on ? v.ends(desk.reach, says) : v.begins(desk.reach, says) } label: {
        Image(systemName: on ? "stop.fill" : "mic.fill").font(.system(size: on ? 13 : 15, weight: .semibold)).foregroundStyle(on ? .white : T.text).frame(width: 34, height: 34).background(on ? T.danger : T.ink(0.1), in: .circle).frame(width: hit, height: hit).contentShape(Circle())
      }.buttonStyle(.plain).hand().disabled(v.step == .reads).opacity(v.step == .reads ? 0.4 : 1).help(words).accessibilityLabel(words)
    }
  }
}

/// a picture or a file: camera, photos and files on an iPad, a file on a Mac. Pasting one into the field, or dropping it on the card, does the same
struct FieldPlus: View {
  let desk: Desk, attach: ([URL]) -> Void, fetch: (String, @escaping @Sendable () async -> URL?) -> Void, done: () -> Void, sent: () -> Void
  var body: some View {
    let mark = Image(systemName: "plus").font(.system(size: 17, weight: .medium)).foregroundStyle(T.text).frame(width: desk.isPhone ? 44 : 34, height: desk.isPhone ? 44 : 34).contentShape(Circle())
    #if os(iOS)
    AttachMenu(add: fetch, done: done, sent: sent) { mark }.tint(T.text)
    #else
    let words = L("แนบรูปหรือไฟล์", "Attach a picture or a file")
    Menu {
      Button(L("เลือกไฟล์หรือรูป…", "Choose files or pictures…"), systemImage: "folder") { Mac.pickFiles { attach($0); done() } }
      Button(L("รูปและไฟล์ที่ส่งไปแล้ว…", "Sent before…"), systemImage: "clock.arrow.circlepath", action: sent)
    } label: { mark }.menuIndicator(.hidden).buttonStyle(.plain).hand().help(words).accessibilityLabel(words)
    #endif
  }
}

extension WireMenu { var takesSeveral: Bool { options.contains { $0.on != nil } } }

#if os(macOS)
/// (no keyboard comes up on a Mac: to put the cursor there and to want it there is the same)
extension ComposerFocus {
  func call() { take() }
  func drop() { NSApp.keyWindow?.makeFirstResponder(nil) }
}
#endif

/// Two taps on the picture of a card, or a double click: full screen, and the same again makes it small (Nat, 2 Jan 2027). Inside of the hold, and a button that lies on the picture has its own taps first
struct FillsByTwo: ViewModifier {
  let fills: () -> Void
  func body(content: Content) -> some View { content.onTapGesture(count: 2, perform: fills) }
}
