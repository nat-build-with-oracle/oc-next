import OracleCore
import OracleKit
import SwiftUI

/// A thought comes on any page: "+ Idea" at the foot of the page, wherever one is, opens a small field over it. What is written there goes the same way as on the page
/// Tasks, and there one sees what became of it. (In the list on that page the field stands on top, and the button is not needed; the board has its columns there.) It stands in the middle: at the right every row has a
/// + of its own, for a new session, and at both sides stand faces.
struct Idea: View {
  let desk: Desk
  var body: some View {
    GeometryReader { g in
      // whoever is looked at stands beside the page; in a small window over its foot, and there is no room for this
      let ground = desk.rests(g.size.width), room = g.size.width - ground.taken, isHere = desk.pad.gives != nil && desk.pad.hasIdea || desk.showsIdea && ground.hasFoot, isOpen = desk.pad.hasIdea && isHere, side: CGFloat = g.size.width < 600 ? 12 : 20
      // The middle of a large iPad is out of the reach of a hand that holds it: there it stands beside the button for the left thumb, whoever is looked at
      #if os(iOS)
      let byThumb = room >= 600, lift = byThumb ? desk.thumbLift : 0
      #else
      let byThumb = false, lift: CGFloat = 0
      #endif
      let dock = desk.dock(g.size.width)
      ZStack(alignment: .bottom) {
        Color.clear.contentShape(Rectangle()).onTapGesture { close() }.allowsHitTesting(isOpen).accessibilityHidden(true)
        if isOpen { card.frame(width: max(280, min(560, room - 2 * side))).padding(.bottom, side).transition(.scale(scale: 0.3, anchor: .bottom).combined(with: .opacity)) }
        else if isHere, let dock {
          Button { desk.pad.hasIdea = true } label: { Image(systemName: "plus").font(.system(size: 20, weight: .bold)).foregroundStyle(T.onText).frame(width: 48, height: 48).background(T.text, in: .circle).contentShape(Circle()) }
            .buttonStyle(.plain).hand().keyboardShortcut("n", modifiers: [.command, .shift]).help(L("จดไอเดีย ⇧⌘N", "Write an idea down ⇧⌘N")).accessibilityLabel(L("จดไอเดีย", "Write an idea down")).accessibilityHidden(desk.dockLow).sinks(desk)
            .padding(.bottom, dock.foot + (dock.high - 48) / 2).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, dock.x + dock.wide - 48 - dock.pad).offset(y: desk.dockDrop).transition(.opacity)
        } else if isHere {
          button.padding(.bottom, side + lift).frame(maxWidth: .infinity, alignment: byThumb ? .leading : .center).padding(.leading, byThumb ? side + desk.thumbWide + 12 : 0).transition(.opacity)
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom).padding(.leading, ground.left).padding(.trailing, ground.right).moves(.spring(duration: 0.3, bounce: 0.12), "\(isOpen) \(isHere) \(ground) \(lift) \(dock?.x ?? 0) \(desk.isDockDown)")
        .onChange(of: isHere) { if !isHere { close() } }
    }
  }
  private func close() { desk.pad.hasIdea = false }
  private var button: some View {
    Button { desk.pad.hasIdea = true } label: {
      HStack(spacing: 8) { Image(systemName: "plus").font(.system(size: 17, weight: .bold)); Text(L("ไอเดีย", "Idea")).font(.system(size: 16, weight: .semibold)) }
        .foregroundStyle(T.onText).padding(.leading, 18).padding(.trailing, 22).frame(height: 48)
        // (the shadow is that of the pill alone, and painted. `shadow` round all of it gave every letter and sign in it one of its own: eight of them in the two buttons down here, and the system blurred all of them anew
        // for every picture in which a ring turned somewhere above. They cost more than the rings: 31 Dec 2026, docs/heat.md)
        .background { Capsule().fill(T.text).background { PaintedShadow(.pill, radius: 14, dark: 0.3, y: 5) } }.contentShape(Capsule())
    }.buttonStyle(.plain).hand().keyboardShortcut("n", modifiers: [.command, .shift]).help(L("จดไอเดีย ⇧⌘N", "Write an idea down ⇧⌘N")).accessibilityLabel(L("จดไอเดีย", "Write an idea down"))
  }
  private var card: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 8) {
        if let s = desk.pad.gives { FaceView(desk.face(s), size: 28).padding(.trailing, 2) }
        Txt(desk.pad.gives.map { L("งานให้ \(name($0))", "A task for \(name($0))") } ?? L("ไอเดีย", "Idea"), .crew, T.text).lineLimit(1)
        Spacer(minLength: 8)
        Button { close() } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(T.text2).frame(width: Hand.press, height: Hand.press).contentShape(Rectangle()) }
          .buttonStyle(.plain).hand().keyboardShortcut(.cancelAction).help(L("ปิด (esc)", "Close (esc)")).accessibilityLabel(L("ปิด", "Close"))
      }.padding(.leading, 20).padding(.trailing, 6).padding(.top, 4)
      JotField(desk: desk, isAsked: true).padding(.horizontal, 8)
      HStack(spacing: 8) {
        if desk.pad.jotted > 0, giving?.isBusy != true { Image(systemName: "checkmark.circle.fill").font(.system(size: 14)).foregroundStyle(T.done) }
        Txt(words, .small, T.text2).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 8)
        if !Solo.isOn { Button(L("ดูทั้งหมด", "See all")) { close(); desk.show(.tasks) }.buttonStyle(Pill(height: 32)).fixedSize() }
      }.padding(.leading, 20).padding(.trailing, 12).padding(.vertical, 10).frame(minHeight: Hand.press + 8)
    }.background(T.bar, in: .rect(cornerRadius: 24, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(T.ink(0.12), lineWidth: 0.5)).shadow(color: .black.opacity(0.35), radius: 26, y: 10)
      .accessibilityElement(children: .contain).accessibilityLabel(L("จดไอเดีย", "Write an idea down"))
  }
  private func name(_ s: Session) -> String { desk.names[s.id] ?? s.soul }
  private var giving: Giving? { desk.pad.gave.flatMap { desk.pad.givings[$0] } }
  /// what becomes of it
  private var words: String {
    if let s = desk.pad.gives {
      let who = name(s)
      guard desk.pad.jotted > 0 else { return L("กด Return แล้ว \(who) บน \(desk.at(s)) จะเริ่มใน worktree ใหม่ของตัวเอง", "Return, and \(who) begins on \(desk.at(s)), in a worktree of its own") }
      return switch giving?.step { case .making, .saying: L("กำลังส่งให้ \(who)", "On its way to \(who)"); case nil: L("\(who) ได้งานแล้ว", "\(who) has it"); case .failed(let why): why; default: L("\(who) ถามอะไรอยู่ ดูที่หน้าสิ่งที่ต้องทำ", "\(who) asks something: look at the page Tasks") }
    }
    let n = desk.pad.jotted, who = desk.files.reader.map { desk.soul(called: $0).name }
    let then = !desk.pad.sorts ? L("เก็บเป็นสิ่งที่ต้องทำ", "kept as a task") : who.map { L("\($0) จะอ่านให้", "\($0) will read it") } ?? L("ยังไม่มีใครอ่าน เลือกได้ในหน้าสิ่งที่ต้องทำ", "nobody reads yet: choose one on the page Tasks")
    return n == 0 ? then.prefix(1).uppercased() + then.dropFirst() : L("จดแล้ว\(n > 1 ? " \(n) เรื่อง" : "") · \(then)", "\(n > 1 ? "\(n) written down" : "Written down") · \(then)")
  }
}

