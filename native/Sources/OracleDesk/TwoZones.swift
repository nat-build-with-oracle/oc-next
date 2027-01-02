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
  // ── a pin that is taken off ──
  /// how large the window is (Zones says so); and is the finger over the bin at its foot, which is there only for one that was taken out of the line of the pins
  @ObservationIgnored var room = CGSize.zero
  private(set) var isOut = false
  /// it was brought to the upper edge of the window, over the line of the pins: let go it opens as large as the window, as a window does that is drawn up there (Nat, 2 Jan 2027)
  private(set) var isUp = false
  /// how far down that edge reaches: never into the line of the pins
  func brim(_ width: CGFloat) -> CGFloat { min(Zones.brim, field(width).minY - 4) }
  var hasBin: Bool { goes && held.map { h in bar?.insetBy(dx: -6, dy: -6).contains(h.from) == true } == true }
  var bin: CGPoint { CGPoint(x: room.width / 2, y: room.height - 84) }
  // ── among the pins ──
  /// where the line of the pins is, and each of them in it; nil: there is no line. (Read only while somebody is held)
  @ObservationIgnored var bar: CGRect?
  @ObservationIgnored var frames: [String: CGRect] = [:]
  @ObservationIgnored var order: [String] = []
  var chips: [(spot: String, at: CGRect)] { var told: Set<String> = []; return order.compactMap { k in told.insert(k).inserted ? frames[k].map { (k, $0) } : nil } }
  /// over the pins: at which place it would stand, and where the line for that is
  struct Slot: Equatable { let i: Int, x: CGFloat }
  private(set) var slot: Slot?
  /// where somebody can be let go to be pinned; without pins a line comes up at the top
  func field(_ width: CGFloat) -> CGRect { bar.map { $0.insetBy(dx: -6, dy: -5) } ?? CGRect(x: 16, y: max(Zones.top, Zones.brim + 10), width: max(0, width - 32), height: Hand.pin + 14) }
  private func slot(_ p: CGPoint, _ width: CGFloat, _ mine: Set<String>) -> Slot? {
    let f = field(width)
    // (a finger is thick, and above the line there is nothing else to mean)
    guard p.y < f.maxY + 10, p.x > f.minX - 40 else { return nil }
    guard let bar else { return Slot(i: 0, x: f.midX) }
    let all = chips.filter { !mine.contains($0.spot) }.map(\.at), i = all.firstIndex { p.x < $0.midX } ?? all.count
    let x = i < all.count ? all[i].minX - 4 : all.last.map { $0.maxX + 4 } ?? bar.minX + 4
    return Slot(i: i, x: min(max(x, bar.minX + 1), bar.maxX - 1))
  }

  func begin(_ s: Session, alone: Bool, at p: CGPoint, goes: Bool) { (held, at, over, joins, mayGo, slot, isOut, isUp, self.goes) = (Held(session: s, alone: alone, from: p), p, nil, false, false, nil, false, false, goes) }
  /// two were opened a moment ago, and their fingers may still lie there
  @ObservationIgnored var paired = Date.distantPast
  var hasPaired: Bool { Date.now.timeIntervalSince(paired) < 0.7 }
  func ends() { if held != nil { (held, over, joins, slot, goes, isOut, isUp) = (nil, nil, false, nil, false, false, false) } }
  /// on: a line of the menu under the finger; menu: where all of them are. true: the face goes along, and the menu has nothing more to do
  /// sides: there is room for a card at each side; mine: the pins of the one that is held
  func moves(_ p: CGPoint, _ width: CGFloat, on: Bool = false, menu: CGRect? = nil, beside: Zones.Beside? = nil, sides: Bool = true, mine: Set<String> = []) -> Bool {
    guard let h = held else { return false }
    let moved = hypot(p.x - h.from.x, p.y - h.from.y) > 16, up = moved && !(on && !goes) && p.y < brim(width), pin = moved && !up && !(on && !goes) ? slot(p, width, mine) : nil
    if isUp != up { isUp = up }
    if slot != pin { slot = pin }
    let isBeside = beside?.at.contains(p.x) == true && beside?.at.contains(h.from.x) != true, near = isBeside ? beside?.side : Zones.zone(p, width), first = Zones.zone(h.from, width), out = (first == .left ? h.from.x - p.x : p.x - h.from.x), room = first == .left ? h.from.x : width - h.from.x
    if near != first || first == nil || out > min(36, room / 2) { mayGo = mayGo || moved }
    let to = sides && !up && pin == nil && mayGo && !(on && !goes) ? near : nil
    if !goes, up || to != nil || pin != nil || (menu.map { !$0.union(CGRect(origin: h.from, size: .zero)).insetBy(dx: -30, dy: -30).contains(p) } ?? false) { goes = true }
    if goes { at = p }
    let off = hasBin && hypot(p.x - bin.x, p.y - bin.y) < 76
    if isOut != off { isOut = off }
    if over != to { over = to }
    if joins != (isBeside && to != nil) { joins.toggle() }
    return goes
  }
}

