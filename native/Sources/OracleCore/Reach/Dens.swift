import Foundation

// A room that sleeps: who sat together in one space of herdr, and where. herdr forgets a space with its last pane. So everybody who goes to sleep takes the whole room along in its note, and
// woken together they sit as they sat.

/// who sat together, as `herdr pane layout` told it while the first of them was still there
public struct Den: Codable, Equatable, Sendable {
  public struct Seat: Codable, Equatable, Sendable { public var session: String; var x: Int, y: Int, width: Int, height: Int }
  /// the space as it was, "w26", and what it was called
  public var space: String, label: String
  public var seats: [Seat]

  /// how a space is split: one seat, or two parts beside each other or one under the other. share: of the first
  indirect enum Cut: Equatable {
    case seat(String), split(down: Bool, share: Double, Cut, Cut)
    struct Move: Equatable { let who: String, beside: String, down: Bool, share: Double }
    var first: String { switch self { case .seat(let s): s; case .split(_, _, let a, _): a.first } }
    var all: [String] { switch self { case .seat(let s): [s]; case .split(_, _, let a, let b): a.all + b.all } }
    /// without those who are not there
    func only(_ here: Set<String>) -> Cut? {
      switch self {
      case .seat(let s): return here.contains(s) ? self : nil
      case .split(let down, let share, let a, let b):
        guard let x = a.only(here) else { return b.only(here) }
        guard let y = b.only(here) else { return x }
        return .split(down: down, share: share, x, y)
      }
    }
    /// What has to be moved so that it is like this, one after the other. The first of all stays where it is
    var moves: [Move] {
      guard case .split(let down, let share, let a, let b) = self else { return [] }
      return [Move(who: b.first, beside: a.first, down: down, share: share)] + a.moves + b.moves
    }
  }
  /// Worked out from where everybody lay: a space comes out of splits, so there is always a line that goes through from one side to the other. Where there is none (it was measured while something
  /// moved) they stand in two columns
  var cut: Cut? { Self.cut(seats) ?? Self.columns(seats.map(\.session)) }
  private static func cut(_ all: [Seat]) -> Cut? {
    guard all.count > 1 else { return all.first.map { .seat($0.session) } }
    for down in [false, true] {
      func from(_ s: Seat) -> Int { down ? s.y : s.x }
      func to(_ s: Seat) -> Int { down ? s.y + s.height : s.x + s.width }
      let start = all.map(from).min()!, end = all.map(to).max()!
      for line in Set(all.map(to)).sorted() where line < end {
        let one = all.filter { to($0) <= line }, two = all.filter { from($0) >= line }
        guard one.count + two.count == all.count, let a = cut(one), let b = cut(two) else { continue }
        return .split(down: down, share: Double(line - start) / Double(max(1, end - start)), a, b)
      }
    }
    return nil
  }
  private static func columns(_ all: [String], down: Bool = false) -> Cut? {
    guard all.count > 1 else { return all.first.map { .seat($0) } }
    let half = (all.count + 1) / 2
    guard let a = columns(Array(all[..<half]), down: !down), let b = columns(Array(all[half...]), down: !down) else { return nil }
    return .split(down: down, share: Double(half) / Double(all.count), a, b)
  }
}

/// the room of one that sleeps, for a list. id: the space, as one that is awake there has it, too: "kim@studio/home w26"
public struct DenMark: Codable, Equatable, Sendable { public var id: String, name: String, seat: Int }

