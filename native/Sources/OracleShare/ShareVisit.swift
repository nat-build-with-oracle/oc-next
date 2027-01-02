import Foundation
import Observation

/// A chat of somebody else's, seen from the friend's device: from the link to the last word. It asks nobody before the person has pressed, and has nothing to do with the computers that this app is connected to
@MainActor @Observable public final class ShareVisit: Identifiable {
  /// invited: the link was opened. door: with the six figures, as soon as the Mac has answered
  public enum Stand: Equatable, Sendable { case invited, door(String?), inside, over(Over) }
  /// used: the link opens nothing any more. stopped: whoever shared it has ended it. moved: they began a new chat. time: it was open as long as it may be. left: the friend went
  /// swapped: at the door the figures began anew twice, and nobody but somebody in between does that
  public enum Over: Equatable, Sendable { case used, stopped, moved, time, left, swapped }
  /// Why nobody answers. away: the app of the one who shares is not there, since then
  public enum Quiet: Equatable, Sendable { case noNet, away(Date), full }
  public nonisolated let id = UUID()
  public let link: ShareLink, friend: ShareFriend
  public private(set) var stand = Stand.invited
  public private(set) var quiet: Quiet?
  /// It is over because the Mac of the one who shares was not there for two hours: since then. Their app was ended, or that Mac was put away. nil: somebody ended it (stand says who)
  public private(set) var lost: Date?
  public var card: ShareCard? { link.card }
  @ObservationIgnored private let me = ShareLines.me()
  @ObservationIgnored private var door: ShareRelay?
  @ObservationIgnored private var line: ShareRelay?
  @ObservationIgnored private var direct: (any ShareStraight)?
  @ObservationIgnored private var tries = 0
  @ObservationIgnored private var isBehind = false
  @ObservationIgnored private var waits: Task<Void, Never>?
  @ObservationIgnored private var typed = Date.distantPast
  /// the Mac stands at the other end of the server's line
  @ObservationIgnored private var hasHost = false
  @ObservationIgnored private var isIn: Date?
  @ObservationIgnored private var beat: Task<Void, Never>?
  /// since when nobody has answered inside, whatever our own net did meanwhile
  @ObservationIgnored private var alone: Date?
  private static let patience = 2 * 3600.0
  public init(_ l: ShareLink) { link = l; friend = ShareFriend(l); friend.onAway = { [weak self] in self?.enters() } }

  /// The person wants to go in
  public func asks() { guard stand == .invited else { return }; stand = .door(nil); knocks() }

  // ── at the door ──
  private func knocks() {
    guard case .door = stand, door == nil, !isBehind else { return }
    let d = ShareRelay("/meet/\(link.room)", at: link.site, isHost: false, me: me)
    door = d
    d.told = { [weak self, weak d] t, _, peer in
      guard let self, let d else { return }
      // (the server answers: so there is internet. Who is missing is the other side)
      if t == "room", peer { quiet = nil }
      switch t {
      // (the room of one whose app is not there now: a knock is heard when they are back)
      case "room" where !peer: tries = 0; quiet = .away(sinceAway)
      case "room", "came": tries = 0; if let k = try? friend.knock() { d.send(k) }
      case "went": quiet = .away(.now)
      default: break
      }
    }
    d.hears = { [weak self, weak d] p in
      guard let self, let d else { return }
      quiet = nil
      if let r = friend.answered(p) { d.send(r) }
      switch friend.state {
      // (somebody between the two tried other figures: those on the screen are worth nothing any more)
      case .knocks: stand = .door(nil); if let k = try? friend.knock() { d.send(k) }
      case .code(let c): stand = .door(c)
      case .over: ends(.swapped)
      case .inside: door = nil; d.gone = nil; d.close(); (stand, isIn) = (.inside, .now); enters()
      }
    }
    d.gone = { [weak self] status in
      guard let self else { return }
      door = nil
      switch status {
      case 410: return ends(.used)
      // (nobody has this room any more, and its day is over)
      case 404 where card?.until.map { $0 < Date.now.timeIntervalSince1970 } == true: return ends(.used)
      case 404: quiet = .away(sinceAway)
      case 409: quiet = .full
      default: quiet = .noNet
      }
      again(most: 10) { $0.knocks() }
    }
    // (it stands in the room and says nothing: that Mac sleeps, and the server has not noticed yet. Or an answer was lost: so it is said again)
    Task { [weak self, weak d] in
      await ShareLines.sleep(4)
      while let self, let d, door === d, stand == .door(nil) { if quiet == nil { quiet = .away(.now) }; if let k = try? friend.knock() { d.send(k) }; await ShareLines.sleep(15) }
    }
  }
  private var sinceAway: Date { if case .away(let d) = quiet { d } else { .now } }

