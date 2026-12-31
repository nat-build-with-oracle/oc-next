import Foundation
import Observation
import OracleShare

/// The chats that this Mac has open to friends, each to one: the one place that knows both sides. OracleShare speaks with the friend and can ask for nothing; Reach reads and writes here, and has
/// never heard of a friend. While nothing is shared nothing runs
@MainActor @Observable public final class ShareKeeper: Sharing {
  public private(set) var shares: [ShareNow] = []
  @ObservationIgnored private let reach: Reach
  @ObservationIgnored private var all: [One] = []
  @ObservationIgnored private var clock: Task<Void, Never>?
  @ObservationIgnored private var awake: NSObjectProtocol?
  public init(_ r: Reach) {
    reach = r
    // The app is closed: every share ends there, too, and not only here. (A moment for the word to get out: after this the process is gone)
    NotificationCenter.default.addObserver(forName: Notification.Name("NSApplicationWillTerminateNotification"), object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { if let self, self.isOn { self.stopsAll(); RunLoop.main.run(until: .now + 0.4) } } }
  }
  /// a chat is open to somebody: this app goes on looking at it, also when its window is not seen
  var isTicking: Bool { clock != nil || awake != nil }
  public var isOn: Bool { shares.contains { $0.stand != .over } }

  @MainActor private final class One {
    let chat: String, friend: String, scrub: ShareScrub, reach: Reach
    var hosting: ShareHosting!, tail = ShareTail(), etag: String?, last: [WireMessage] = []
    var mood = ShareMood.free, mark = "", looked = Date.distantPast, missing = 0, calm = ShareCalm()
    /// one look at a time; and how large the transcript was when it was read last
    var isLooking = false, size = 0.0
    /// it begins (again) with the next words, as soon as the chat rests. since: the pause before it
    var opens = false, rested: Date?
    var going: [String: Date] = [:], troubles: [String: String] = [:], free: Date?, ended: Date?
    /// the friend was in, and since when they are away
    var wasIn = false, left: Date?
    init(_ a: ShareAsk, _ r: Reach) {
      (chat, friend, reach) = (a.chat, ShareWords.name(a.friend), r)
      let b = r.board.accounts
      scrub = ShareScrub(names: b.flatMap { [$0.user, $0.host, $0.account.target] }, known: [a.friend, a.host, a.title])
    }
    var body: Body? { reach.told().herd.all[chat].flatMap { $0.pane.isEmpty && $0.slept == nil ? nil : $0 } }
    /// the transcript as it is now. nil: it could not be read, which says nothing
    func reads() async -> [WireMessage]? {
      size = body?.size ?? size
      guard let r = try? await reach.read(chat, etag: etag, bytes: Reach.usual) else { return etag == nil ? nil : last }
      (etag, last) = (r.etag, r.messages)
      return last
    }
    /// What is new goes to the tail. false: the place is not there any more. (Only the end of a transcript is read, and a few pictures fill it: before anybody says that, it is looked for further up)
    func takes(_ all: [WireMessage]) async -> Bool {
      if tail.takes(all) { return true }
      guard let r = try? await reach.read(chat, etag: nil, bytes: Reach.usual * 15) else { return false }
      return tail.takes(r.messages)
    }
    /// What the friend may see. nil: the place where it began is not there any more
    func page() async -> (rows: [(id: String, row: ShareRow)], mood: ShareMood)? {
      if !opens, let all = await reads(), await !takes(all) { return nil }
      return (tail.rows(scrub), mood)
    }
  }
  private static func mood(_ b: Body) -> ShareMood { b.slept != nil ? .asleep : b.status == "working" ? .works : b.status == "blocked" ? .asks : b.status == "done" ? .done : .free }