extension Scripts {
  /// They come into the tab of the first of them, one after the other, each beside the one it sat beside. A move ends nothing that runs in a pane, and nobody's focus moves
  static func sits(_ hsession: String, _ c: Den.Cut, _ panes: [String: String]) -> String {
    let all = c.all, at = Dictionary(all.enumerated().map { ($1, $0) }) { a, _ in a }
    let steps = c.moves.map { "go \(at[$0.who]!) \(at[$0.beside]!) \($0.down ? "down" : "right") \(String(format: "%.3f", min(0.95, max(0.05, $0.share))))" }.joined(separator: "\n")
    return path + #"""
    h() { herdr --session \#(hsession) "$@" </dev/null; }
    P=(\#(all.map { panes[$0] ?? "none" }.joined(separator: " ")))
    # (the answer names the pane first, under its new number, and then where it was)
    id() { printf '%s' "$1" | sed 's/"previous_pane_id".*//' | grep -oE '"pane_id":"[^"]+"' | tail -n 1 | cut -d'"' -f4; }
    tab() { h pane get "$1" | grep -oE '"tab_id":"[^"]+"' | head -n 1 | cut -d'"' -f4; }
    T=$(tab "${P[0]}"); [ -n "$T" ] || exit 5
    # (whoever else is in that tab stays there: they get one of their own)
    [ "$(h pane list | grep -oF "\"tab_id\":\"$T\"" | wc -l)" -gt 1 ] && { n=$(id "$(h pane move "${P[0]}" --new-tab --no-focus)"); [ -n "$n" ] && P[0]=$n; T=$(tab "${P[0]}"); }
    go() { n=$(id "$(h pane move "${P[$1]}" --tab "$T" --target-pane "${P[$2]}" --split "$3" --ratio "$4" --no-focus 2>/dev/null)"); [ -n "$n" ] && P[$1]=$n; }
    \#(steps)
    echo "@@SITS ${P[*]}"
    """# + "\n"
  }
}
extension Reading {
  /// "@@LAYOUT {…}": which pane lies where
  static func lies(_ head: [String]) -> [(pane: String, x: Int, y: Int, width: Int, height: Int)] {
    struct Told: Decodable { var result: R; struct R: Decodable { var layout: L }; struct L: Decodable { var panes: [P] }; struct P: Decodable { var pane_id: String; var rect: Box }; struct Box: Decodable { var x, y, width, height: Int } }
    guard let l = head.first(where: { $0.hasPrefix("@@LAYOUT ") }), let t = try? JSONDecoder().decode(Told.self, from: Data(l.dropFirst(9).utf8)) else { return [] }
    return t.result.layout.panes.map { ($0.pane_id, $0.rect.x, $0.rect.y, $0.rect.width, $0.rect.height) }
  }
}

extension Reach {
  /// With whom it sits in its space. Somebody of them may sleep already: then it is as that one wrote it down, when all were there
  func den(of b: Body, _ l: Reading.Peep) -> Den? {
    if let d = book.naps.values.lazy.filter({ $0.account == b.account && $0.hsession == b.hsession }).compactMap(\.den).first(where: { d in d.space == l.space && d.seats.contains { $0.session == b.session } }) { return d }
    let here = Dictionary(awake(b.account).filter { $0.hsession == b.hsession }.map { ($0.pane, $0.session) }) { a, _ in a }
    var seen: Set<String> = []
    let seats = l.lies.compactMap { p in here[p.pane].flatMap { seen.insert($0).inserted ? Den.Seat(session: $0, x: p.x, y: p.y, width: p.width, height: p.height) : nil } }
    return seats.count > 1 ? Den(space: l.space, label: l.label, seats: seats) : nil
  }
  /// Those of a room who sleep come up together, four at a time, and then they sit as they sat. Whoever of them is awake already sits down with them
  public func rouse(room ids: [String]) async throws -> [String: Woken] {
    let naps = ids.compactMap { book.naps[$0] }, den = naps.lazy.compactMap(\.den).first
    var out: [String: Woken] = [:], wrong: Error?
    let tells = ProcessInfo.processInfo.environment["OC_NEXT_TURN"] != nil
    if tells { print("TURN \(ids.count) ids, \(naps.count) notes, den \(den?.seats.count ?? 0)") }
    await inTurn(ids, most: 4) { s -> (String, Result<Woken, Error>) in
      if tells { print("TURN begins \(s.prefix(8))") }
      do { return (s, .success(try await self.rouse(s))) } catch { return (s, .failure(error)) }
    } each: { s, r in
      if tells { print("TURN through \(s.prefix(8)) \({ if case .failure(let e) = r { "\(e)" } else { "fine" } }())") }
      switch r { case .success(let w): out[s] = w; case .failure(let e): wrong = wrong ?? e }
      return true
    }
    if tells { print("TURN all: \(out.count) up, wrong: \(wrong.map { "\($0)" } ?? "nothing")") }
    if let den, let f = naps.first { await sits(den, f) }
    if out.isEmpty, let wrong { throw wrong }
    return out
  }
  private func sits(_ den: Den, _ f: Nap) async {
    await look(f.account)
    let mine = Set(den.seats.map(\.session)), panes = Dictionary(awake(f.account).filter { $0.hsession == f.hsession && mine.contains($0.session) && !$0.pane.isEmpty }.map { ($0.session, $0.pane) }) { a, _ in a }
    guard panes.count > 1, let c = den.cut?.only(Set(panes.keys)) else { return }
    _ = try? await shell.run(Scripts.sits(f.hsession, c, panes), in: f.account, wait: 40)
    await look(f.account)
  }
}
