import OracleCore
import OracleKit
import SwiftUI

// How one holds somebody, with a finger or with the right button of a mouse. An oracle brings out its menu (OracleMenu.swift), a computer or a team the megaphone.

extension View {
  /// from: what it is that is pressed, and so where the menu stands
  /// alone: it is one of its places, pressed by its own name; atSide: it is a face at a side, that can be carried anywhere
  func holds(_ desk: Desk, _ s: Session, from: OracleMenu.From = .row, alone: Bool = false, atSide: Bool = false) -> some View { modifier(Holds(desk: desk, s: s, from: from, alone: alone, atSide: atSide)) }
  /// a computer or a team that is held: one message to everybody in it
  func calls(_ desk: Desk, _ m: Machine, _ c: Crew? = nil) -> some View { modifier(Calls(desk: desk, all: c?.sessions ?? m.sessions, title: c.map { L("\($0.session) บน \(m.id)", "\($0.session) on \(m.id)") } ?? m.id) { desk.call(m, c) }) }
  func calls(_ desk: Desk, _ w: Work) -> some View { modifier(Calls(desk: desk, all: w.sessions, title: w.name) { desk.call(w) }) }
  /// the look of a button that can be held, too
  func holdable() -> some View { buttonStyle(Tapped()) }
}

/// An ordinary button has the finger from the moment it comes down, and a hold never begins on it. This one asks for it only when it goes up again
private struct Tapped: PrimitiveButtonStyle {
  func makeBody(configuration c: Configuration) -> some View { c.label.contentShape(Rectangle()).onTapGesture { c.trigger() }.accessibilityAction { c.trigger() } }
}

private struct Holds: ViewModifier {
  let desk: Desk, s: Session, from: OracleMenu.From, alone: Bool, atSide: Bool
  @State private var size = CGSize.zero
  /// here: on it, there: in the window. So its box is known without asking for it at every turn of the wheel
  private func begins(_ here: CGPoint, _ there: CGPoint) { desk.openMenu(s, from: from, box: CGRect(origin: CGPoint(x: there.x - here.x, y: there.y - here.y), size: size), at: there) }
  func body(content: Content) -> some View {
    content.onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
      .gesture(Press { state, here, there in
        #if os(macOS)
        // (there the mouse that carries it does this, too: Sides.swift)
        if atSide { return }
        #endif
        // (in several places: they come out round the face, each with the state it is in. The menu is one of them)
        switch state {
        // (the head of a card goes to a side by itself, drawn or by its menu. Taken to the edge, the ring is gone, and the face goes along)
        case .began:
          if from != .card { desk.holds(s, alone: alone, at: there) }
          if from != .card, !alone, desk.spots(of: s).count > 1 { desk.hold(s, at: CGPoint(x: there.x - here.x + size.width / 2, y: there.y - here.y + size.height / 2)) } else { begins(here, there) }
        case .changed: if desk.takes(there) { desk.letGo() } else if desk.held != nil { desk.drag(there) } else { desk.menu.drag(there) }
        case .ended: if desk.letsGo() { desk.letGo() } else if desk.held != nil { desk.lift() } else if let id = desk.menu.lift() { desk.chooses(id) }
        default: desk.taking.ends(); desk.letGo(); desk.menu.close()
        }
      })
      #if os(macOS)
      // (a mouse need not wait. A face at a side is carried by it already, to another place there: that one is held first)
      .gesture(Pull(isOn: from != .card && !atSide) { state, there in
        switch state {
        case .began: if desk.taking.held == nil, !desk.menu.isOpen { desk.holds(s, alone: alone, at: there, goes: true) }
        case .changed: _ = desk.takes(there)
        case .ended: _ = desk.letsGo()
        default: desk.taking.ends()
        }
      })
      // (the right button works like a finger, too: held down, taken to a line and let go there)
      .overlay { RightClick({ begins($0, $1) }, moves: desk.menu.drag) { if let id = desk.menu.lift() { desk.chooses(id) } } }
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
      content.gesture(Press { state, _, _ in if state == .began { call() } })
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
  let then: (UIGestureRecognizer.State, _ here: CGPoint, _ there: CGPoint) -> Void
  func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer { let r = UILongPressGestureRecognizer(); r.minimumPressDuration = 0.32; r.allowableMovement = 12; return r }
  func handleUIGestureRecognizerAction(_ r: UILongPressGestureRecognizer, context: Context) { then(r.state, context.converter.localLocation, context.converter.location(in: .named(Desk.space))) }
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
  let then: (NSGestureRecognizer.State, _ here: CGPoint, _ there: CGPoint) -> Void
  func makeNSGestureRecognizer(context: Context) -> NSPressGestureRecognizer { let r = NSPressGestureRecognizer(); r.minimumPressDuration = 0.32; r.allowableMovement = 8; return r }
  func handleNSGestureRecognizerAction(_ r: NSPressGestureRecognizer, context: Context) { then(r.state, context.converter.localLocation, context.converter.location(in: .named(Desk.space))) }
}
/// pressed with the left button and drawn, without a wait. A press that stays where it is goes through to what lies below
struct Pull: NSGestureRecognizerRepresentable {
  let isOn: Bool
  let then: (NSGestureRecognizer.State, _ there: CGPoint) -> Void
  func makeNSGestureRecognizer(context: Context) -> NSPanGestureRecognizer { let r = NSPanGestureRecognizer(); r.buttonMask = 1; r.isEnabled = isOn; return r }
  func handleNSGestureRecognizerAction(_ r: NSPanGestureRecognizer, context: Context) { then(r.state, context.converter.location(in: .named(Desk.space))) }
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
