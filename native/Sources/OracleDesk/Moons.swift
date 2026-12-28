import OracleCore
import OracleKit
import SwiftUI

/// Somebody is held: every computer and worktree of that oracle comes out beside its face as a button, right where the face stands, and the page stays to be
/// seen round them. A finger that is down already goes to the one it wants and lifts there; one that only held and let go chooses with a second tap
struct Held: Equatable {
  let session: Session
  /// its face, in the window, how large it is there, and how much of its own words stands under it (at work; elsewhere they are beside it)
  let at: CGPoint, size: CGFloat, under: CGFloat
  var finger: CGPoint?
  /// the finger is up again, or it was a click: they stay until one is chosen
  var stays = false
  var hasMoved = false
  /// what the finger, or the pointer, is over
  var over: String?
}

/// a button beside the face: another place of the oracle, or something to do
private struct Moon: Identifiable {
  enum What { case spot(Spot), open, pin(Bool) }
  let id: String, what: What
  /// all of it, in the window
  let box: CGRect
  /// a place: its name runs away from the face. Something to do stands above or below it, with its name on the far side
  let side: Edge
}

extension Hand {
  #if os(macOS)
  static let ring: CGFloat = 104, moon: CGFloat = 44, wing: CGFloat = 176, skill: CGFloat = 40
  #else
  static let ring: CGFloat = 128, moon: CGFloat = 54, wing: CGFloat = 204, skill: CGFloat = 48
  #endif
}

