import OracleCore
import OracleKit
import SwiftUI

// The four one talks to most in these days, first, second, third, fourth, at the foot of the page, as the Mac has its Dock. Nobody puts them there: the rank of the last day does (Heat.swift). The way to the next
// page and "+ Idea" stand in the same bar, at its ends: one thing at the foot and not three. It is there for the page alone: as soon as somebody is open beside it, it makes way. While one reads down the page
// (On every page but the first: there those at work stand large on top, and the faces at the edge are enough. On the others they are one line, and this is the way to whom one talks to. Nat, 31 Dec 2026)
// it steps out of sight, and a little way up brings it back. The pins and those at work stand over it, as ever.
// On a phone (Nat, 31 Dec 2026: "all of them") it is always there, as wide as the window: at its edges a face would lie on the buttons of the rows, so whoever is put away stands here first, behind a line
// the four one talks to most, and what has no room is drawn in with a finger

struct DockPlan: Equatable {
  /// from the left edge of the window, how wide, and how wide the part with the faces is
  let x: CGFloat, wide: CGFloat, faces: CGFloat
  /// how high it is, a face in it, the place of a face, and of what stands at its two ends
  var high: CGFloat = Hand.hasTouch ? 78 : 66, face: CGFloat = Hand.hasTouch ? 50 : 40, foot: CGFloat = Hand.hasTouch ? 16 : 12
  /// so many apps have room there, before the faces
  var apps = 0
  /// between its edge and what stands at its ends
  var pad: CGFloat = 13
  /// on a phone: the faces go past in it
  var isPhone = false
  var cell: CGFloat { face + (isPhone ? 14 : 18) }
  static let line: CGFloat = 13
  var end: CGFloat { 48 + (isPhone ? 1.5 : 1.4) * pad }
  /// as wide as the window lets it be. more: what else stands at the foot, the camera of a canvas
  init?(phone width: CGFloat, many: Int, hasIdea: Bool, more: CGFloat, apps: Int = 0) {
    guard many + apps > 0 else { return nil }
    self.apps = apps
    (isPhone, high, face, foot, pad) = (true, 64, 36, 10, 8)
    x = 12; wide = width - 24 - more
    faces = wide - (48 + 1.5 * 8) * (hasIdea ? 2 : 1) - (hasIdea ? 0 : 10)
  }
  init?(_ width: CGFloat, many: Int, hasIdea: Bool, side: CGFloat, apps: Int = 0) {
    guard many + apps > 0 else { return nil }
    self.apps = apps
    let ends: CGFloat = 66 + (hasIdea ? 66 : 10)
    faces = CGFloat(many) * (Hand.hasTouch ? 68 : 58) + 2 * Self.line; wide = ends + faces + DockApps.wide(apps); x = (width - wide) / 2
    guard wide <= width - 2 * side else { return nil }
  }
}

extension Desk {
  var hasDock: Bool { docks && width >= 600 || isPhone }
  /// a window as narrow as a phone, under a finger
  var isPhone: Bool { Hand.hasTouch && width > 0 && width < 480 }
  /// on a phone: whoever is put away, the last one first
  var dockAside: [Watch] { isPhone ? faces.sorted { ($0 === lastAway ? 1 : 0, $0.used) > ($1 === lastAway ? 1 : 0, $1.used) } : [] }
  /// nobody stands there twice
  private var dockRest: [Session] { let there = Set(dockAside.compactMap { $0.session.map(soul) }); return dockFaces.filter { !there.contains(soul($0)) } }
  var dockShown: (aside: [Watch], rest: [Session]) { (dockAside, dockRest) }
  static let dockMost = 4
  /// the first ones in the rank of the last day, each at the place where one reads it
  var dockFaces: [Session] {
    let heats = heats
    return reach.board.souls.compactMap { o in heats[o.id].flatMap { h in h.rank <= Self.dockMost ? o.bodies.first { !$0.pane.isEmpty }.map { (h.rank, main(of: $0)) } : nil } }.sorted { $0.0 < $1.0 }.map(\.1)
  }
  /// where it stands now; nil: it is not there
  func dock(_ width: CGFloat) -> DockPlan? {
    guard hasDock, isPhone || !isFirst, opener == nil, ground(width).taken == 0, ground(width).hasFoot, cards.isEmpty, horn == nil, !isCarrying, crossing == nil, slate.near == nil, !(list == .tasks && pad.isOver) else { return nil }
    if isPhone { let (a, r) = dockShown; return DockPlan(phone: width, many: a.count + r.count, hasIdea: showsIdea, more: list == .canvas ? 52 + 8 : 0, apps: dockApps.count) }
    let many = dockFaces.count, hasIdea = showsIdea, side = 20 + (faces.isEmpty ? 0 : Sides.seat)
    return (0...dockApps.count).reversed().lazy.compactMap { DockPlan(width, many: many, hasIdea: hasIdea, side: side, apps: $0) }.first
  }
  var dockDrop: CGFloat { isDockDown ? 154 : dockPull }
  var isDockDown: Bool { dockAway || dockLow }
}

