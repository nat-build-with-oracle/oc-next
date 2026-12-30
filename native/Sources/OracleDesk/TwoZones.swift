import OracleCore
import OracleKit
import SwiftUI

// Somebody is held, and two tall soft zones come up at the left and the right edge of the window. Taken there and let go they open at that side, and whoever is open at the other side
// stays. It is the same hold that brings out their menu (Holding.swift): the finger that goes to a line of it has that line, the finger that goes on takes the face along. A mouse
// that is pressed and drawn needs no hold. Let go anywhere else, nothing has happened.

@MainActor @Observable final class Taking {
  /// alone: one of its places was pressed by its own name, and that one opens
  struct Held { let session: Session, alone: Bool, from: CGPoint }
  private(set) var held: Held?
  /// the face goes along under the finger, and its menu is gone
  private(set) var goes = false
  /// where the finger is, and over which zone. (Only `Zones` asks: nothing else is drawn anew for it)
  private(set) var at = CGPoint.zero
  private(set) var over: Watch.Side?
  /// it is the zone beside whoever is open already: both will stand together
  private(set) var joins = false
  /// somebody who stands at an edge already is held inside of a zone, and has to be taken out of it first, or on towards the edge
  @ObservationIgnored private var mayGo = false

  func begin(_ s: Session, alone: Bool, at p: CGPoint, goes: Bool) { (held, at, over, joins, mayGo, self.goes) = (Held(session: s, alone: alone, from: p), p, nil, false, false, goes) }
  func ends() { if held != nil { (held, over, joins, goes) = (nil, nil, false, false) } }
  /// on: a line of the menu under the finger; menu: where all of them are. true: the face goes along, and the menu has nothing more to do
  func moves(_ p: CGPoint, _ width: CGFloat, on: Bool = false, menu: CGRect? = nil, beside: Zones.Beside? = nil) -> Bool {
    guard let h = held else { return false }
    let isBeside = beside?.at.contains(p.x) == true && beside?.at.contains(h.from.x) != true, near = isBeside ? beside?.side : Zones.zone(p, width), first = Zones.zone(h.from, width), out = (first == .left ? h.from.x - p.x : p.x - h.from.x), room = first == .left ? h.from.x : width - h.from.x
    if near != first || first == nil || out > min(36, room / 2) { mayGo = mayGo || hypot(p.x - h.from.x, p.y - h.from.y) > 16 }
    let to = mayGo && !(on && !goes) ? near : nil
    if !goes, to != nil || (menu.map { !$0.union(CGRect(origin: h.from, size: .zero)).insetBy(dx: -30, dy: -30).contains(p) } ?? false) { goes = true }
    if goes { at = p }
    if over != to { over = to }
    if joins != (isBeside && to != nil) { joins.toggle() }
    return goes
  }
}

extension Desk {
  // ── a finger or a mouse has somebody ──
  func holds(_ s: Session, alone: Bool, at p: CGPoint, goes: Bool = false) { if fitsTwo { taking.begin(s, alone: alone, at: p, goes: goes) } }
  /// true: it is on its way to a side, and no longer to a line of the menu
  func takes(_ p: CGPoint) -> Bool {
    // (before the menu is all there nobody can want to go past it)
    let goes = taking.moves(p, width, on: menu.isOpen && menu.under(p) != nil, menu: menu.isOpen ? menu.bounds : nil, beside: besides)
    if goes, menu.isOpen { menu.close() }
    return goes
  }
  /// true: it was on its way, over a zone or not
  func letsGo() -> Bool {
    let was = taking.goes ? (taking.held, taking.over, taking.joins) : nil
    taking.ends()
    guard let (held, over, joins) = was else { return false }
    if let held, let over { seek = nil; if joins { joined = over.across } else if joined == over.across { joined = nil }; opens(held.session, at: over, alone: held.alone) }
    return true
  }
  /// one is open, and there is room for a second one right beside it
  var besides: Zones.Beside? {
    guard cards.count == 1, horn == nil, hasPage(width), let edge = cards.first?.edge else { return nil }
    let bar = Hand.bar + Hand.inset, wide = Zones.wide + 8
    return Zones.Beside(side: edge.across, at: edge == .right ? (width - bar - wide)...(width - bar) : bar...(bar + wide))
  }
  /// It opens at this side. Whoever is open at the other one stays, and whoever was at this one goes to its edge as a face. Somebody who is open already comes over
  func opens(_ s: Session, at to: Watch.Side, alone: Bool = false) {
    horn = nil
    if let w = looked(s) {
      if w.edge != to { shift(w) }
      if !alone { w.focus.take(); return }
    } else if let there = opened.first(where: { $0.edge == to }) { tuck(there) }
    if alone { read(s, beside: true) } else { readAll(s, beside: true) }
    guard let w = looked(s) else { return }
    // (nobody else is open: it stands where it was put, and whoever comes next leaves it there)
    if w.edge != to { w.edge = to; if !w.isKept { w.side = to } }
    if other == nil { w.stays = true }
    evens()
  }
}

