import OracleCore
import OracleKit
import SwiftUI

// How one holds somebody, with a finger or with the left button of a mouse: an oracle brings out its satellites (Satellites.swift), a computer or a team the megaphone. The right button
// brings the menu of an oracle as a list (OracleMenu.swift).

extension View {
  /// from: what it is that is pressed, and so where the menu stands
  /// alone: it is one of its places, pressed by its own name; atSide: it is a face at a side, that can be carried anywhere
  func holds(_ desk: Desk, _ s: Session, from: OracleMenu.From = .row, alone: Bool = false, atSide: Bool = false, draws: Drawing? = nil) -> some View { modifier(Holds(desk: desk, s: s, from: from, alone: alone, atSide: atSide, drawing: draws)) }
  /// a computer or a team that is held: one message to everybody in it
  func calls(_ desk: Desk, _ m: Machine, _ c: Crew? = nil) -> some View { modifier(Calls(desk: desk, all: c?.sessions ?? m.sessions, title: c.map { L("\(desk.called($0).name) บน \(m.id)", "\(desk.called($0).name) on \(m.id)") } ?? m.id) { desk.call(m, c) }) }
  func calls(_ desk: Desk) -> some View { modifier(Calls(desk: desk, all: desk.machines.flatMap(\.sessions), title: Desk.everywhere) { desk.callEverybody() }) }
  func calls(_ desk: Desk, _ w: Work) -> some View { modifier(Calls(desk: desk, all: w.sessions, title: w.name) { desk.call(w) }) }
  /// the look of a button that can be held, too
  func holdable() -> some View { buttonStyle(Tapped()) }
}

/// An ordinary button has the finger from the moment it comes down, and a hold never begins on it. This one asks for it only when it goes up again
private struct Tapped: PrimitiveButtonStyle {
  func makeBody(configuration c: Configuration) -> some View { Drawn(c: c) }
  private struct Drawn: View {
    let c: Configuration
    @Environment(\.held) private var held
    var body: some View {
      c.label.contentShape(Rectangle())
        #if os(macOS)
        .modifier(Inner(held: held))
        #endif
        .onTapGesture { c.trigger() }.accessibilityAction { c.trigger() }
    }
  }
}
/// What a hold on a button does. On a Mac it listens inside of the button: of two that listen on one thing the inner one comes first, and a tap outside of it gives up only after three
/// quarters of a second. So a hold begins after a third of a second, and a mouse that is up before is a click, as ever
struct Hold {
  var isOn = true
  let then: (Press.Stage, _ here: CGPoint, _ there: CGPoint) -> Void
}
extension EnvironmentValues { @Entry var held: Hold? = nil }
#if os(macOS)
private struct Inner: ViewModifier {
  let held: Hold?
  @ViewBuilder func body(content: Content) -> some View { if let held { content.gesture(Press(isOn: held.isOn, then: held.then)) } else { content } }
}
#endif
extension View {
  /// for a button that is `holdable`; bare: for anything else that listens to nothing but this
  @ViewBuilder func held(bare: Bool = false, isOn: Bool = true, second: ((CGPoint) -> Bool)? = nil, _ then: @escaping (Press.Stage, _ here: CGPoint, _ there: CGPoint) -> Void) -> some View {
    #if os(macOS)
    if bare { gesture(Press(isOn: isOn, then: then)) } else { environment(\.held, Hold(isOn: isOn, then: then)) }
    #else
    gesture(Press(isOn: isOn, second: second, then: then))
    #endif
  }
}

/// When a finger that is drawn over somebody takes it along. rested: after a blink, and sideways, because a swipe moves the page or the row it is in. atOnce: in every direction, where nothing could be moved by that
/// swipe; off: up or down at once, for sideways the row goes (Nat, 1 Jan 2027: a pin did not come along unless the finger had waited first)
enum Drawing { case rested, atOnce, off }

