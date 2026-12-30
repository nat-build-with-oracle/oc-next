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
  /// somebody who stands at an edge already is held inside of a zone, and has to be taken out of it first, or on towards the edge
  @ObservationIgnored private var mayGo = false

  func begin(_ s: Session, alone: Bool, at p: CGPoint, goes: Bool) { (held, at, over, mayGo, self.goes) = (Held(session: s, alone: alone, from: p), p, nil, false, goes) }
  func ends() { if held != nil { (held, over, goes) = (nil, nil, false) } }
  /// on: a line of the menu under the finger; menu: where all of them are. true: the face goes along, and the menu has nothing more to do
  func moves(_ p: CGPoint, _ width: CGFloat, on: Bool = false, menu: CGRect? = nil) -> Bool {
    guard let h = held else { return false }
    let near = Zones.zone(p, width), first = Zones.zone(h.from, width), out = (first == .left ? h.from.x - p.x : p.x - h.from.x), room = first == .left ? h.from.x : width - h.from.x
    if near != first || first == nil || out > min(36, room / 2) { mayGo = mayGo || hypot(p.x - h.from.x, p.y - h.from.y) > 16 }
    let to = mayGo && !(on && !goes) ? near : nil
    if !goes, to != nil || (menu.map { !$0.union(CGRect(origin: h.from, size: .zero)).insetBy(dx: -30, dy: -30).contains(p) } ?? false) { goes = true }
    if goes { at = p }
    if over != to { over = to }
    return goes
  }
}

extension Desk {
  // ── a finger or a mouse has somebody ──
  func holds(_ s: Session, alone: Bool, at p: CGPoint, goes: Bool = false) { if fitsTwo { taking.begin(s, alone: alone, at: p, goes: goes) } }
  /// true: it is on its way to a side, and no longer to a line of the menu
  func takes(_ p: CGPoint) -> Bool {
    // (before the menu is all there nobody can want to go past it)
    let lines = Array(menu.spots.at.values), all = menu.isUp && !lines.isEmpty ? lines.dropFirst().reduce(lines[0]) { $0.union($1) } : nil
    let goes = taking.moves(p, width, on: menu.isOpen && menu.spots.under(p) != nil, menu: menu.isOpen ? all : nil)
    if goes, menu.isOpen { menu.close() }
    return goes
  }
  /// true: it was on its way, over a zone or not
  func letsGo() -> Bool {
    let was = taking.goes ? (taking.held, taking.over) : nil
    taking.ends()
    guard let (held, over) = was else { return false }
    if let held, let over { seek = nil; opens(held.session, at: over, alone: held.alone) }
    return true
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
  static let wide: CGFloat = Hand.hasTouch ? 112 : 96
  static func zone(_ p: CGPoint, _ width: CGFloat) -> Watch.Side? { p.x < wide ? .left : p.x > width - wide ? .right : nil }
  var body: some View {
    let t = desk.taking
    ZStack {
      // (one that would lie over the face that is held, or its name, waits until that is on its way)
      if let h = t.held { ForEach([Watch.Side.left, .right], id: \.self) { if t.goes || Self.zone(h.from, desk.width) != $0 { zone($0, t.over == $0) } } }
      if t.goes, let s = t.held?.session { Moving(face: desk.face(s), mood: Mood(s), taking: t).transition(.scale(scale: 0.6).combined(with: .opacity)) }
    }.frame(maxWidth: .infinity, maxHeight: .infinity).allowsHitTesting(false).accessibilityHidden(true)
      .moves(.easeOut(duration: 0.18), "\(t.held == nil) \(t.goes)").moves(.easeOut(duration: 0.14), t.over)
      .sensoryFeedback(.selection, trigger: t.over) { _, new in new != nil }
  }
  private func zone(_ side: Watch.Side, _ on: Bool) -> some View {
    let left = side == .left, shape = RoundedRectangle(cornerRadius: 28, style: .continuous), ink = on ? T.accentText : T.text
    return VStack(spacing: 9) {
      Image(systemName: left ? "sidebar.left" : "sidebar.right").font(.system(size: 22, weight: .medium))
      Text(left ? L("เปิดซ้าย", "Open left") : L("เปิดขวา", "Open right")).font(.system(size: 14, weight: .semibold)).multilineTextAlignment(.center)
    }.foregroundStyle(ink).frame(width: Self.wide - 12 + (on ? 14 : 0)).padding(.top, 72).frame(maxHeight: .infinity, alignment: .top)
      // (the words stand near its top: in the middle the face would lie over them)
      .background(T.accent.opacity(on ? 0.24 : 0), in: shape).background(T.bar.opacity(0.97), in: shape).overlay(shape.strokeBorder(on ? T.accent : T.ink(0.2), lineWidth: on ? 2 : 1)).shadow(color: .black.opacity(0.22), radius: 16, y: 5)
      .padding(.leading, left ? 8 : 0).padding(.trailing, left ? 0 : 8).padding(.top, Self.top).padding(.bottom, 10)
      .frame(maxWidth: .infinity, alignment: left ? .leading : .trailing)
      .transition(.offset(x: left ? -Self.wide : Self.wide).combined(with: .opacity))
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