extension Desk {
  // ── a finger or a mouse has somebody ──
  /// A second finger holds a second face while the first is still held: both open at once, the left one at the left, the right one at the right (Nat, 1 Jan 2027). true: that is what it was, and what these two fingers
  /// still do means nothing more
  func pairs(_ s: Session, alone: Bool, at p: CGPoint) -> Bool {
    guard fitsTwo, let first = taking.held, soul(first.session) != soul(s) else { return false }
    let firstIsLeft = first.from.x == p.x ? first.from.y <= p.y : first.from.x < p.x
    taking.ends()
    taking.paired = .now
    menu.close()
    (seek, joined) = (nil, nil)
    withAnimation(Motion.isLess ? nil : .spring(duration: 0.36, bounce: 0.14)) { opens(first.session, at: firstIsLeft ? .left : .right, alone: first.alone); opens(s, at: firstIsLeft ? .right : .left, alone: alone) }
    return true
  }
  func holds(_ s: Session, alone: Bool, at p: CGPoint, goes: Bool = false) { taking.begin(s, alone: alone, at: p, goes: goes) }
  /// true: it is on its way to a side, and no longer to a line of the menu
  func takes(_ p: CGPoint) -> Bool {
    // (before the menu is all there nobody can want to go past it)
    let goes = taking.moves(p, width, on: menu.isOpen && menu.under(p) != nil, menu: menu.isOpen ? menu.bounds : nil, beside: besides, sides: fitsTwo, mine: taking.held.map(minePins) ?? [])
    if goes, menu.isOpen { menu.close() }
    return goes
  }
  /// let go over the bin: it is no pin any more, and can be had back at the place where it was
  func unpin(_ s: Session) {
    let was = files.state.pinned, mine = Set(pins.map(\.session).filter { soul($0) == soul(s) }.map(\.spot))
    guard !mine.isEmpty else { return }
    withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.22)) { files.update { $0.pinned.removeAll { mine.contains($0) } } }
    told = Told(face: face(s), who: names[s.id] ?? s.soul, what: L("เอาออกจากหมุดแล้ว", "is not pinned any more")) { [weak self] in self?.files.update { st in
      // (whoever was pinned meanwhile stays, behind them)
      st.pinned = was.filter { st.pinned.contains($0) || mine.contains($0) } + st.pinned.filter { !was.contains($0) }
    } }
  }
  private func minePins(_ h: Taking.Held) -> Set<String> { Set(pins.map(\.session).filter { h.alone ? $0.spot == h.session.spot : soul($0) == soul(h.session) }.prefix(1).map(\.spot)) }
  /// true: it was on its way, over a zone or not
  func letsGo() -> Bool {
    let was = taking.goes ? (taking.held, taking.over, taking.joins, taking.slot, taking.isOut, taking.isUp) : nil
    taking.ends()
    guard let (held, over, joins, slot, isOut, isUp) = was else { return false }
    if let held, isUp { seek = nil; fills(with: held.session, alone: held.alone); return true }
    if let held, isOut { unpin(held.session); return true }
    if let held, let slot { pin(held.session, at: slot.i, alone: held.alone); return true }
    if let held, let over { seek = nil; if joins { joined = over.across } else if joined == over.across { joined = nil }; opens(held.session, at: over, alone: held.alone) }
    return true
  }
  /// It opens as large as the window. Whoever is open stays beneath it, and is there again when this one is made small
  func fills(with s: Session, alone: Bool) {
    withAnimation(Motion.isLess ? nil : .spring(duration: 0.38, bounce: 0.1)) {
      horn = nil
      if alone { read(s, beside: true) } else { readMain(s, beside: true) }
      if let w = looked(s) ?? opened.first(where: { $0.session.map(soul) == soul(s) }), filled !== w { fills(w) }
    }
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
    if alone { read(s, beside: true) } else { readMain(s, beside: true) }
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
  static let brim: CGFloat = 34
  static func zone(_ p: CGPoint, _ width: CGFloat) -> Watch.Side? { p.x < wide ? .left : p.x > width - wide ? .right : nil }
  var body: some View {
    let t = desk.taking
    ZStack {
      // (one that would lie over the face that is held, or its name, waits until that is on its way)
      if t.goes, let h = t.held { field(isIn: desk.isPinned(h.session)) }
      if let h = t.held, desk.fitsTwo, t.slot == nil, !t.isOut, !t.isUp { ForEach([Watch.Side.left, .right], id: \.self) { if t.goes || (Self.zone(h.from, desk.width) != $0 && isFree($0)) { zone($0, t.over == $0 && !t.joins) } }; if let b = desk.besides, !b.at.contains(h.from.x) || t.goes { zone(b.side, t.joins, beside: true) } }
      if t.goes { Brim(isOver: t.isUp) }
      if t.hasBin { bin(t.isOut) } else if let f = desk.falling { Falling(face: desk.face(f.s), mood: Mood(f.s), at: f.at) }
      if t.goes, let s = t.held?.session { Moving(face: desk.face(s), mood: Mood(s), taking: t).transition(.scale(scale: 0.6).combined(with: .opacity)) }
    }.frame(maxWidth: .infinity, maxHeight: .infinity).onGeometryChange(for: CGSize.self) { $0.size } action: { t.room = $0 }.allowsHitTesting(false).accessibilityHidden(true)
      .moves(.easeOut(duration: 0.14), t.isOut).moves(.easeOut(duration: 0.16), t.isUp).moves(.easeOut(duration: 0.16), desk.falling == nil).moves(.easeOut(duration: 0.18), "\(t.held == nil) \(t.goes)").moves(.easeOut(duration: 0.14), t.over).moves(.easeOut(duration: 0.14), t.joins).moves(.easeOut(duration: 0.12), t.slot)
      .sensoryFeedback(.selection, trigger: t.over) { _, new in new != nil }.sensoryFeedback(.impact(weight: .medium), trigger: t.isOut || t.isUp || desk.falling != nil) { _, new in new }.sensoryFeedback(.selection, trigger: t.slot) { _, new in new != nil }
  }
  /// The line of the pins, as long as a face is on its way: dashed, and with somebody over it full, with a mark where they would come to stand
  @ViewBuilder private func field(isIn: Bool) -> some View {
    let t = desk.taking, f = t.field(desk.width), on = t.slot != nil, shape = RoundedRectangle(cornerRadius: 20, style: .continuous), has = t.bar != nil
    ZStack(alignment: .topLeading) {
      shape.fill(has ? T.accent.opacity(on ? 0.16 : 0.04) : T.bar.opacity(0.97)).overlay(shape.fill(T.accent.opacity(on && !has ? 0.2 : 0))).overlay(shape.strokeBorder(on ? T.accent : T.ink(0.4), style: StrokeStyle(lineWidth: on ? 2 : 1.5, dash: on ? [] : [6, 5])))
        .overlay { if !has { sign(on ? L("ปล่อยเพื่อปักหมุด", "Let go to pin") : L("ลากมาปักหมุดที่นี่", "Bring it here to pin"), on) } }
        .frame(width: f.width, height: f.height).offset(x: f.minX, y: f.minY)
      if has, let s = t.slot { Capsule().fill(T.accent).frame(width: 4, height: f.height - 8).offset(x: s.x - 2, y: f.minY + 4) }
      // (under the line, and beside the finger: the face lies over what is right below it)
      if has { sign(on ? isIn ? L("ปล่อยเพื่อวางตรงนี้", "Let go to put it here") : L("ปล่อยเพื่อปักหมุด", "Let go to pin") : isIn ? L("ลากสลับที่หมุดได้", "Move it among the pins") : L("ลากมาปักหมุดที่นี่", "Bring it here to pin"), on).padding(.horizontal, 12).frame(height: 32).background(on ? T.accent.opacity(0.24) : .clear, in: .capsule).background(T.bar, in: .capsule).fixedSize()
        .offset(x: t.at.x > f.midX ? f.minX + 6 : max(f.minX + 6, f.maxX - 210), y: f.maxY + 8) }
    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).transition(.opacity)
  }
  private func bin(_ on: Bool) -> some View {
    VStack(spacing: 7) {
      Image(systemName: on ? "trash.fill" : "trash").font(.system(size: 24, weight: .medium)).foregroundStyle(on ? .white : T.text).frame(width: 66, height: 66).background(on ? T.danger : T.bar, in: .circle).overlay(Circle().strokeBorder(on ? T.danger : T.ink(0.3), lineWidth: 1)).scaleEffect(on ? 1.18 : 1).shadow(color: .black.opacity(0.3), radius: 14, y: 5)
      Text(on ? L("ปล่อยเพื่อเอาออก", "Let go to unpin") : L("เอาออกจากหมุด", "Unpin")).font(.system(size: 13, weight: .semibold)).foregroundStyle(T.text).padding(.horizontal, 10).frame(height: 25).background(T.bar, in: .capsule)
    }.position(x: desk.taking.bin.x, y: desk.taking.bin.y + 16).transition(.scale(scale: 0.6).combined(with: .opacity))
  }
  private func sign(_ words: String, _ on: Bool) -> some View { HStack(spacing: 7) { Image(systemName: "pin.fill").font(.system(size: 12, weight: .semibold)); Text(words).font(.system(size: 14, weight: .semibold)).lineLimit(1) }.foregroundStyle(on ? T.accentText : T.text) }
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
      .padding(left ? .leading : .trailing, 8 + (beside ? Hand.bar + Hand.inset : 0)).padding(.top, goes ? desk.taking.field(desk.width).maxY + 8 : max(Self.top, (desk.taking.held?.from.y ?? 0) - 52)).padding(.bottom, 10)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: left ? .topLeading : .topTrailing)
      .transition(beside ? .opacity : .offset(x: left ? -Self.wide : Self.wide).combined(with: .opacity))
  }
  /// (under the window's own buttons)
  static var top: CGFloat {
    #if os(macOS)
    46
    #else
    10
    #endif
  }
  /// what the card is when it is let go now
  private struct Falling: View {
    let face: Face, mood: Mood, at: CGPoint
    var body: some View {
      VStack(spacing: 8) {
        MenuFace(face: face, mood: mood, size: Hand.bubble).padding(5).background { Circle().fill(T.float).shadow(color: .black.opacity(0.4), radius: 24, y: 12) }
        Text(L("ปล่อยเพื่อย่อเป็นวงกลม", "Let go: a circle")).font(.system(size: 13, weight: .semibold)).foregroundStyle(T.text).padding(.horizontal, 10).frame(height: 26).background(T.bar, in: .capsule).fixedSize()
      }.position(at).transition(.scale(scale: 1.8).combined(with: .opacity))
    }
  }
  /// (a view of its own: of all there is only this one follows the finger)
  private struct Moving: View {
    let face: Face, mood: Mood, taking: Taking
    var body: some View {
      MenuFace(face: face, mood: mood, size: Hand.bubble).padding(5).background { Circle().fill(T.float).shadow(color: .black.opacity(0.4), radius: 24, y: 12) }
        .scaleEffect(taking.isOut ? 0.5 : taking.slot != nil ? 0.62 : taking.over == nil ? 1 : 1.08).offset(y: taking.slot != nil ? 44 : 0).position(taking.at)
    }
  }
}

