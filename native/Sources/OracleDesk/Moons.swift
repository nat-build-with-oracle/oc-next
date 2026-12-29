import OracleCore
import OracleKit
import SwiftUI

/// Somebody who is in several places is held: every computer and worktree comes out as a moon round the face, and above them what one can do. A finger that is down
/// already goes to the one it wants and lifts there; one that only held and let go chooses with a second tap
struct Held: Equatable {
  let session: Session
  /// its face, in the window
  let at: CGPoint
  var finger: CGPoint?
  /// the finger is up again, or it was a click: they stay until one is chosen
  var stays = false
  var hasMoved = false
  /// what the finger, or the pointer, is over
  var over: String?
}

/// a round place in the ring: another place of the oracle, or something to do
private struct Moon: Identifiable {
  enum What { case spot(Spot), look, open, tell(Int), pin(Bool) }
  let id: String, what: What, at: CGPoint, size: CGFloat
  /// where its name stands, and how long that may be (nothing: only the line over the ring tells it)
  var side = Edge.bottom, wide: CGFloat = 0
}

extension Hand {
  #if os(macOS)
  static let ring: CGFloat = 196, moon: CGFloat = 56, planet: CGFloat = 116, small: CGFloat = 13, line: CGFloat = 21
  #else
  static let ring: CGFloat = 250, moon: CGFloat = 66, planet: CGFloat = 148, small: CGFloat = 15, line: CGFloat = 27
  #endif
}

