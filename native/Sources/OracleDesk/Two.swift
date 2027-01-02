import OracleCore
import OracleKit
import SwiftUI
#if os(macOS)
import AppKit
#endif

// Two can be open at the same time, one at each side of the window, and never more. Whoever is pressed next takes the place of the one that was opened last; the other one stays
// until it is closed or drawn away. `corner` is the one that was opened last, or a card that is alone; `other` stands beside it.

extension Watch.Side { var across: Watch.Side { self == .left ? .right : .left } }

/// What of a window belongs to the cards. The page has the rest, and so has whatever stands at its foot and at its sides
struct Ground: Equatable {
  var left: CGFloat = 0, right: CGFloat = 0
  /// one card lies over the page: the window is too small for both
  var isOver = false
  /// two of them, and no room for a page between them: nothing of it is seen until one of them goes
  var isFull = false
  /// a card is in two hands (Tear.swift) and lies over what is left of the page
  var isTorn = false
  /// the button for the thumb, + Idea and the camera have room
  var hasFoot: Bool { !isOver && !isFull && !isTorn }
  var taken: CGFloat { left + right }
}

extension Desk {
  /// a window as wide as this has room for two of them, and the page wants so much between them
  static let twoFrom: CGFloat = 700, pageFrom: CGFloat = 360
  /// (0: it was not laid out yet)
  var fitsTwo: Bool { width == 0 || width >= Self.twoFrom }
  /// every one of them, open or a face
  var watches: [Watch] { kept + [other, corner].compactMap { $0 } }
  /// those that are open, the last one last
  var opened: [Watch] { [other, corner].compactMap { $0 }.filter(\.isBeside) }
  /// those that are seen: the megaphone stands in the place of the last one
  var cards: [Watch] { horn == nil ? laidFull.map { [$0] } ?? opened : [other].compactMap { $0 }.filter(\.isBeside) }
  /// (closed or made small it fills nothing any more)
  /// (in the app of one oracle its card is the window)
  var filled: Watch? { horn == nil ? opened.first { Solo.isOn || $0 === filling } : nil }
  /// (on glass the keys would come up and take half of what was just won: only who writes already keeps them)
  func fills(_ w: Watch) { filling = filled === w ? nil : w; if !Hand.hasTouch || w.focus.hasCursor { w.focus.call() } }
  var areTwo: Bool { cards.count + (horn == nil ? 0 : 1) == 2 }
  var hornEdge: Watch.Side { corner.isBeside ? corner.edge : side }
  /// Esc and the keys for its terminal are meant for this one: the one that has the cursor, else the last one
  var active: Watch? { cards.first { $0.focus.hasCursor } ?? (horn == nil ? cards.last : nil) }
  func looked(_ s: Session) -> Watch? { opened.first { $0.session?.id == s.id } }
  func looked(_ b: Busy) -> Watch? { opened.first { w in w.session.map { soul($0) == b.id || $0.id == b.first.id } ?? false } }

  /// there is a page beside two of them
  func hasPage(_ width: CGFloat) -> Bool { width - 2 * (Hand.bar + Hand.inset) >= Self.pageFrom }
  /// how far this one stands from its side of the window: of two that stand together the inner one has the other between
  func inner(_ edge: Watch.Side, _ ground: Ground) -> Watch.Side? { areTwo && !ground.isFull && joined == edge.across ? joined : nil }
  func ground(_ width: CGFloat) -> Ground {
    if laidFull != nil { return Ground(isFull: true) }
    var g = laid(width)
    g.isTorn = tear != nil
    return g
  }
  /// As it is when nothing fills the screen. The page keeps this place under a card that does: nobody sees it, and it is there at once when that card is torn away
  func under(_ width: CGFloat) -> Ground { pull != nil ? Ground() : laidFull == nil ? ground(width) : laid(width) }
  private func laid(_ width: CGFloat) -> Ground {
    let bar = Hand.bar + Hand.inset, open = horn == nil ? opened : [other].compactMap { $0 }.filter(\.isBeside)
    if open.count + (horn == nil ? 0 : 1) == 2 { return !hasPage(width) ? Ground(isFull: true) : joined == .left ? Ground(left: 2 * bar) : joined == .right ? Ground(right: 2 * bar) : Ground(left: bar, right: bar) }
    guard let edge = horn != nil ? hornEdge : open.first?.edge else { return Ground() }
    return width < Watch.roomy ? Ground(isOver: true) : edge == .left ? Ground(left: bar) : Ground(right: bar)
  }

  /// "Open beside": at the free side, and whoever is open stays. With two of them, or no room for two, it takes the place of the last one, as a press does
  func beside(_ s: Session) { if let w = looked(s), horn == nil || w !== corner { w.focus.call() } else { readMain(s, beside: true) } }
  /// Option is down while somebody is clicked: that one shall stand beside whoever is open
  nonisolated static var isAside: Bool {
    #if os(macOS)
    MainActor.assumeIsolated { NSApp.currentEvent?.modifierFlags.contains(.option) == true }
    #else
    false
    #endif
  }
  /// Somebody who is open is pressed again. Alone the card becomes a face; one of two is not opened twice, the cursor goes into its field
  func again(_ w: Watch, beside: Bool) { if beside || areTwo { w.focus.call() } else { fold(w) } }