extension Desk {
  /// over a face that stands at that corner, and over its bubble as long as it says something
  var thumbLift: CGFloat { isPhone ? 0 : faces.filter { $0.side == .left && $0.high > 0.8 }.map { max(Hand.bubble + 20, $0.word == nil ? 0 : $0.tall + 12) }.max() ?? 0 }
}
extension Desk { var showsIdea: Bool { !Solo.isOn && opener == nil && slate.near == nil && !isCarrying && crossing == nil && (list != .tasks || pad.isBoard && !pad.isSplit && !pad.isOver) } }

/// For the left thumb: the same as the bar above. It says where one is; a press goes on to the next, and held it shows them all (ThumbGrid.swift)
struct Turner: View {
  let desk: Desk
  @State private var thumbed: Thumbed?
  @State private var spots = ThumbSpots()
  var body: some View {
    GeometryReader { g in
      let ground = desk.rests(g.size.width), room = g.size.width - ground.taken, isHere = desk.opener == nil && !desk.isCarrying && desk.crossing == nil && !desk.pad.hasIdea && desk.slate.near == nil && !(desk.list == .tasks && desk.pad.isOver) && ground.hasFoot, side: CGFloat = g.size.width < 600 ? 12 : 20
      // (over a face that stands at that corner)
      let dock = desk.dock(g.size.width), lift = dock == nil ? desk.thumbLift : 0
      ZStack(alignment: .bottomLeading) {
        Color.clear.allowsHitTesting(false)
        if isHere, thumbed != nil { Veil { thumbed = nil } }
        if isHere {
          VStack(alignment: .leading, spacing: 14) {
            if let t = thumbed { ThumbGrid(desk: desk, thumbed: t, spots: spots, size: CGSize(width: room, height: g.size.height - 48 - 14 - side - lift), choose: go).transition(.scale(scale: 0.5, anchor: .bottomLeading).combined(with: .opacity)) }
            button(room >= 600 && dock == nil, isBare: dock != nil).accessibilityHidden(dock != nil && desk.dockLow && thumbed == nil).sinks(desk, isOn: dock != nil && thumbed == nil).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { if desk.thumbWide != $0 { desk.thumbWide = $0 } }
          }.padding(EdgeInsets(top: side, leading: dock.map { $0.x + $0.pad } ?? side, bottom: dock.map { $0.foot + ($0.high - 48) / 2 } ?? side, trailing: side)).padding(.bottom, lift).padding(.leading, ground.left).offset(y: dock == nil || thumbed != nil ? 0 : desk.dockDrop).transition(.opacity)
        }
      }.moves(.spring(duration: 0.3, bounce: 0.12), "\(isHere) \(ground) \(lift) \(dock?.x ?? 0) \(desk.isDockDown)").moves(.spring(duration: 0.24, bounce: 0.14), thumbed == nil)
        .onChange(of: isHere) { if !isHere { thumbed = nil } }
        .background { if thumbed != nil { Button("") { thumbed = nil }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) } }
        .sensoryFeedback(.impact(weight: .medium), trigger: thumbed != nil) { !$0 && $1 }.sensoryFeedback(.selection, trigger: thumbed?.over) { _, new in new != nil }
        .onAppear { spots.hover = { id in if thumbed?.stays == true { thumbed?.over = id } }; ThumbSpots.show = { thumbed = Thumbed(over: $0.isEmpty ? nil : $0, stays: true) } }
    }
  }
  private func go(_ id: String) {
    thumbed = nil
    #if os(iOS)
    if id == ThumbGrid.settings { desk.showsSettings = true; return }
    #endif
    if let p = Page(id) { desk.show(p) }
  }
  private func button(_ words: Bool, isBare: Bool = false) -> some View {
    // (while a finger is over one of them it says which)
    let all = desk.packs, next = desk.nextPage, id = thumbed?.over ?? desk.page.id, now = all.first { $0.id == id }, name = now?.name ?? (id == ThumbGrid.settings ? ThumbGrid.name(id) : L("แอป", "Apps")), then = all.first { $0.page == next }?.name ?? ""
    return Button { if thumbed != nil { thumbed = nil } else { desk.walk() } } label: {
      HStack(spacing: 11) {
        ThumbGrid.sign(id, now, isBare ? 48 : 28)
        // (as wide as the longest of our own names: what is pressed again and again stays under the finger, and so does what stands beside it)
        if words { ZStack(alignment: .leading) { ForEach(Level.allCases, id: \.self) { Text($0.words).hidden() }; Text(name) }.font(.system(size: 15, weight: .semibold)).lineLimit(1).fixedSize() }
        if !isBare { Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(T.text2).rotationEffect(.degrees(thumbed == nil ? 0 : -90)) }
      }.foregroundStyle(T.text).padding(.leading, isBare ? 0 : 12).padding(.trailing, isBare ? 0 : 16).frame(height: 48).background { if !isBare { Capsule().fill(T.bar).background { PaintedShadow(.pill, radius: 12, dark: 0.28, y: 4) } } }.overlay(PillRim(T.ink(isBare ? 0 : 0.16), lineWidth: 1)).contentShape(Capsule())
    }.holdable().hand().held { state, _, there in
      switch state {
      case .began: thumbed = Thumbed(from: there)
      case .changed: move(there)
      case .ended: if let o = thumbed?.over { go(o) } else { thumbed?.stays = true }
      default: thumbed = nil
      }
    }
    #if os(macOS)
    .overlay { RightClick { _, _ in thumbed = Thumbed(stays: true) } }
    #endif
    .help(L("ถัดไป: \(then) · กดค้างเพื่อดูทุกหน้า", "Next: \(then) · hold it for all pages")).accessibilityLabel(L("ตอนนี้ดู\(name) กดเพื่อไป\(then)", "Shows \(name). Press for \(then)"))
      .accessibilityActions { ForEach(ThumbGrid.all(desk), id: \.id) { x in Button(x.pack?.name ?? ThumbGrid.name(x.id)) { go(x.id) } } }
  }
  /// (a finger trembles: it goes somewhere only when it has gone some way)
  private func move(_ p: CGPoint) {
    guard var t = thumbed, !t.stays else { return }
    if !t.hasMoved, let f = t.from, hypot(p.x - f.x, p.y - f.y) < 16 { return }
    (t.hasMoved, t.over) = (true, spots.under(p))
    if t != thumbed { thumbed = t }
  }
}