/// The two zones, and the face on its way to one of them
struct Zones: View {
  let desk: Desk
  /// side: which of the two the new one will be, the left or the right one; at: where the zone lies
  struct Beside { let side: Watch.Side, at: ClosedRange<CGFloat> }
  static let wide: CGFloat = Hand.hasTouch ? 112 : 96
  static func zone(_ p: CGPoint, _ width: CGFloat) -> Watch.Side? { p.x < wide ? .left : p.x > width - wide ? .right : nil }
  var body: some View {
    let t = desk.taking
    ZStack {
      // (one that would lie over the face that is held, or its name, waits until that is on its way)
      if let h = t.held { ForEach([Watch.Side.left, .right], id: \.self) { if t.goes || (Self.zone(h.from, desk.width) != $0 && isFree($0)) { zone($0, t.over == $0 && !t.joins) } }; if let b = desk.besides, !b.at.contains(h.from.x) || t.goes { zone(b.side, t.joins, beside: true) } }
      if t.goes, let s = t.held?.session { Moving(face: desk.face(s), mood: Mood(s), taking: t).transition(.scale(scale: 0.6).combined(with: .opacity)) }
    }.frame(maxWidth: .infinity, maxHeight: .infinity).allowsHitTesting(false).accessibilityHidden(true)
      .moves(.easeOut(duration: 0.18), "\(t.held == nil) \(t.goes)").moves(.easeOut(duration: 0.14), t.over).moves(.easeOut(duration: 0.14), t.joins)
      .sensoryFeedback(.selection, trigger: t.over) { _, new in new != nil }
  }
  /// no satellite and no name stands where its sign would be
  private func isFree(_ side: Watch.Side) -> Bool { desk.menu.ring.map { side == .left ? $0.box.minX > 44 : $0.box.maxX < desk.width - 44 } ?? true }
  /// As long as somebody is only held, their satellites are what counts: a small sign at the edge, as high as the finger, says that there is a way, and covers nothing. It grows once the
  /// face is on its way
  private func zone(_ to: Watch.Side, _ on: Bool, beside: Bool = false) -> some View {
    let goes = desk.taking.goes, side = beside ? to.across : to, left = side == .left, shape = RoundedRectangle(cornerRadius: 28, style: .continuous), ink = on ? T.accentText : T.text
    return VStack(spacing: 9) {
      Image(systemName: beside ? "rectangle.split.2x1" : left ? "sidebar.left" : "sidebar.right").font(.system(size: goes ? 22 : 14, weight: .medium))
      if goes { Text(beside ? L("เปิดชิดกัน", "Open beside") : left ? L("เปิดซ้าย", "Open left") : L("เปิดขวา", "Open right")).font(.system(size: 14, weight: .semibold)).multilineTextAlignment(.center) }
    }.foregroundStyle(ink).frame(width: goes ? Self.wide - 12 + (on ? 14 : 0) : 26).padding(.top, goes ? 72 : 0).frame(maxHeight: goes ? .infinity : 104, alignment: goes ? .top : .center)
      // (the words stand near its top: in the middle the face would lie over them)
      .background(T.accent.opacity(on ? 0.24 : 0), in: shape).background(T.bar.opacity(0.97), in: shape).overlay(shape.strokeBorder(on ? T.accent : T.ink(0.2), lineWidth: on ? 2 : 1)).shadow(color: .black.opacity(0.22), radius: 16, y: 5)
      .padding(left ? .leading : .trailing, 8 + (beside ? Hand.bar + Hand.inset : 0)).padding(.top, goes ? Self.top : max(Self.top, (desk.taking.held?.from.y ?? 0) - 52)).padding(.bottom, 10)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: left ? .topLeading : .topTrailing)
      .transition(beside ? .opacity : .offset(x: left ? -Self.wide : Self.wide).combined(with: .opacity))
  }
  /// (under the window's own buttons)
  private static var top: CGFloat {
    #if os(macOS)
    46
    #else
    10
    #endif
  }
  /// (a view of its own: of all there is only this one follows the finger)
  private struct Moving: View {
    let face: Face, mood: Mood, taking: Taking
    var body: some View {
      MenuFace(face: face, mood: mood, size: Hand.bubble).padding(5).background { Circle().fill(T.float).shadow(color: .black.opacity(0.4), radius: 24, y: 12) }
        .scaleEffect(taking.over == nil ? 1 : 1.08).position(taking.at)
    }
  }
}