  // ── inside ──
  /// In over the server, with what the friend got at the door. When nobody speaks any more, again: after half a second, one, two and so on, until the server says that it is over
  private func enters() {
    guard stand == .inside, !isBehind, friend.isAway, let room = friend.room else { return }
    // (the line between the two broke before the server's was let go)
    if let l = line { if hasHost { says(l) }; return }
    let l = ShareRelay("/line/\(room)", at: link.site, isHost: false, me: me)
    (line, hasHost) = (l, false)
    l.told = { [weak self, weak l] t, _, peer in
      guard let self, let l else { return }
      if t == "room" || t == "came" { (tries, hasHost) = (0, peer); if peer { says(l) } else { away() } }
      if t == "went" { hasHost = false; if !friend.isDirect { away(); friend.broke(l) } }
    }
    l.hears = { [weak self, weak l] p in
      guard let self, let l else { return }
      friend.heard(p, on: l); if !friend.isAway { (quiet, alone) = (nil, nil) }; looks()
      // (something that nobody can open: that line is closed, and another one takes its place)
      if l.isGone, line === l { line = nil; again(most: 30) { $0.enters() } }
    }
    l.gone = { [weak self, weak l] status in
      guard let self else { return }
      line = nil
      guard stand == .inside else { return }
      if status == 410 { friend.isOver(); return ends(.stopped) }
      // (nobody has this room: the Mac is not back yet, or the longest time that a chat may be open has passed)
      if status == 404, let isIn, isIn.timeIntervalSinceNow < -13 * 3600 * ShareLines.pace { friend.isOver(); return ends(.time) }
      if friend.isAway { if status == 404 || status == 409 { away() } else { quiet = .noNet }; guard stand == .inside else { return }; again(most: 30) { $0.enters() } } else if !friend.isDirect { quiet = .noNet; if let l { friend.broke(l) } }
    }
    friend.onIce = { [weak self] k, theirs in self?.goesStraight(k, theirs) }
    beats()
  }
  /// Nobody is there: it says since when, and after two hours it does not wait any longer
  private func away() {
    guard stand == .inside else { return }
    let since = alone ?? .now; alone = since
    guard since.timeIntervalSinceNow < -Self.patience * ShareLines.pace else { quiet = .away(since); return }
    lost = since; friend.isOver(); ends(.stopped)
  }
  /// Neither a socket nor WebRTC tells that the other one sleeps, or that this device did. So it is asked, twice a minute; and without an answer the server is tried. (Also while the Mac speaks on and on: it hears of us by this alone)
  private func beats() {
    guard beat == nil else { return }
    beat = Task { [weak self] in
      while !Task.isCancelled {
        await ShareLines.sleep(30)
        guard let self, !Task.isCancelled else { return }
        if friend.isAway, alone != nil, line == nil || !hasHost, quiet != .noNet { away() }
        guard !friend.isAway else { continue }
        let asked = Date.now; friend.asksAgain(); await ShareLines.sleep(10)
        if !Task.isCancelled, friend.heardAt < asked, !friend.isAway { away(); friend.givesUp() }
      }
    }
  }
  /// The entry; and when nothing comes back, that Mac sleeps and the server has not noticed yet
  private func says(_ l: ShareRelay) {
    try? friend.enters(l)
    Task { [weak self, weak l] in
      await ShareLines.sleep(4)
      while let self, let l, line === l, hasHost, friend.isAway, stand == .inside { away(); try? friend.enters(l); await ShareLines.sleep(15) }
    }
  }
  private func goesStraight(_ k: Int, _ theirs: String) {
    direct?.close(); direct = nil
    guard let d = ShareLines.straight?() else { return }
    direct = d
    d.hears = { [weak self, weak d] p in guard let self, let d else { return }; friend.heard(p, on: d); looks() }
    d.gone = { [weak self, weak d] in guard let self, let d else { return }; if direct === d { direct = nil }; friend.broke(d) }
    d.opens = { [weak self, weak d] in
      guard let self, let d else { return }
      friend.opened(d, try: k); (quiet, alone) = (nil, nil)
      // (then the server is let go: one line less that a phone has to keep awake)
      Task { [weak self] in try? await Task.sleep(for: .milliseconds(400)); guard let self, friend.isDirect, let l = line else { return }; line = nil; l.gone = nil; l.close() }
    }
    Task { [weak self, weak d] in if let mine = await d?.answer(ShareLines.stun, theirs) { self?.friend.ice(k, mine) } else { d?.close() } }
  }
  private func looks() { if case .over(let why) = friend.state { ends(why == "left" ? .left : why == "moved" ? .moved : why == "time" ? .time : .stopped) } }
  private func again(most: Double, _ go: @escaping (ShareVisit) -> Void) {
    tries += 1
    let s = min(most, 0.5 * pow(2, Double(min(tries, 7))))
    waits?.cancel(); waits = Task { [weak self] in await ShareLines.sleep(s); if let self, !Task.isCancelled { go(self) } }
  }
  private func ends(_ why: Over) { cuts(); quiet = nil; stand = .over(why) }
  private func cuts() {
    waits?.cancel(); beat?.cancel(); beat = nil
    for l in [door, line] { l?.gone = nil; l?.close() }
    if let l = line { friend.broke(l) }
    if let d = direct { d.gone = nil; d.close(); friend.broke(d) }
    (door, line, direct) = (nil, nil, nil)
  }

  // ── the person ──
  /// false: nobody hears it now
  public func suggests(_ words: String) -> Bool { friend.suggest(words) }
  public func types() { if friend.suggests, typed.timeIntervalSinceNow < -3 { typed = .now; friend.types() } }
  public func leaves() { friend.leaves(); Task { try? await Task.sleep(for: .milliseconds(200)); cuts() }; quiet = nil; stand = .over(.left) }
  /// The app goes behind others, and iOS stops it in a moment; and it is back
  public func goesBehind() { guard !isBehind else { return }; friend.isFront = false; isBehind = true; cuts() }
  public func comesBack() { guard isBehind else { return }; isBehind = false; friend.isFront = true; (tries, quiet, alone) = (0, nil, nil); knocks(); enters() }
}