private struct Holds: ViewModifier {
  let desk: Desk, s: Session, from: OracleMenu.From, alone: Bool, atSide: Bool
  var drawing: Drawing?
  @State private var size = CGSize.zero
  #if os(macOS)
  @Environment(\.draws) private var draws
  #endif
  /// here: on it, there: in the window. So its box is known without asking for it at every turn of the wheel
  private func begins(_ here: CGPoint, _ there: CGPoint, _ look: OracleMenu.Look) { desk.openMenu(s, from: from, box: CGRect(origin: CGPoint(x: there.x - here.x, y: there.y - here.y), size: size), at: there, look: look) }
  /// A face at a side is carried by the mouse that is down on it, and that one does its hold, too (Sides.swift). Two that listen for a press on one face wait for each other, and neither begins
  private var listens: Bool {
    #if os(macOS)
    !atSide
    #else
    true
    #endif
  }
  func body(content: Content) -> some View {
    content.onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
      .held(bare: from == .card, isOn: listens, second: from == .card ? nil : { desk.pairs(s, alone: alone, at: $0) }) { state, here, there in
        // (always its menu, at how many places it may be: they stand in it, each with the state it is in)
        switch state {
        // (the head of a card goes to a side by itself, drawn or by its menu)
        case .began:
          if from != .card, desk.taking.hasPaired || desk.pairs(s, alone: alone, at: there) { break }
          if from != .card { desk.holds(s, alone: alone, at: there) }
          begins(here, there, .ring)
        case .changed: if !desk.takes(there) { desk.menu.drag(there) }
        case .ended: if !desk.letsGo(), let id = desk.menu.lift() { desk.chooses(id) }
        default: desk.taking.ends(); desk.menu.close()
        }
      }
      #if os(macOS)
      // (a mouse need not wait. A face at a side is carried by it already, to another place there: that one is held first. The head of a card takes the card along)
      .gesture(Pull(isOn: !atSide) { r, there in
        if from == .card { draws?.takes(r); return }
        switch r.state {
        case .began: if desk.taking.held == nil, !desk.menu.isOpen { desk.holds(s, alone: alone, at: there, goes: true) }
        case .changed: _ = desk.takes(there)
        case .ended: _ = desk.letsGo()
        default: desk.taking.ends()
        }
      })
      // (also with the press that brings this window to the front: it often stands beside another app)
      .allowsWindowActivationEvents(true)
      // (the right button works like a finger, too: held down, taken to a line and let go there)
      .overlay { RightClick({ begins($0, $1, .list) }, moves: desk.menu.drag) { if let id = desk.menu.lift() { desk.chooses(id) } } }
      #endif
      #if os(iOS)
      // (A face is drawn off at once, too, without waiting for its menu: a tap opens it, a pull takes it to a side or to the pins, a hold brings what one can do)
      .gesture(Pull(isOn: (from == .face || drawing != nil) && !atSide, drawing: drawing ?? .rested) { state, there in
        switch state {
        case .began: if desk.taking.hasPaired || desk.pairs(s, alone: alone, at: there) { break }; if desk.taking.held == nil, !desk.menu.isOpen { desk.holds(s, alone: alone, at: there, goes: true) }
        case .changed: if desk.taking.goes { _ = desk.takes(there) }
        case .ended: if desk.taking.goes { _ = desk.letsGo() }
        default: desk.taking.ends()
        }
      })
      #endif
      // (without a finger: the same things by name)
      .accessibilityActions {
        let spots = desk.spots(of: s)
        ForEach(spots.count > 1 ? spots : []) { p in Button(p.words) { desk.look(p.session) } }
        if spots.count > 1 { Button(L("ส่งข้อความถึงทุกที่ของมัน", "Message all its places")) { desk.callAll(s) } }
        if desk.fitsTwo, from != .card { Button(L("เปิดซ้าย", "Open left")) { desk.opens(s, at: .left, alone: alone) }; Button(L("เปิดขวา", "Open right")) { desk.opens(s, at: .right, alone: alone) } }
        Button(desk.isPinned(s) ? L("เลิกปักหมุด", "Unpin") : L("ปักหมุดไว้ด้านบน", "Pin to the top")) { desk.pin(s, !desk.isPinned(s)) }
        if desk.canSleep(s) { Button(Resting.sleep) { desk.letSleep(s) } } else if s.isAsleep { Button(Resting.wake) { desk.wake(s) } }
        Button(L("เมนู", "Menu")) { let c = CGPoint(x: 200, y: 200); desk.openMenu(s, from: from == .face ? .row : from, box: .zero, at: c); _ = desk.menu.lift() }
        if Sister.one.canOpen { Button(L("เปิดแชทใน Oracle One", "Open its chat in Oracle One")) { Sister.one.open(s.chat) } }
      }
  }
}

private struct Calls: ViewModifier {
  let desk: Desk, all: [Session], title: String, call: () -> Void
  func body(content: Content) -> some View {
    if all.isEmpty { content } else {
      content.held { state, _, _ in if state == .began { call() } }
        // (a finger has the second line on the card that comes up: HornCard)
        #if os(macOS)
        .contextMenu { CallMenu(desk: desk, all: all, title: title, call: call) }
        #endif
        .accessibilityAction(named: L("ให้ตัวที่ว่างหลับ", "Let the free ones sleep")) { desk.ask(many: all, title) }
        .accessibilityAction(named: L("ส่งถึงทุกคนที่นี่", "Message everybody here")) { call() }
    }
  }
}