/// The upper edge of the window while a face is on its way: a small sign, and with the face there the frame of what it will be
struct Brim: View {
  let isOver: Bool
  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
    ZStack(alignment: .top) {
      if isOver { shape.fill(T.accent.opacity(0.14)).overlay(shape.strokeBorder(T.accent, lineWidth: 2.5)).padding(6).transition(.scale(scale: 0.96, anchor: .top).combined(with: .opacity)) }
      HStack(spacing: 7) { Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: isOver ? 16 : 12, weight: .semibold)); Text(isOver ? L("ปล่อยเพื่อเปิดเต็มจอ", "Let go for full screen") : L("เต็มจอ", "Full screen")).font(.system(size: isOver ? 17 : 13, weight: .semibold)).lineLimit(1) }
        .foregroundStyle(isOver ? T.accentText : T.text).padding(.horizontal, isOver ? 20 : 13).frame(height: isOver ? 46 : 28).background(T.accent.opacity(isOver ? 0.24 : 0), in: .capsule).background(T.bar, in: .capsule).overlay(Capsule().strokeBorder(isOver ? T.accent : T.ink(0.2), lineWidth: isOver ? 2 : 1)).fixedSize()
        // (over the face, which would hide the words)
        .padding(.top, isOver ? 92 : 4)
    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).transition(.opacity).allowsHitTesting(false).accessibilityHidden(true)
  }
}