  // ── the beginning ──
  public func start(of chat: String) async throws -> ShareStart {
    guard let r = try await reach.read(chat, etag: nil, bytes: Reach.usual), let i = r.messages.lastIndex(where: ShareTail.isSaid), let id = r.messages[i].uuid, let m = Transcript.messages([r.messages[i]]).first else { return ShareStart(at: nil, text: "", more: 0) }
    // (counted as the friend gets them: what other oracles write there, and the answers to them, never go out)
    var t = ShareTail(); _ = t.begins(at: id, in: r.messages)
    let more = max(0, t.rows(ShareScrub()).count { $0.row.by != .other && !$0.row.text.isEmpty } - 1)
    return ShareStart(at: id, text: String(Transcript.hand(m.text).words.prefix(300)), more: more)
  }
  public func share(_ a: ShareAsk) async throws -> ShareNow {
    guard all.count(where: { $0.ended == nil }) < 4 else { throw PurrError.manyShares }
    let o = One(a, reach)
    guard let b = o.body, b.agent == "claude" else { throw PurrError.noShare }
    guard ShareLines.mine != nil else { throw PurrError.oddServer }
    guard let wire = await o.reads() else { throw PurrError.noConnection }
    if let at = a.at { guard o.tail.begins(at: at, in: wire) else { throw PurrError.noShare } } else { o.opens = true }
    let host = ShareHost(chat: ShareWords.short(a.title), letters: a.letters, colour: a.colour, host: ShareWords.name(a.host), friend: a.friend, suggests: a.suggests, world: .init(page: { [weak o] in await o?.page() }))
    o.hosting = ShareHosting(host)
    all.append(o)
    ticks()
    tells()
    return told(o)
  }