#if os(iOS)
/// a long press that goes on as a drag. UIKit's own: a list that scrolls keeps its finger, and gives it up once the press has begun
struct Press: UIGestureRecognizerRepresentable {
  typealias Stage = UIGestureRecognizer.State
  var isOn = true
  /// a finger has lain here as long as a hold takes
  var second: ((CGPoint) -> Bool)?
  let then: (Stage, _ here: CGPoint, _ there: CGPoint) -> Void
  /// Two fingers on two faces hold both: the first one that has begun would else end the other. (Under one finger it stays as it was: of a row and what is in it only one is held)
  final class Way: NSObject, UIGestureRecognizerDelegate {
    var second: ((CGPoint) -> Bool)?
    private weak var touch: UITouch?
    private var from = CGPoint.zero
    /// all that have had a finger on them
    private static let all = NSHashTable<Way>.weakObjects()
    /// who else has a finger lying still on them, in the moment this one begins
    private var others: [Way] = []
    private func lies(_ t: UITouch) -> CGPoint? {
      guard [.began, .moved, .stationary].contains(t.phase) else { return nil }
      let p = t.location(in: nil)
      return hypot(p.x - from.x, p.y - from.y) < 14 ? p : nil
    }
    /// A second finger that came a little after the first is ended by iOS as soon as the first one holds: so it is looked for before that
    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
      let mine = g.location(in: nil)
      others = second == nil ? [] : Self.all.allObjects.filter { w in
        guard w !== self, let t = w.touch, t !== touch, let p = w.lies(t) else { return false }
        return hypot(p.x - mine.x, p.y - mine.y) > 50
      }
      return true
    }
    /// this one is held now: the others open beside it
    func hasBegun() { for w in others where w.second?(w.from) == true { break }; others = [] }
    /// (iOS ends a hold that still waits as soon as another one has begun, whoever says what: so the second finger is timed here. A finger that has gone on, or up, is none)
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive t: UITouch) -> Bool {
      guard let second, t.phase == .began else { return true }
      (touch, from) = (t, t.location(in: nil))
      Self.all.add(self)
      Task { @MainActor [weak self] in
        try? await Task.sleep(for: .milliseconds(340))
        // (the first one may be a moment behind it)
        for _ in 0..<12 {
          guard let self, let t = touch, let p = lies(t), !second(p) else { return }
          try? await Task.sleep(for: .milliseconds(80))
        }
      }
      return true
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
      guard other is UILongPressGestureRecognizer, other.delegate is Way, g.numberOfTouches > 0, other.numberOfTouches > 0 else { return false }
      let a = g.location(in: nil), b = other.location(in: nil)
      return hypot(a.x - b.x, a.y - b.y) > 50
    }
  }
  func makeCoordinator(converter: CoordinateSpaceConverter) -> Way { Way() }
  func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer { let r = UILongPressGestureRecognizer(); r.delegate = context.coordinator; context.coordinator.second = second; r.minimumPressDuration = 0.32; r.allowableMovement = 12; r.isEnabled = isOn; return r }
  func updateUIGestureRecognizer(_ r: UILongPressGestureRecognizer, context: Context) { context.coordinator.second = second; if r.isEnabled != isOn { r.isEnabled = isOn } }
  func handleUIGestureRecognizerAction(_ r: UILongPressGestureRecognizer, context: Context) {
    then(r.state, context.converter.localLocation, context.converter.location(in: .named(Desk.space)))
    if r.state == .began { context.coordinator.hasBegun() }
  }
}
/// A finger that rests for a blink and then goes sideways. One that swipes at once moves the row it is in. One that goes up or down moves the page, as ever; and the page waits until that is clear, which it is after a few points
struct Pull: UIGestureRecognizerRepresentable {
  let isOn: Bool
  var drawing = Drawing.rested
  let then: (UIGestureRecognizer.State, _ there: CGPoint) -> Void
  final class Way: NSObject, UIGestureRecognizerDelegate {
    private var down = 0.0
    var drawing = Drawing.rested
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive t: UITouch) -> Bool { down = CACurrentMediaTime(); return true }
    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
      guard let p = g as? UIPanGestureRecognizer else { return true }
      let v = p.velocity(in: p.view)
      switch drawing { case .atOnce: return true; case .off: if abs(v.y) > abs(v.x) { return true }; case .rested: break }
      // (how long it lay still: the time since it came down, less what it took for the way at the speed it has now. A slow swipe has been on its way all the time, and moves the row)
      let far = p.translation(in: p.view), still = CACurrentMediaTime() - down - hypot(far.x, far.y) / max(1, hypot(v.x, v.y))
      return still > 0.14 && abs(v.x) > abs(v.y) * 1.2
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool { other is UIPanGestureRecognizer && other.view is UIScrollView }
  }
  func makeCoordinator(converter: CoordinateSpaceConverter) -> Way { Way() }
  func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer { let r = UIPanGestureRecognizer(); context.coordinator.drawing = drawing; r.maximumNumberOfTouches = 1; r.delegate = context.coordinator; r.isEnabled = isOn; return r }
  func updateUIGestureRecognizer(_ r: UIPanGestureRecognizer, context: Context) { context.coordinator.drawing = drawing; if r.isEnabled != isOn { r.isEnabled = isOn } }
  func handleUIGestureRecognizerAction(_ r: UIPanGestureRecognizer, context: Context) { then(r.state, context.converter.location(in: .named(Desk.space))) }
}
/// the keys of a keyboard on the desk, while the menu is up
struct MenuKeys: UIViewRepresentable {
  let isOn: Bool, then: (Desk.MenuKey) -> Bool
  final class Ear: UIView {
    var isOn = true, then: (Desk.MenuKey) -> Bool = { _ in false }
    override var canBecomeFirstResponder: Bool { true }
    func listen() { if isOn, window != nil, !isFirstResponder { becomeFirstResponder() } }
    // (without a keyboard there is nothing to hear, and what is being written keeps its field)
    override func didMoveToWindow() { super.didMoveToWindow(); if Hand.hasKeys { Task { @MainActor [weak self] in self?.listen() } } }
    override func pressesBegan(_ all: Set<UIPress>, with e: UIPressesEvent?) {
      for p in all { if let k = p.key, k.modifierFlags.isDisjoint(with: [.command, .control, .alternate]), let what = Self.key(k), then(what) { return } }
      super.pressesBegan(all, with: e)
    }
    private static func key(_ k: UIKey) -> Desk.MenuKey? {
      switch k.keyCode {
      case .keyboardUpArrow: .up
      case .keyboardDownArrow: .down
      case .keyboardLeftArrow: .left
      case .keyboardRightArrow: .right
      case .keyboardReturnOrEnter, .keypadEnter: .take
      case .keyboardEscape: .escape
      default: k.characters.count == 1 ? k.characters.first.map(Desk.MenuKey.letter) : nil
      }
    }
  }
  func makeUIView(context: Context) -> Ear { let v = Ear(); (v.isOn, v.then) = (isOn, then); return v }
  func updateUIView(_ v: Ear, context: Context) { let was = v.isOn; (v.isOn, v.then) = (isOn, then); if isOn, !was, Hand.hasKeys { v.listen() } }
}
#else
/// the same with the left button of a mouse
struct Press: NSGestureRecognizerRepresentable {
  typealias Stage = NSGestureRecognizer.State
  var isOn = true
  let then: (Stage, _ here: CGPoint, _ there: CGPoint) -> Void
  /// (it knows when the mouse came down: a check asks how long a hold takes)
  final class Timed: NSPressGestureRecognizer {
    private var down = 0.0
    override func mouseDown(with e: NSEvent) { down = ProcessInfo.processInfo.systemUptime; super.mouseDown(with: e) }
    var far: Int { Int((ProcessInfo.processInfo.systemUptime - down) * 1000) }
  }
  func makeNSGestureRecognizer(context: Context) -> Timed { let r = Timed(); r.minimumPressDuration = 0.32; r.allowableMovement = 8; r.isEnabled = isOn; return r }
  func handleNSGestureRecognizerAction(_ r: Timed, context: Context) {
    if r.state == .began { Hand.held = r.far }
    then(r.state, context.converter.localLocation, context.converter.location(in: .named(Desk.space)))
  }
}
extension Hand {
  /// so many milliseconds the last hold took
  static var held = 0
}
/// pressed with the left button and drawn, without a wait. A press that stays where it is goes through to what lies below
struct Pull: NSGestureRecognizerRepresentable {
  let isOn: Bool
  let then: (NSPanGestureRecognizer, _ there: CGPoint) -> Void
  func makeNSGestureRecognizer(context: Context) -> NSPanGestureRecognizer { let r = NSPanGestureRecognizer(); r.buttonMask = 1; r.isEnabled = isOn; return r }
  func handleNSGestureRecognizerAction(_ r: NSPanGestureRecognizer, context: Context) { then(r, context.converter.location(in: .named(Desk.space))) }
}
/// the right button only: every other click goes through to what lies below
struct RightClick: NSViewRepresentable {
  let then: (_ here: CGPoint, _ there: CGPoint) -> Void, moves: (CGPoint) -> Void, ends: () -> Void
  init(_ then: @escaping (_ here: CGPoint, _ there: CGPoint) -> Void, moves: @escaping (CGPoint) -> Void = { _ in }, ends: @escaping () -> Void = {}) { (self.then, self.moves, self.ends) = (then, moves, ends) }
  final class Catcher: NSView {
    var then: (CGPoint, CGPoint) -> Void = { _, _ in }, moves: (CGPoint) -> Void = { _ in }, ends: () -> Void = {}
    override var isFlipped: Bool { true }
    override func hitTest(_ p: NSPoint) -> NSView? {
      guard let e = NSApp.currentEvent, e.type == .rightMouseDown || (e.type == .leftMouseDown && e.modifierFlags.contains(.control)) else { return nil }
      return super.hitTest(p)
    }
    override func rightMouseDown(with e: NSEvent) { tell(e, then) }
    override func mouseDown(with e: NSEvent) { tell(e, then) }
    override func rightMouseDragged(with e: NSEvent) { tell(e) { moves($1) } }
    override func mouseDragged(with e: NSEvent) { tell(e) { moves($1) } }
    override func rightMouseUp(with e: NSEvent) { ends() }
    override func mouseUp(with e: NSEvent) { ends() }
    private func tell(_ e: NSEvent, _ go: (CGPoint, CGPoint) -> Void) { if let w = window, let c = w.contentView { let p = e.locationInWindow; go(convert(p, from: nil), CGPoint(x: p.x, y: c.bounds.height - p.y)) } }
  }
  func makeNSView(context: Context) -> Catcher { let v = Catcher(); (v.then, v.moves, v.ends) = (then, moves, ends); return v }
  func updateNSView(_ v: Catcher, context: Context) { (v.then, v.moves, v.ends) = (then, moves, ends) }
}
/// The keys while the menu is up. It has them as a menu of macOS has them: nothing is typed into a field meanwhile, and whoever had them gets them back
struct MenuKeys: NSViewRepresentable {
  let isOn: Bool, then: (Desk.MenuKey) -> Bool
  final class Ear: NSView {
    var isOn = true, then: (Desk.MenuKey) -> Bool = { _ in false }
    private weak var before: NSResponder?
    override var acceptsFirstResponder: Bool { true }
    override func hitTest(_ p: NSPoint) -> NSView? { nil }
    func listen() {
      guard isOn, let w = window, w.firstResponder !== self else { return }
      // (a field is edited by the window's own editor: the field itself is what gets the keys back)
      if before == nil { let r = w.firstResponder; before = (r as? NSTextView).flatMap { $0.isFieldEditor ? $0.delegate as? NSResponder : nil } ?? r }
      w.makeFirstResponder(self)
    }
    override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); listen() }
    override func viewWillMove(toWindow new: NSWindow?) {
      super.viewWillMove(toWindow: new)
      if new == nil, let w = window, w.firstResponder === self { w.makeFirstResponder((before as? NSView)?.window === w ? before : nil) }
    }
    override func keyDown(with e: NSEvent) {
      guard e.modifierFlags.isDisjoint(with: [.command, .control, .option]), let k = Self.key(e), then(k) else { return super.keyDown(with: e) }
    }
    private static func key(_ e: NSEvent) -> Desk.MenuKey? {
      switch e.keyCode {
      case 126: .up
      case 125: .down
      case 123: .left
      case 124: .right
      case 36, 76: e.isARepeat ? nil : .take
      case 53: .escape
      default: e.charactersIgnoringModifiers.flatMap { $0.count == 1 ? $0.first : nil }.map(Desk.MenuKey.letter)
      }
    }
  }
  func makeNSView(context: Context) -> Ear { let v = Ear(); (v.isOn, v.then) = (isOn, then); return v }
  func updateNSView(_ v: Ear, context: Context) { let was = v.isOn; (v.isOn, v.then) = (isOn, then); if isOn, !was { v.listen() } }
}
#endif