struct Moons: View {
  let desk: Desk, held: Held
  @State private var out = false
  var body: some View {
    GeometryReader { g in
      let s = held.session, (c, all) = stand(g.size, desk.spots(of: s))
      ZStack {
        // only a little darker, so that the buttons stand before the page
        Button { desk.letGo() } label: { T.dim.contentShape(Rectangle()) }.buttonStyle(.plain).ignoresSafeArea().accessibilityHidden(true)
        Button { desk.letGo(); desk.corner.look(s) } label: { face(s) }.buttonStyle(.plain).hand().position(c).accessibilityLabel(L("ดูที่นี่", "Look here"))
        ForEach(Array(all.enumerated()), id: \.element.id) { i, m in
          let on = held.over == m.id
          Button { choose(m) } label: { one(m, on) }.buttonStyle(.plain).hand().onHover { if held.stays { desk.hover($0 ? m.id : nil) } }
            .scaleEffect(out ? 1 : 0.2).opacity(out ? 1 : 0).position(x: out ? m.box.midX : c.x, y: out ? m.box.midY : c.y)
            .animation(Motion.isLess ? nil : .spring(duration: 0.32, bounce: 0.26).delay(Double(i) * 0.014), value: out).zIndex(on ? 1 : 0)
        }
        if let m = all.first(where: { $0.id == held.over }), case .spot(let p) = m.what { glance(p, all.reduce(m.box) { $0.union($1.box) }, c, g.size).allowsHitTesting(false) }
      }
      .onAppear { out = true }
      .onChange(of: held.finger) { if let f = held.finger { desk.hover(near(f, all)?.id) } }
      .onChange(of: held.stays) { if held.stays, held.hasMoved { if let m = all.first(where: { $0.id == held.over }) { choose(m) } else { desk.letGo() } } }
      .background { Button("") { desk.letGo() }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) }
    }
    .accessibilityAddTraits(.isModal).sensoryFeedback(.impact(weight: .medium), trigger: out).sensoryFeedback(.selection, trigger: held.over)
  }

  /// Where everything stands: the face where it was held, its places beside it in a curved column on the side that has room, more than four of them on both sides where both
  /// have it. Up is the pin, down is the chat. The same places always come in the same order
  private func stand(_ z: CGSize, _ spots: [Spot]) -> (CGPoint, [Moon]) {
    let n = spots.count > 1 ? spots.count : 0, edge: CGFloat = 10, size = Hand.moon, pitch = size + 8, least: CGFloat = 132, half = held.size / 2
    func reach(_ m: Int) -> CGFloat { Hand.ring + CGFloat(max(0, m - 3)) * 9 }
    func need(_ m: Int, _ w: CGFloat) -> CGFloat { reach(m) - size / 2 + w + edge }
    let both = n > 4 && min(held.at.x, z.width - held.at.x) >= need((n + 1) / 2, Hand.wing - 30), many = both ? (n + 1) / 2 : n, right = held.at.x <= z.width / 2, r = reach(many)
    var c = CGPoint(x: min(max(held.at.x, half + edge), z.width - half - edge), y: min(max(held.at.y, half + edge), z.height - half - edge))
    // in a narrow window the face makes room for the names
    if n > 0, !both { c.x = right ? min(c.x, max(half + edge, z.width - need(many, least))) : max(c.x, min(z.width - half - edge, need(many, least))) }
    var all: [Moon] = []
    func wing(_ some: ArraySlice<Spot>, _ way: CGFloat) {
      let h = CGFloat(some.count - 1) * pitch, top = max(edge + size / 2, min(c.y - h / 2, z.height - edge - size / 2 - h)), room = (way > 0 ? z.width - c.x : c.x) - edge
      // (a bow round the face, widest beside it, also where the window's edge has pushed it up or down)
      let tall = max(abs(top - c.y), abs(top + h - c.y), 1) * 1.18
      for (i, p) in some.enumerated() {
        let y = top + CGFloat(i) * pitch, d = y - c.y
        // so far from the face its round end is; never so far that no name has room
        let x = max(half + size / 2 + 12, min(r * max(0, 1 - d * d / tall / tall).squareRoot(), room - least + size / 2)), w = min(Hand.wing, room - x + size / 2)
        all.append(Moon(id: "spot:" + p.id, what: .spot(p), box: CGRect(x: way > 0 ? c.x + x - size / 2 : c.x - x + size / 2 - w, y: y - size / 2, width: w, height: size), side: way > 0 ? .trailing : .leading))
      }
    }
    if both { wing(spots.prefix(many), -1); wing(spots.dropFirst(many), 1) } else if n > 0 { wing(spots[...], right ? 1 : -1) }
    // what one can do: above the face, and below what stands under it
    let k = Hand.skill, up = half + 18 + k, down = half + max(18, held.under + 10) + k, foot: CGFloat = 26
    func skill(_ id: String, _ what: Moon.What, _ x: CGFloat, _ y: CGFloat, _ side: Edge) { all.append(Moon(id: id, what: what, box: CGRect(x: c.x + x - k / 2, y: c.y + y - k / 2, width: k, height: k), side: side)) }
    let pin = Moon.What.pin(!desk.isPinned(held.session)), chat = OneApp.shared.canOpen, above = c.y - up - foot > 0, below = c.y + down + foot < z.height
    // (beside each other where one of the two has no room: past the last button of a column that goes that way)
    let low = max(down, both ? (all.map(\.box.maxY).max() ?? 0) - c.y + 14 + k / 2 : 0), high = max(up, both ? c.y - (all.map(\.box.minY).min() ?? 0) + 14 + k / 2 : 0)
    if above, below { skill("pin", pin, 0, k / 2 - up, .top); if chat { skill("open", .open, 0, down - k / 2, .bottom) } }
    else if above { skill("pin", pin, -40, k / 2 - high, .top); if chat { skill("open", .open, 40, k / 2 - high, .top) } }
    else { skill("pin", pin, -40, low - k / 2, .bottom); if chat { skill("open", .open, 40, low - k / 2, .bottom) } }
    return (c, all)
  }
  private func near(_ f: CGPoint, _ all: [Moon]) -> Moon? { all.first { $0.box.insetBy(dx: -4, dy: -4).contains(f) } ?? all.filter { !$0.isPlace && hypot($0.box.midX - f.x, $0.box.midY - f.y) < Hand.skill }.first }
  private func choose(_ m: Moon) {
    let s = held.session
    desk.letGo()
    switch m.what {
    case .spot(let p): desk.corner.look(p.session)
    case .open: OneApp.shared.open(s.chat)
    case .pin(let on): withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { desk.pin(s, on) }
    }
  }
  private func face(_ s: Session) -> some View {
    let mood = Mood(s), out: CGFloat = held.under > 0 ? -8 : -5
    return FaceView(desk.face(s), size: held.size).background { Circle().fill(T.page).padding(out) }
      .overlay { if mood == .works { Comet(T.works, width: held.under > 0 ? 3 : 2.5).padding(out) } else { Circle().strokeBorder(mood == .needs ? T.needs : T.ink(0.3), lineWidth: held.under > 0 ? 3 : 2.5).padding(out) } }.contentShape(Circle())
  }
  @ViewBuilder private func one(_ m: Moon, _ on: Bool) -> some View {
    switch m.what {
    case .spot(let p): place(p, m, on)
    case .open: skill("arrow.up.right", L("เปิดแชท", "Open chat"), m, on)
    case .pin(let to): skill(to ? "pin.fill" : "pin.slash.fill", to ? L("ปักหมุด", "Pin") : L("เลิกปัก", "Unpin"), m, on)
    }
  }
  /// its computer's sign in a ring of what goes on there, and beside it which worktree on which computer
  private func place(_ p: Spot, _ m: Moon, _ on: Bool) -> some View {
    let mood = Mood(p.session), here = p.id == held.session.id, size = m.box.height, ends = m.side == .leading
    return HStack(spacing: 9) {
      if ends { words(p, on, .trailing) }
      Circle().fill(LinearGradient(colors: [T.moonTop, T.moonLow], startPoint: .top, endPoint: .bottom)).padding(4).overlay { Image(systemName: p.symbol).font(.system(size: size * 0.33)).foregroundStyle(T.text) }
        .overlay { if mood == .works { SpinArc(mood.ink, width: 2.5, part: 0.7, seconds: 1.6).padding(4) } else { Circle().strokeBorder(mood.ink, lineWidth: 2.5).padding(4) } }
        .overlay(alignment: .bottomTrailing) { if p.isJob { Image(systemName: "arrow.triangle.branch").font(.system(size: 8.5, weight: .bold)).foregroundStyle(T.onText).frame(width: 17, height: 17).background(here ? T.works : T.text2, in: .circle).overlay(Circle().strokeBorder(on ? T.text : T.float, lineWidth: 2).padding(-1.5)) } }
        .frame(width: size, height: size)
      if !ends { words(p, on, .leading) }
    }
    .frame(width: m.box.width, height: size).background(on ? T.text : T.float, in: .capsule).overlay(Capsule().strokeBorder(here && !on ? T.ink(0.45) : T.ink(0.18), lineWidth: 1))
    .scaleEffect(on ? 1.07 : 1, anchor: ends ? .trailing : .leading).shadow(color: .black.opacity(on ? 0.5 : 0.35), radius: on ? 18 : 10, y: 4).animation(.easeOut(duration: 0.12), value: on)
    .contentShape(Capsule()).accessibilityElement(children: .ignore).accessibilityLabel("\(p.words), \(p.about)")
  }
  private func words(_ p: Spot, _ on: Bool, _ side: HorizontalAlignment) -> some View {
    VStack(alignment: side, spacing: 0) { Txt(p.what, .small.weight(.semibold), on ? T.onText : T.text).lineLimit(1); Txt(p.at, .small, on ? T.onText.opacity(0.65) : T.text2).lineLimit(1) }
      .frame(maxWidth: .infinity, alignment: side == .leading ? .leading : .trailing).padding(side == .leading ? .trailing : .leading, 16)
  }
  private func skill(_ symbol: String, _ words: String, _ m: Moon, _ on: Bool) -> some View {
    Circle().fill(on ? T.accent : T.text).frame(width: m.box.width, height: m.box.width).overlay { Image(systemName: symbol).font(.system(size: m.box.width * 0.36, weight: .semibold)).foregroundStyle(on ? .white : T.onText) }
      .scaleEffect(on ? 1.16 : 1).shadow(color: .black.opacity(0.35), radius: 10, y: 4).animation(.easeOut(duration: 0.12), value: on)
      .overlay(alignment: m.side == .top ? .top : .bottom) { Txt(words, .small.weight(.semibold), T.text).lineLimit(1).fixedSize().padding(.horizontal, 7).padding(.vertical, 1).background(T.page.opacity(0.8), in: .capsule).offset(y: m.side == .top ? (on ? -26 : -22) : (on ? 26 : 22)) }
      .contentShape(Circle()).accessibilityElement(children: .ignore).accessibilityLabel(words)
  }
  /// What the place under the finger said last, before one goes there. It stands above them all, where no hand covers it, and does not move with the finger;
  /// below them only when there is no room above
  private func glance(_ p: Spot, _ all: CGRect, _ c: CGPoint, _ z: CGSize) -> some View {
    let w: CGFloat = min(360, z.width - 32), words = desk.glances[p.id], x = min(max(all.midX, w / 2 + 16), z.width - w / 2 - 16), above = all.minY - 76, y = above > 44 ? above : min(all.maxY + 76, z.height - 50)
    return VStack(alignment: .leading, spacing: 3) {
      Txt(words ?? L("กำลังอ่าน", "Reading"), .row, words == nil ? T.onText.opacity(0.55) : T.onText).lineLimit(2).fixedSize(horizontal: false, vertical: true)
      HStack(spacing: 6) { Circle().fill(Mood(p.session).ink).frame(width: 8, height: 8); Txt([p.what, p.at, Mood(p.session).words].joined(separator: " · "), .small, T.onText.opacity(0.65)).lineLimit(1).truncationMode(.middle) }
    }.padding(.horizontal, 18).padding(.vertical, 12).frame(width: w, alignment: .leading).background(T.text, in: .rect(cornerRadius: 22, style: .continuous)).shadow(color: .black.opacity(0.4), radius: 20, y: 8).position(x: x, y: y)
      .task(id: p.id) { await desk.glance(p.session) }
  }
}
extension Moon { fileprivate var isPlace: Bool { if case .spot = what { true } else { false } } }