  // ── while it is open ──
  private func ticks() {
    guard clock == nil else { return }
    // (macOS must not put the app to rest, although its window may lie behind others)
    awake = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "a chat is shared")
    clock = Task { [weak self] in
      // (only while one is open: one that has ended stands there without a clock, and this app may rest)
      while let self, all.contains(where: { $0.ended == nil }) {
        // (each by itself: a computer that does not answer holds nobody else up, and no Stop)
        for o in all where !o.isLooking { o.isLooking = true; Task { await looks(o); o.isLooking = false; tells() } }
        tells()
        try? await Task.sleep(for: .milliseconds(500))
      }
      guard let self else { return }
      if let a = awake { ProcessInfo.processInfo.endActivity(a) }
      (awake, clock) = (nil, nil)
      tells()
      if all.contains(where: { $0.ended == nil }) { ticks() }
    }
  }
  /// It is over. (What the person has ended themselves needs no news of it for long)
  private func ends(_ o: One) {
    guard o.ended == nil, case .over(let why) = o.hosting.host.state else { return }
    (o.ended, o.free) = (.now, nil)
    Task { [weak self] in try? await Task.sleep(for: .seconds(why == "stopped" ? 20 : 3600)); guard let self else { return }; all.removeAll { $0 === o }; tells() }
  }
  private func looks(_ o: One) async {
    let h = o.hosting.host
    h.tick()
    if case .over(let why) = h.state {
      if o.ended == nil { o.hosting.stop(why); ends(o) }
      return
    }
    if h.state == .rests, o.rested == nil { o.rested = .now; o.tail.rests(in: o.last) }
    // (one look in which it is missing says nothing)
    guard let b = o.body else { o.missing += 1; if o.missing > 12 { o.hosting.stop("moved") }; return }
    (o.missing, o.mood) = (0, Self.mood(b))
    if o.opens, h.state != .rests, let wire = await o.reads(), o.calm.rests(o.mood, tag: o.etag, now: .now) {
      o.tail.begins(after: wire, gap: o.rested.map { (max(1, Int(-$0.timeIntervalSinceNow / 60)), Date.now.timeIntervalSince1970 * 1000) })
      // (looked at in this same round: else the line that something is missing would wait for the next words, or half a minute)
      (o.opens, o.rested, o.mark) = (false, nil, "")
    }
    // (an hour of trust ends early, too: while it rests, and when the friend's line has been gone for a minute)
    if let f = o.free, f < .now || h.state == .rests || !h.isThere && (o.left.map { $0.timeIntervalSinceNow < -60 } ?? !o.wasIn) { o.free = nil; h.isFree = false }
    if o.free != nil { for s in h.suggestions where o.going[s.id] == nil && o.troubles[s.id] == nil { try? await sends(s.id, o) } }
    for (id, at) in o.going where at.timeIntervalSinceNow < -60 { h.went(id); o.going[id] = nil }
    // (what the person has sent of the friend's is looked for in the chat also when the friend has gone meanwhile: until it is found, it stands there as on its way)
    guard h.isThere || !o.going.isEmpty else {
      // (they are away, and the oracle writes on: read now and then, so that the place stays within what is read)
      if h.state == .shared, !o.opens, b.size - o.size > 1_000_000 { _ = await o.page() }
      return
    }
    // At rest it is read when it has grown; while the oracle works, every two seconds
    let mark = "\(b.size) \(b.changed) \(b.status) \(b.slept ?? 0)"
    guard mark != o.mark || o.looked.timeIntervalSinceNow < (o.mood == .works || !o.going.isEmpty ? -2 : -30) else { return }
    (o.mark, o.looked) = (mark, .now)
    await h.look()
    o.going = o.going.filter { id, _ in h.suggestions.contains { $0.id == id } }
  }
  private func told(_ o: One) -> ShareNow {
    let h = o.hosting.host
    var n = ShareNow(id: o.hosting.id, chat: o.chat, friend: h.friend, link: h.link.address, stand: .waits)
    switch h.state {
    case .waits: n.stand = h.waiting > 0 ? .knocks : .waits
    case .shared: n.stand = h.isThere ? .here : .away
    case .rests: n.stand = .rests
    case .over(let why): (n.stand, n.why) = (.over, why)
    }
    n.isDirect = h.isDirect ? true : nil; n.isCutOff = o.hosting.isCutOff ? true : nil
    n.types = h.typed.map { $0.timeIntervalSinceNow > -5 } == true ? true : nil
    n.came = h.cameByLink > 1 ? h.cameByLink : nil
    n.since = h.began?.timeIntervalSince1970; n.until = h.state == .waits ? h.link.card?.until : nil
    n.opens = o.opens && (n.stand == .here || n.stand == .away) ? true : nil
    if h.isThere { (o.wasIn, o.left) = (true, nil) } else if o.wasIn, o.left == nil { o.left = .now }
    n.left = n.stand == .away ? o.left?.timeIntervalSince1970 : nil; n.rested = n.stand == .rests ? o.rested?.timeIntervalSince1970 : nil
    n.eyes = n.stand == .over || o.tail.eyes.isEmpty ? nil : o.tail.eyes
    n.suggests = h.suggests; n.free = o.free?.timeIntervalSince1970
    n.words = h.suggestions.map { s in ShareNow.Words(id: s.id, text: s.text, at: s.at.timeIntervalSince1970, isGoing: o.going[s.id] == nil ? nil : true, trouble: o.troubles[s.id]) }
    n.seen = h.shown
    return n
  }
  private func tells() { let now = all.map(told); if now != shares { shares = now } }

  // ── what the person does ──
  public func does(_ d: ShareDeed) async throws {
    guard let o = all.first(where: { $0.hosting.id == d.id }) else { throw PurrError.noShare }
    let h = o.hosting.host
    defer { tells() }
    h.sees()
    switch d.what {
    case .types: guard await o.hosting.types(d.said ?? "") else { throw PurrError.noFigures }
    case .sends: o.troubles[d.said ?? ""] = nil; try await sends(d.said ?? "", o)
    case .drops: h.drops(d.said ?? ""); o.troubles[d.said ?? ""] = nil
    case .rests: h.pause(); (o.free, h.isFree) = (nil, false); o.rested = .now; o.tail.rests(in: o.last)
    case .goesOn: o.opens = true; o.calm = ShareCalm(); h.goesOn()
    case .frees: o.free = d.said.flatMap(Double.init).flatMap { $0 > 0 ? Date.now + min($0, 3600) : nil }; h.isFree = o.free != nil
    case .stops: o.hosting.stop(); ends(o)
    case .forgets: if case .over = h.state { all.removeAll { $0 === o } }
    case .sees: break
    }
  }
  /// A friend's words go to the oracle: with their name, by the person's press, or because the person has said so for a while
  private func sends(_ id: String, _ o: One) async throws {
    guard let s = o.hosting.host.suggestions.first(where: { $0.id == id }), o.going[id] == nil, let t = ShareWords.marked(s.text, by: o.friend) else { return }
    // (a word to one that sleeps would wake it, and a question waits for the person alone)
    guard let b = o.body, b.slept == nil else { throw PurrError(status: 409, message: PurrError.sleepsNow) }
    guard b.status != "blocked" else { throw PurrError(status: 409, message: PurrError.asks) }
    o.going[id] = .now; tells()
    do { try await reach.type(t, into: o.chat) } catch { o.going[id] = nil; o.troubles[id] = (error as? PurrError)?.message ?? error.localizedDescription; throw error }
  }
  /// (for the checks: as if another session went on in that pane)
  func ends(as why: String, _ id: String) { if let o = all.first(where: { $0.hosting.id == id }) { o.hosting.stop(why); ends(o); tells() } }
  /// everything ends: the app is closed
  public func stopsAll() { for o in all { o.hosting.stop(); ends(o) }; tells() }
}
extension PurrError { public static let sleepsNow = "it sleeps" }