struct Moons: View {
  let desk: Desk, held: Held
  @State private var out = false
  var body: some View {
    GeometryReader { g in
      let s = held.session, spots = desk.spots(of: s), r = min(Hand.ring, (g.size.width - 150) / 2, (g.size.height - 290) / 2), names = Self.names(spots.count, r, g.size.width), c = CGPoint(x: g.size.width / 2, y: g.size.height / 2 + 16), all = moons(spots, c, r, names)
      ZStack {
        ZStack { Rectangle().fill(.ultraThinMaterial); Rectangle().fill(T.dim) }.ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
        Button { desk.letGo() } label: { Color.clear.contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityHidden(true)
        Circle().strokeBorder(T.ink(0.16), lineWidth: 1.5).frame(width: r * 2, height: r * 2).scaleEffect(out ? 1 : 0.4).opacity(out ? 1 : 0).position(c).allowsHitTesting(false)
        // (the face leaves its place on the page and grows)
        planet(s, spots.count, r).scaleEffect(out ? 1 : 0.5).position(x: out ? c.x : held.at.x, y: out ? c.y : held.at.y).allowsHitTesting(false)
        ForEach(Array(all.enumerated()), id: \.element.id) { i, m in
          let on = held.over == m.id
          Button { choose(m) } label: { one(m, on) }.buttonStyle(.plain).hand().onHover { if held.stays { desk.hover($0 ? m.id : nil) } }
            .scaleEffect(out ? 1 : 0.3).position(x: out ? m.at.x : held.at.x, y: out ? m.at.y : held.at.y).opacity(out ? 1 : 0)
            .animation(Motion.isLess ? nil : .spring(duration: 0.36, bounce: 0.3).delay(Double(i) * 0.012), value: out).zIndex(on ? 1 : 0)
        }
        if let m = all.first(where: { $0.id == held.over }), case .spot(let p) = m.what { glance(p, c, r, g.size).allowsHitTesting(false) }
      }
      .onAppear { withAnimation(Motion.isLess ? nil : .spring(duration: 0.36, bounce: 0.18)) { out = true } }
      .onChange(of: held.finger) { if let f = held.finger { desk.hover(near(f, all)?.id) } }
      .onChange(of: held.stays) { if held.stays, held.hasMoved { if let m = all.first(where: { $0.id == held.over }) { choose(m) } } }
      .background { Button("") { desk.letGo() }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) }
    }
    .accessibilityAddTraits(.isModal).sensoryFeedback(.impact(weight: .medium), trigger: out).sensoryFeedback(.selection, trigger: held.over)
  }
  /// How long a name beside a moon may be. Up to six moons have theirs below; more of them stand so close that those on the left and right have it outside the ring
  private static func names(_ n: Int, _ r: CGFloat, _ w: CGFloat) -> CGFloat { n > 6 ? max(0, min(160, w / 2 - r - Hand.moon / 2 - 18)) : 0 }
  /// so many places in a bow below the face, from the right to the left: the small moons on the face at work stand at the same angles
  static func angles(_ n: Int) -> [Double] { let step = n > 1 ? min(46, 196 / Double(n - 1)) : 0; return (0..<n).map { 90 - step * Double(n - 1) / 2 + step * Double($0) } }
  /// The places begin on the right and go round below the face; what one can do stands above it. Every one keeps its place as long as the oracle has the same places
  private func moons(_ spots: [Spot], _ c: CGPoint, _ r: CGFloat, _ names: CGFloat) -> [Moon] {
    func at(_ degrees: Double) -> CGPoint { let a: Double = degrees * .pi / 180; return CGPoint(x: c.x + r * CGFloat(cos(a)), y: c.y + r * CGFloat(sin(a))) }
    var all: [Moon] = []
    let n = spots.count
    if n > 1 {
      let bow = Self.angles(n), step = bow[1] - bow[0]
      // two that stand side by side never touch
      let apart: CGFloat = 2 * r * CGFloat(sin(step * .pi / 360)), size: CGFloat = min(Hand.moon, apart - 8)
      for (i, p) in spots.enumerated() {
        let m = at(bow[i]), beside = n > 6 && abs(m.x - c.x) > r / 2
        all.append(Moon(id: "spot:" + p.id, what: .spot(p), at: m, size: size, side: !beside ? .bottom : m.x > c.x ? .trailing : .leading, wide: beside ? (names < 50 ? 0 : names) : apart < 60 ? 0 : min(150, apart - 14)))
      }
    }
    let small: CGFloat = Hand.moon - 6
    // (the first of them, at the left, is the one that is there longest; all four keep their places)
    if OneApp.shared.canOpen { all.append(Moon(id: "open", what: .open, at: at(-30), size: small)) }
    if n > 1 { all.append(Moon(id: "tell", what: .tell(n), at: at(-70), size: small)) }
    all.append(Moon(id: "look", what: .look, at: at(-110), size: small))
    all.append(Moon(id: "pin", what: .pin(!desk.isPinned(held.session)), at: at(-150), size: small))
    return all
  }
  private func far(_ m: Moon, _ f: CGPoint) -> CGFloat { hypot(m.at.x - f.x, m.at.y - f.y) }
  private func near(_ f: CGPoint, _ all: [Moon]) -> Moon? { all.filter { far($0, f) < $0.size / 2 + 24 }.min { far($0, f) < far($1, f) } }
  private func choose(_ m: Moon) {
    let s = held.session
    desk.letGo()
    switch m.what {
    case .spot(let p): desk.read(p.session)
    case .look: desk.read(s)
    case .open: OneApp.shared.open(s.chat)
    case .tell: desk.callAll(s)
    case .pin(let on): withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { desk.pin(s, on) }
    }
  }
  private func planet(_ s: Session, _ n: Int, _ r: CGFloat) -> some View {
    let size = min(Hand.planet, r * 0.72), mood = Mood(s)
    return FaceView(desk.face(s), size: size).background { Circle().fill(T.page).padding(-12) }.overlay { if mood == .works { Comet(T.works, width: 4.5).padding(-12) } else { Circle().strokeBorder(mood == .needs ? T.needs : T.ink(0.25), lineWidth: 3).padding(-12) } }
      .shadow(color: mood.ink.opacity(0.35), radius: 46)
      .overlay(alignment: .bottom) { VStack(spacing: 0) { Txt(desk.names[s.id] ?? s.soul, .crew, T.text).lineLimit(1); if r > 150 { Txt(L("\(n) ที่", "\(n) places"), .small, T.text2) } }.fixedSize().offset(y: r > 150 ? 70 : 44) }
  }
  @ViewBuilder private func one(_ m: Moon, _ on: Bool) -> some View {
    switch m.what {
    case .spot(let p):
      let mood = Mood(p.session), here = p.id == held.session.id
      Circle().fill(LinearGradient(colors: [T.moonTop, T.moonLow], startPoint: .top, endPoint: .bottom)).frame(width: m.size, height: m.size)
        .overlay { Image(systemName: p.symbol).font(.system(size: m.size * 0.34)).foregroundStyle(T.text) }
        .overlay { Circle().strokeBorder(on ? T.text : mood.ink, lineWidth: on ? 3 : 2.5); if mood == .works, !on { SpinArc(mood.ink, width: 2.5, part: 0.6, seconds: 1.8) } }
        .overlay(alignment: .bottomTrailing) { if p.isJob { Image(systemName: "arrow.triangle.branch").font(.system(size: 9.5, weight: .bold)).foregroundStyle(T.onText).frame(width: 19, height: 19).background(on || here ? T.works : T.text2, in: .circle).overlay(Circle().strokeBorder(T.page, lineWidth: 2).padding(-1.5)) } }
        .scaleEffect(on ? 1.28 : 1).shadow(color: on ? mood.ink.opacity(0.7) : .black.opacity(0.35), radius: on ? 20 : 9, y: on ? 0 : 4).animation(.easeOut(duration: 0.12), value: on)
        .overlay { if m.wide > 0 { name(p, m, on) } }
        .contentShape(Circle()).accessibilityElement(children: .ignore).accessibilityLabel("\(p.words), \(p.about)")
    case .look: skill("eye", L("ดูที่นี่", "Look here"), m, on)
    case .open: skill("arrow.up.right", L("เปิดแชท", "Open chat"), m, on)
    case .tell(let n): skill("megaphone.fill", L("บอกทั้ง \(n) ที่", "Tell all \(n)"), m, on)
    case .pin(let to): skill(to ? "pin.fill" : "pin.slash.fill", to ? L("ปักหมุด", "Pin") : L("เลิกปัก", "Unpin"), m, on)
    }
  }
  private func name(_ p: Spot, _ m: Moon, _ on: Bool) -> some View {
    let w = m.wide, away = m.size / 2 + (on ? 14 : 5)
    return VStack(alignment: m.side == .trailing ? .leading : m.side == .leading ? .trailing : .center, spacing: 0) { Txt(p.what, .small.weight(on ? .bold : .semibold), T.text).lineLimit(1); Txt(p.at, .small, T.text2).lineLimit(1) }
      .frame(width: w, height: 36, alignment: m.side == .trailing ? .leading : m.side == .leading ? .trailing : .center)
      .offset(x: m.side == .trailing ? away + 4 + w / 2 : m.side == .leading ? -away - 4 - w / 2 : 0, y: m.side == .bottom ? away + 18 : 0)
  }
  private func skill(_ symbol: String, _ words: String, _ m: Moon, _ on: Bool) -> some View {
    Circle().fill(on ? T.accent : T.text).frame(width: m.size, height: m.size).overlay { Image(systemName: symbol).font(.system(size: m.size * 0.36, weight: .semibold)).foregroundStyle(on ? .white : T.onText) }
      .scaleEffect(on ? 1.16 : 1).shadow(color: .black.opacity(0.35), radius: 10, y: 4).animation(.easeOut(duration: 0.12), value: on)
      .overlay(alignment: .top) { Txt(words, .small.weight(.semibold), T.text).lineLimit(1).fixedSize().offset(y: on ? -30 : -24) }.contentShape(Circle()).accessibilityElement(children: .ignore).accessibilityLabel(words)
  }
  /// What the place under the finger said last, before one goes there. It stands over the ring, where no hand covers it, and does not move with the finger;
  /// under the ring only when there is no room above
  private func glance(_ p: Spot, _ c: CGPoint, _ r: CGFloat, _ z: CGSize) -> some View {
    let w: CGFloat = min(340, z.width - 32), words = desk.glances[p.id], x = min(max(c.x, w / 2 + 16), z.width - w / 2 - 16), above = c.y - r - 96, y = above > 44 ? above : c.y + r + 118
    return VStack(alignment: .leading, spacing: 3) {
      Txt(words ?? L("กำลังอ่าน", "Reading"), .row, words == nil ? T.onText.opacity(0.55) : T.onText).lineLimit(2).fixedSize(horizontal: false, vertical: true)
      HStack(spacing: 6) { Circle().fill(Mood(p.session).ink).frame(width: 8, height: 8); Txt([p.what, p.at, Mood(p.session).words].joined(separator: " · "), .small, T.onText.opacity(0.65)).lineLimit(1).truncationMode(.middle) }
    }.padding(.horizontal, 18).padding(.vertical, 12).frame(width: w, alignment: .leading).background(T.text, in: .rect(cornerRadius: 22, style: .continuous)).shadow(color: .black.opacity(0.4), radius: 20, y: 8).position(x: x, y: y)
      .task(id: p.id) { await desk.glance(p.session) }
  }
}