  /// The card for this one. Whoever is open has it already; else it is a new one at the free side, or takes the place of the one that was opened last. Whoever had a face comes with it
  func card(for s: Session, beside: Bool) -> Watch {
    let who = soul(s)
    if let w = opened.first(where: { $0.session.map(soul) == who }) { return w }
    let its = watches.first { $0.session.map(soul) == who }
    (parted, waitingTwo) = (nil, [])
    if corner.isBeside, other == nil, fitsTwo, beside || corner.stays {
      let w = its ?? Watch(side)
      corner.stays = true
      (w.edge, w.slot, w.stays) = (corner.edge.across, 1 - corner.slot, false)
      (other, corner) = (corner, w)
    } else if its !== corner || its == nil {
      // (a face that is pressed comes at its own side, unless another card stands there)
      let edge = other != nil ? corner.edge : its?.side ?? (corner.isBeside ? corner.edge : side), slot = corner.slot
      if corner.session != nil, corner.isKept {
        if corner.stand == .open { corner.stand = corner.rest }
        kept.append(corner)
        corner = its ?? Watch(edge)
      } else if let its { corner.close(); corner = its }
      (corner.edge, corner.slot, corner.stays) = (edge, slot, false)
    } else { corner.edge = corner.side }
    kept.removeAll { $0 === corner }
    if !corner.isKept { corner.side = corner.edge }
    return corner
  }
  /// After one came, went to the other side or is gone: a card that is alone counts as the last one, and where it stands the next one will open
  func evens() {
    if let o = other, !o.isBeside { other = nil; if o.session != nil { kept.append(o) } }
    if let o = other, !corner.isBeside { if corner.session != nil { kept.append(corner) }; (corner, other) = (o, nil) }
    if other == nil, corner.isBeside, side != corner.edge { side = corner.edge }
    few()
  }
  /// one of them goes, and takes the cursor along: then it is wanted in the one that stays
  func goes(_ w: Watch, _ then: () -> Void) {
    let had = w.focus.hasCursor
    if had { w.focus.drop() }
    then()
    evens()
    if had, let rest = cards.last { rest.focus.take() }
  }
  /// The button in its head: to the other side, and whoever comes next leaves it there. Of two each goes to the side of the other. nil: the megaphone
  func shift(_ w: Watch?) {
    if w == nil, !corner.isBeside { side = side.across; return }
    for x in opened { x.edge = x.edge.across; if !x.isKept || x === w { x.side = x.edge } }
    w?.stays = true
    evens()
  }
  /// the cursor goes into the card at this side
  func cursor(_ to: Watch.Side) { if let h = horn, hornEdge == to { h.focus.call() } else { cards.first { $0.edge == to }?.focus.call() } }

  /// The window became too small for two: the one that was opened first waits as a face, and stands there again when there is room
  func widens() {
    if !fitsTwo, let o = other {
      let had = o.isKept
      fold(o)
      parted = (o, had)
    } else if fitsTwo, let (o, had) = parted {
      parted = nil
      guard corner.isBeside, other == nil, o.session != nil, o.stand != .open else { return }
      kept.removeAll { $0 === o }
      (o.edge, o.slot, o.stays) = (corner.edge.across, 1 - corner.slot, true)
      o.stand = .open
      if !had { (o.isKept, o.rest) = (false, .small) }
      other = o
    }
  }

  // ── from one start to the next, on this device alone ──
  struct Two: Codable { var spot: String, side: String }
  static func savedTwo() -> [Two] { UserDefaults.standard.data(forKey: "two").flatMap { try? JSONDecoder().decode([Two].self, from: $0) } ?? [] }
  /// the two that stand there now, or would if there were room; those that were not seen yet since the start stay remembered
  var two: [Two] {
    let now = parted.map { [$0.0, corner] } ?? (other == nil ? [] : opened)
    return now.count == 2 ? now.compactMap { w in w.session.map { Two(spot: $0.spot, side: w.edge.rawValue) } } : waitingTwo
  }
  /// Both come at once, when both have been seen; or the one that is there, when every computer has answered. Whoever has opened somebody meanwhile is not disturbed
  func comeTwo(_ all: [Session]) {
    guard waitingTwo.count == 2, width >= Self.twoFrom, !corner.isBeside, horn == nil, opener == nil else { return }
    let found = waitingTwo.compactMap { t in all.first { $0.spot == t.spot }.map { ($0, Watch.Side(rawValue: t.side) ?? .right) } }
    // (the computer of the other one may not even be known yet, when the first has answered: they are given some seconds)
    let since = triesTwo ?? .now
    triesTwo = since
    guard found.count == 2 || !found.isEmpty && since.timeIntervalSinceNow < -8 && !reach.board.accounts.contains(where: { $0.answer == .asking }) else { return }
    for (s, _) in found { read(s, beside: true) }
    for (s, edge) in found { if let w = looked(s) { w.edge = edge; if !w.isKept { w.side = edge } } }
    evens()
  }
}

/// the keys that go from one card to the other
struct TwoKeys: View {
  let desk: Desk
  var body: some View {
    if desk.areTwo {
      Button("") { desk.cursor(.left) }.keyboardShortcut(.leftArrow, modifiers: [.command, .option]).opacity(0).accessibilityHidden(true)
      Button("") { desk.cursor(.right) }.keyboardShortcut(.rightArrow, modifiers: [.command, .option]).opacity(0).accessibilityHidden(true)
    }
  }
}