// ── how one holds ──

extension View {
  /// face: how large the face in this view is. x, y: where its middle stands in it; nil: in the middle. under: so much of its words stands below it
  func holds(_ desk: Desk, _ s: Session, face: CGFloat, x: CGFloat? = nil, y: CGFloat? = nil, under: CGFloat = 0) -> some View { modifier(Holds(desk: desk, s: s, face: face, x: x, y: y, under: under)) }
  /// the look of a button that can be held, too
  func holdable() -> some View { buttonStyle(Tapped()) }
}

/// An ordinary button has the finger from the moment it comes down, and a hold never begins on it. This one asks for it only when it goes up again
private struct Tapped: PrimitiveButtonStyle {
  func makeBody(configuration c: Configuration) -> some View { c.label.contentShape(Rectangle()).onTapGesture { c.trigger() }.accessibilityAction { c.trigger() } }
}

private struct Holds: ViewModifier {
  let desk: Desk, s: Session, face: CGFloat, x: CGFloat?, y: CGFloat?, under: CGFloat
  @State private var size = CGSize.zero
  private func begins(_ here: CGPoint, _ there: CGPoint) { desk.hold(s, at: CGPoint(x: there.x - here.x + (x ?? size.width / 2), y: there.y - here.y + (y ?? size.height / 2)), size: face, under: under) }
  func body(content: Content) -> some View {
    let spots = desk.spots(of: s)
    content.onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
      .gesture(Press { state, here, there in
        switch state {
        case .began: begins(here, there)
        case .changed: desk.drag(there)
        case .ended: desk.lift()
        default: desk.letGo()
        }
      })
      #if os(macOS)
      .overlay { RightClick { here, there in begins(here, there); desk.lift() } }
      #endif
      // (without a finger: the same things by name)
      .accessibilityActions {
        ForEach(spots.count > 1 ? spots : []) { p in Button(p.words) { desk.look(p.session) } }
        Button(desk.isPinned(s) ? L("เลิกปักหมุด", "Unpin") : L("ปักหมุดไว้ด้านบน", "Pin to the top")) { desk.pin(s, !desk.isPinned(s)) }
        if OneApp.shared.canOpen { Button(L("เปิดแชทใน Oracle One", "Open its chat in Oracle One")) { OneApp.shared.open(s.chat) } }
      }
  }
}