// ── how one holds ──

extension View {
  /// face: from the top of this view to the middle of the face in it; nil: its own middle
  func holds(_ desk: Desk, _ s: Session, face: CGFloat? = nil) -> some View { modifier(Holds(desk: desk, s: s, face: face)) }
  /// a computer or a team that is held: one message to everybody in it
  func calls(_ desk: Desk, _ m: Machine, _ c: Crew? = nil) -> some View { modifier(Calls(isEmpty: (c?.sessions ?? m.sessions).isEmpty) { desk.call(m, c) }) }
  func calls(_ desk: Desk, _ w: Work) -> some View { modifier(Calls(isEmpty: w.all.isEmpty) { desk.call(w) }) }
  /// the look of a button that can be held, too
  func holdable() -> some View { buttonStyle(Tapped()) }
}

/// An ordinary button has the finger from the moment it comes down, and a hold never begins on it. This one asks for it only when it goes up again
private struct Tapped: PrimitiveButtonStyle {
  func makeBody(configuration c: Configuration) -> some View { c.label.contentShape(Rectangle()).onTapGesture { c.trigger() }.accessibilityAction { c.trigger() } }
}

private struct Holds: ViewModifier {
  let desk: Desk, s: Session, face: CGFloat?
  @State private var size = CGSize.zero
  private func begins(_ here: CGPoint, _ there: CGPoint) { desk.hold(s, at: CGPoint(x: there.x - here.x + size.width / 2, y: there.y - here.y + (face ?? size.height / 2))) }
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
        if spots.count > 1 { Button(L("ส่งข้อความถึงทุกที่ของมัน", "Message all its places")) { desk.callAll(s) } }
        Button(desk.isPinned(s) ? L("เลิกปักหมุด", "Unpin") : L("ปักหมุดไว้ด้านบน", "Pin to the top")) { desk.pin(s, !desk.isPinned(s)) }
        if OneApp.shared.canOpen { Button(L("เปิดแชทใน Oracle One", "Open its chat in Oracle One")) { OneApp.shared.open(s.chat) } }
      }
  }
}

private struct Calls: ViewModifier {
  let isEmpty: Bool, call: () -> Void
  func body(content: Content) -> some View {
    if isEmpty { content } else {
      content.gesture(Press { state, _, _ in if state == .began { call() } })
        #if os(macOS)
        .overlay { RightClick { _, _ in call() } }
        #endif
        .accessibilityAction(named: L("ส่งถึงทุกคนที่นี่", "Message everybody here")) { call() }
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