struct Dock: View {
  let desk: Desk
  var body: some View {
    GeometryReader { g in
      let plan = desk.dock(g.size.width), (aside, all) = desk.dockShown
      ZStack(alignment: .bottomLeading) {
        Color.clear.allowsHitTesting(false)
        if let plan {
          HStack(spacing: 0) {
            if plan.isPhone {
              Color.clear.frame(width: plan.end, height: 1)
              ScrollView(.horizontal) {
                HStack(spacing: 0) {
                  ForEach(aside) { w in if let s = w.session { face(s, plan, w) } }
                  if !aside.isEmpty, !all.isEmpty || plan.apps > 0 { line(plan) }
                  // (after those put away: on a phone nobody stands at an edge, and this is the only way back to them)
                  if plan.apps > 0 { DockApps(desk: desk, all: Array(desk.dockApps.prefix(plan.apps)), plan: plan); if !all.isEmpty { line(plan) } }
                  ForEach(all) { face($0, plan) }
                }.frame(minWidth: plan.faces)
              }.scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize, axes: .horizontal).frame(width: plan.faces)
              Spacer(minLength: 0)
            } else {
            Color.clear.frame(width: 66, height: 1)
            line(plan)
            if plan.apps > 0 { DockApps(desk: desk, all: Array(desk.dockApps.prefix(plan.apps)), plan: plan); line(plan) }
            HStack(spacing: 0) { ForEach(all) { face($0, plan) } }
            line(plan)
            Spacer(minLength: 0)
            }
          }.frame(width: plan.wide, height: plan.high).background { Capsule().fill(T.bar).background { PaintedShadow(.pill, radius: 22, dark: 0.35, y: 8) } }.overlay(PillRim(T.ink(0.16), lineWidth: 1).allowsHitTesting(false))
            .accessibilityElement(children: .contain).accessibilityLabel("Dock").accessibilityHidden(desk.dockLow).sinks(desk)
            .padding(.leading, plan.x).padding(.bottom, plan.foot).offset(y: desk.dockDrop).transition(.move(edge: .bottom).combined(with: .opacity))
          if desk.dockLow { DockBack(desk: desk).padding(.leading, plan.x + (plan.wide - DockBack.wide) / 2).transition(.move(edge: .bottom).combined(with: .opacity)) }
        }
      }.moves(.spring(duration: 0.34, bounce: 0.12), "\(plan.map { "\($0.x) \($0.wide)" } ?? "") \(desk.isDockDown) \(desk.dockLow) \(aside.count) \(all.count)")
        // (at the edge of a wide window each face reads for itself. Here nobody stands at an edge, and they are read on while the bar is out of sight, too)
        .background { ForEach(aside) { w in Color.clear.frame(width: 0, height: 0).task(id: w.id) { await w.follow(desk.reach) { desk.isSeen } } } }
    }
  }
  private func line(_ plan: DockPlan) -> some View { Rectangle().fill(T.ink(0.2)).frame(width: 1, height: plan.high * 0.5).frame(width: DockPlan.line) }
  /// w: it was put away, and its card comes back as it was left
  private func face(_ s: Session, _ plan: DockPlan, _ w: Watch? = nil) -> some View {
    let mood = Mood(s), name = desk.names[s.id] ?? s.soul, size = plan.face, news = w?.news ?? 0
    return Button { if let w { desk.open(w) } else if let w = desk.looked(s) { desk.again(w, beside: false) } else { desk.read(s) } } label: {
      FaceView(desk.face(s), size: size).opacity(s.isAsleep ? 0.45 : 1).padding(plan.isPhone ? 4 : 5)
        .overlay { if mood == .works { Comet(T.works, width: 3) } else { Circle().strokeBorder(mood == .free ? T.ink(0.2) : mood.ink, lineWidth: mood == .needs ? 3.5 : 2.5) } }
        .overlay(alignment: .topTrailing) { if news > 0 { Text("\(news)").font(.system(size: 12, weight: .bold)).foregroundStyle(.white).padding(.horizontal, 5).frame(minWidth: 20, minHeight: 20).background(T.accent, in: .capsule).overlay(PillRim(T.bar, lineWidth: 2)).fixedSize().offset(x: 4, y: -5).allowsHitTesting(false) } }
        .overlay(alignment: .topLeading) { if let heat = desk.heat(s) { HeatBadge(heat: heat, ground: T.bar, most: Desk.dockMost).fixedSize().offset(x: -6, y: -5).allowsHitTesting(false) } }
        .frame(width: plan.cell, height: plan.high).contentShape(Rectangle())
    }.holdable().hand().holds(desk, s, from: .face).help(name).accessibilityLabel("\(name), \(desk.at(s)), \(mood.words)" + (w == nil ? "" : L(", พับไว้", ", put away")) + (news > 0 ? L(", ใหม่ \(news)", ", \(news) new") : "") + ", Dock")
      .accessibilityActions { if let w { Button(L("เอาออก", "Remove")) { desk.drop(w) } } }
  }
}
