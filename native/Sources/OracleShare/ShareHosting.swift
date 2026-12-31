import Foundation
import Observation

/// The door and the lines of one shared chat, on the Mac of whoever shares it: it opens them, mends them when they break, and hands what comes to ShareHost, which knows what may be said
@MainActor @Observable public final class ShareHosting: Identifiable {
  public nonisolated let id = UUID().uuidString.lowercased()
  public let host: ShareHost
  /// this Mac does not reach the server now: nobody new can come, and nobody can come back
  public private(set) var isCutOff = false
  @ObservationIgnored private let me = ShareLines.me()
  @ObservationIgnored private var door: ShareRelay?
  @ObservationIgnored private var line: ShareRelay?
  @ObservationIgnored private var direct: (any ShareStraight)?
  @ObservationIgnored private var isRoomThere = false
  @ObservationIgnored private var tries = 0
  @ObservationIgnored private var hit: (seat: Int?, word: Data)?
  public init(_ h: ShareHost) { host = h; opensDoor() }

  // ── the door ──
  private func opensDoor() {
    guard door == nil, host.state == .waits || hit != nil else { return }
    let d = ShareRelay("/meet/\(host.link.room)", at: host.link.site, isHost: true, me: me)
    door = d
    d.hears = { [weak self, weak d] p in guard let self, let seat = p.first, let r = host.knock(Data(p.dropFirst()), seat: Int(seat)) else { return }; d?.send(Data([seat]) + r) }
    d.told = { [weak self] t, n in guard let self else { return }; if t == "room" { (isCutOff, tries) = (false, 0) } else if t == "went" { host.leaves(seat: n) } }
    d.gone = { [weak self] status in
      guard let self else { return }
      door = nil; host.leavesAll()
      // (its time is over at the server, too)
      if status == 410 || status == 403 { if host.state == .waits { host.stop(status == 403 ? "key" : "late") }; return }
      isCutOff = true; again { $0.opensDoor() }
    }
  }
  private func closesDoor() { hit = nil; guard let d = door else { return }; door = nil; d.gone = nil; d.endsRoom = true; d.close() }
  /// The figures that the friend reads out. false: nobody at the door has them
  public func types(_ code: String) async -> Bool {
    guard let h = host.types(code) else { return false }
    hit = h
    // (first the room, then the word that opens it: only a host opens a room)
    opensLine()
    for _ in 0..<100 where !isRoomThere { try? await Task.sleep(for: .milliseconds(50)) }
    if let s = h.seat { door?.send(Data([UInt8(s)]) + h.word) }
    return true
  }

  // ── the line ──
  private func opensLine() {
    guard line == nil, let room = host.room else { return }
    let l = ShareRelay("/line/\(room)", at: host.link.site, isHost: true, me: me)
    line = l; l.endsRoom = true
    // (whoever comes in begins with an entry, and everything after it is under its seal)
    var isNew = true
    l.told = { [weak self] t, _ in guard let self else { return }; if t == "room" { (isRoomThere, isCutOff, tries) = (true, false, 0) }; if t == "came" || t == "went" { isNew = true } }
    l.hears = { [weak self, weak l] p in
      guard let self, let l else { return }
      guard isNew else { return host.heard(p, on: l) }
      isNew = false
      if host.enters(p, on: l) { closesDoor(); goesStraight() }
    }
    l.gone = { [weak self, weak l] status in
      guard let self else { return }
      if let l { host.broke(l) }
      (line, isRoomThere) = (nil, false)
      if status == 410 { return host.stop("time") }
      isCutOff = !host.isDirect; again { $0.opensLine() }
    }
  }
  /// After every entry over the server a line straight to the other device is tried. Until it is there, and where there can be none, the words go over the server, sealed
  private func goesStraight() {
    direct?.close()
    guard let d = ShareLines.straight?() else { direct = nil; return }
    let k = host.nextTry()
    direct = d
    d.hears = { [weak self, weak d] p in if let d { self?.host.heard(p, on: d) } }
    d.gone = { [weak self, weak d] in guard let self, let d else { return }; host.broke(d); if direct === d { direct = nil } }
    d.opens = { [weak self, weak d] in if let d { self?.host.opened(d, try: k) } }
    host.onIce = { [weak d] n, theirs in if n == k { Task { await d?.accept(theirs) } } }
    Task { [weak self, weak d] in
      guard let mine = await d?.offer(ShareLines.stun) else { d?.close(); return }
      for _ in 0..<50 { if self?.host.ice(k, mine) != false { break }; try? await Task.sleep(for: .milliseconds(100)) }
    }
  }
  private func again(_ go: @escaping (ShareHosting) -> Void) {
    tries += 1
    let s = min(30, 0.5 * pow(2, Double(min(tries, 7))))
    Task { [weak self] in try? await Task.sleep(for: .seconds(s)); guard let self else { return }; if case .over = host.state { return }; go(self) }
  }
  /// From this moment on nobody hears anything any more
  public func stop(_ why: String = "stopped") {
    host.stop(why)
    if let d = door { door = nil; d.gone = nil; d.endsRoom = true; d.close() }
    if let l = line { line = nil; l.gone = nil; l.close() }
    direct?.close(); direct = nil
  }
}