#if os(iOS)
/// a long press that goes on as a drag. UIKit's own: a list that scrolls keeps its finger, and gives it up once the press has begun
private struct Press: UIGestureRecognizerRepresentable {
  let then: (UIGestureRecognizer.State, _ here: CGPoint, _ there: CGPoint) -> Void
  func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer { let r = UILongPressGestureRecognizer(); r.minimumPressDuration = 0.32; r.allowableMovement = 12; return r }
  func handleUIGestureRecognizerAction(_ r: UILongPressGestureRecognizer, context: Context) { then(r.state, context.converter.localLocation, context.converter.location(in: .named(Desk.space))) }
}
#else
/// the same with the left button of a mouse
private struct Press: NSGestureRecognizerRepresentable {
  let then: (NSGestureRecognizer.State, _ here: CGPoint, _ there: CGPoint) -> Void
  func makeNSGestureRecognizer(context: Context) -> NSPressGestureRecognizer { let r = NSPressGestureRecognizer(); r.minimumPressDuration = 0.32; r.allowableMovement = 8; return r }
  func handleNSGestureRecognizerAction(_ r: NSPressGestureRecognizer, context: Context) { then(r.state, context.converter.localLocation, context.converter.location(in: .named(Desk.space))) }
}
/// the right button only: every other click goes through to what lies below
private struct RightClick: NSViewRepresentable {
  let then: (_ here: CGPoint, _ there: CGPoint) -> Void
  final class Catcher: NSView {
    var then: (CGPoint, CGPoint) -> Void = { _, _ in }
    override var isFlipped: Bool { true }
    override func hitTest(_ p: NSPoint) -> NSView? {
      guard let e = NSApp.currentEvent, e.type == .rightMouseDown || (e.type == .leftMouseDown && e.modifierFlags.contains(.control)) else { return nil }
      return super.hitTest(p)
    }
    override func rightMouseDown(with e: NSEvent) { tell(e) }
    override func mouseDown(with e: NSEvent) { tell(e) }
    private func tell(_ e: NSEvent) { if let w = window, let c = w.contentView { let p = e.locationInWindow; then(convert(p, from: nil), CGPoint(x: p.x, y: c.bounds.height - p.y)) } }
  }
  func makeNSView(context: Context) -> Catcher { let v = Catcher(); v.then = then; return v }
  func updateNSView(_ v: Catcher, context: Context) { v.then = then }
}
#endif
