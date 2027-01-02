import AppKit
import OracleCore
import OracleKit
import SwiftUI

/// Where the one on the screen stands: a clear window as large as itself, and one for its words, so that whatever lies beside it belongs to the other apps. It is moved only while it walks. Standing, it
/// is one finished picture in one layer, and nothing of it is drawn again
@MainActor final class MascotStage: NSObject {
  /// the kitten, and its name over it
  static let size = CGSize(width: 170, height: Kittens.size.height + 42)
  private unowned let of: MascotOne
  /// points and pictures in a second: who calls comes quickly, who works takes its time
  private var speed = 150.0, feet = 16.0, then: () -> Void = {}
  private(set) var name: String?, colour: String?, does: String?
  private let body = NSPanel.clear(size), view: MascotView
  private var words: NSPanel?, link: CADisplayLink?, last: CFTimeInterval = 0, gone = 0.0, steps: [MascotMind.Step] = [], say: String?, side = ""
  /// the screen it is on: the one with the mouse, where the person is
  private var screen = MascotStage.near()
  private(set) var at = MascotSpot(1), picture = "", said: String?, frames = 0
  var isMoving: Bool { link != nil }

  init(_ of: MascotOne) {
    (self.of, view) = (of, MascotView(frame: CGRect(origin: .zero, size: Self.size)))
    super.init()
    body.contentView = view
    view.stage = self
  }
  func close() { bin?.orderOut(nil); bin = nil; stop(); hush(); body.orderOut(nil) }

  // ── where ──
  private static func near() -> CGRect { (NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.screens.first)?.frame ?? .zero }
  /// Whether it goes to another screen now, and comes in there anew
  @discardableResult func follows() -> Bool { let s = Self.near(); guard s != screen, !Boot.shared.isStage else { return false }; screen = s; return true }
  private var its: NSScreen? { NSScreen.screens.first { $0.frame == screen } ?? NSScreen.screens.first }
  private var room: CGRect { its?.visibleFrame ?? .zero }
  var way: CGSize { CGSize(width: max(1, room.width - Self.size.width), height: max(1, room.height - Self.size.height)) }
  func stand(_ to: MascotSpot) {
    at = to
    // (a check has it past the edge of the last screen, where nobody looks)
    let spot = Boot.shared.isStage ? CGPoint(x: (NSScreen.screens.map(\.frame.maxX).max() ?? 0) - 1, y: 0) : CGPoint(x: (room.minX + way.width * to.x).rounded(), y: (room.minY + way.height * to.y).rounded())
    if Boot.shared.isStage { body.level = .normal }
    body.setFrameOrigin(spot)
    if !body.isVisible { if Boot.shared.isStage { body.orderBack(nil) } else { body.orderFrontRegardless() } }
    if let words { words.setFrameOrigin(beside(words.frame.size)) }
  }
  /// over its head, and never past the edge of the screen
  private func beside(_ s: CGSize) -> CGPoint { Boot.shared.isStage ? body.frame.origin : CGPoint(x: min(room.maxX - s.width - 8, max(room.minX + 8, body.frame.midX - s.width / 2)), y: body.frame.minY + Kittens.size.height + 4) }

  // ── what ──
  func play(_ all: [MascotMind.Step], say: String?, isSlow: Bool, then: @escaping () -> Void) { stop(); (steps, self.say, self.then) = (all, say, then); (speed, feet) = isSlow ? (70, Kittens.pace) : (150, Kittens.pace * 1.6); next() }
  private func next() {
    guard let s = steps.first else { let f = then; then = {}; f(); return }
    switch s {
    case .show(let p): steps.removeFirst(); show(p, say); next()
    case .walk(let to):
      hush()
      if Mascot.isStill { steps.removeFirst(); stand(to); next(); return }
      side = to.x < at.x ? "-left" : ""
      (last, gone) = (0, 0)
      draw("walk-1" + side)
      // (of the screen and not of its window: that one says nothing while macOS thinks that nobody sees it, and it would stand in mid-step)
      guard let l = its?.displayLink(target: self, selector: #selector(beat)) else { steps.removeFirst(); stand(to); next(); return }
      l.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
      l.add(to: .main, forMode: .common)
      link = l
    }
  }
  @objc private func beat(_ l: CADisplayLink) {
    guard case .walk(let to)? = steps.first else { stop(); return }
    let passed = last == 0 ? 0 : min(0.1, l.timestamp - last)
    (last, frames) = (l.timestamp, frames + 1)
    gone += passed
    draw("walk-\(Int(gone * feet) % max(1, Kittens.frames("walk", colour).count) + 1)" + side)
    let dx = (to.x - at.x) * way.width, dy = (to.y - at.y) * way.height, left = (dx * dx + dy * dy).squareRoot(), part = left > 0 ? passed * speed / left : 1
    if part >= 1 { stand(to); end(); steps.removeFirst(); next() } else { stand(MascotSpot(at.x + (to.x - at.x) * part, at.y + (to.y - at.y) * part)) }
  }
  private func end() { link?.invalidate(); link = nil }
  /// it stays where it is now
  func stop() { if link != nil { end(); of.stopped(at: at) }; (steps, then) = ([], {}) }
  func show(_ p: Parts.Mascot.Pose, _ say: String?) {
    draw(Kittens.look(p, thinks: thinks))
    view.body.removeAnimation(forKey: "pose")
    if !Mascot.isStill, !(p == .works && thinks), let a = Kittens.moves(p, colour) { view.body.add(a, forKey: "pose") }
    if let say { speak(say) } else { hush() } }
  private func draw(_ name: String) { guard name != picture else { return }; picture = name; if name.hasPrefix("walk") { view.body.removeAnimation(forKey: "pose") }; view.body.contents = Kittens.picture(name, colour) }
  /// whose it is
  private var thinks = false
  func says(_ does: String?, thinks: Bool) {
    if does != self.does { self.does = does; tag() }
    guard thinks != self.thinks else { return }
    self.thinks = thinks
    if bin == nil, link == nil, let p = of.mind.pose { show(p, said) }
  }
  func dress(name: String?, colour: String?) {
    guard name != self.name || colour != self.colour else { return }
    (self.name, self.colour) = (name, colour)
    tag()
    if !picture.isEmpty { view.body.contents = Kittens.picture(picture, colour) }
    if said == nil { hush() }
  }
  /// its name; while it speaks, its words say that
  private func tag() { view.wears(said == nil ? name.flatMap { Kittens.words($0, does: does, says: false, isDark: NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua) } : nil) }

  // ── its words ──
  private func speak(_ s: String) {
    guard s != said || words == nil else { return }
    hush()
    said = s
    let v = NSHostingView(rootView: MascotWords(words: s)), p = NSPanel.clear(v.fittingSize)
    p.contentView = v
    // (they are to be read: a press on them falls through to what lies behind)
    p.ignoresMouseEvents = true
    p.setFrameOrigin(beside(p.frame.size))
    if Boot.shared.isStage { p.level = .normal; p.orderBack(nil) } else { p.orderFrontRegardless() }
    words = p
    view.setAccessibilityLabel(s)
    tag()
  }
  func hush() { words?.orderOut(nil); (words, said) = (nil, nil); tag(); view.setAccessibilityLabel(name.map { L("แหมวของ \($0)", "Kitten of \($0)") } ?? L("แหมวบนจอ", "Kitten on the screen")) }

  // ── from the hand ──
  func pressed() { of.pressed() }
  func taken() {
    of.taken(); hush(); draw("held")
    view.body.removeAnimation(forKey: "pose")
    if !Motion.isLess { view.body.add(Kittens.swings(colour), forKey: "pose") }
    // (the mouse has it by the neck)
    if !Boot.shared.isStage {
      let m = NSEvent.mouseLocation, k = Kittens.size
      stand(MascotSpot((m.x - (Self.size.width - k.width) / 2 - Kittens.nape.x * k.width - room.minX) / way.width, (m.y - (1 - Kittens.nape.y) * k.height - room.minY) / way.height))
    }
    let p = NSPanel.clear(CGSize(width: Kittens.binSize, height: Kittens.binSize)), v = NSView(frame: CGRect(origin: .zero, size: p.frame.size))
    v.wantsLayer = true
    (p.contentView, p.ignoresMouseEvents) = (v, true)
    bin = p
    (isOver, isArmed) = (false, false)
    v.layer?.contents = Kittens.bin(isOpen: false)
    binned()
    p.order(.below, relativeTo: body.windowNumber)
  }
  /// The bin is there while one is in the hand, in the middle of the lower edge. It counts only after the kitten was somewhere else: one that stood right there is not thrown away by a small push
  private var bin: NSPanel?, isOver = false, isArmed = false
  private func binned() {
    guard let bin else { return }
    let r = its?.visibleFrame ?? .zero, c = CGPoint(x: r.midX, y: r.minY + 20 + Kittens.binSize / 2), far = hypot(body.frame.midX - c.x, body.frame.minY + Kittens.size.height / 2 - c.y)
    bin.setFrameOrigin(CGPoint(x: c.x - Kittens.binSize / 2, y: c.y - Kittens.binSize / 2))
    if far > Kittens.near { isArmed = true }
    let now = isArmed && far < Kittens.near
    if now != isOver { isOver = now; bin.contentView?.layer?.contents = Kittens.bin(isOpen: now) }
  }
  func dragged(_ x: CGFloat, _ y: CGFloat) { stand(MascotSpot(at.x + x / way.width, at.y + y / way.height)); binned() }
  func letGo() { view.body.removeAnimation(forKey: "pose"); bin?.orderOut(nil); bin = nil; if isOver { of.threw() } else { of.put(at) } }
  func menu() -> NSMenu {
    let m = NSMenu()
    for (t, a) in [(L("เก็บตัวนี้วันนี้", "Put this one away for today"), #selector(throwsAway)), (L("พักทุกตัวหนึ่งชั่วโมง", "All rest for an hour"), #selector(rest)), (L("เก็บแหมวทุกตัว", "Put all away"), #selector(away))] { let i = NSMenuItem(title: t, action: a, keyEquivalent: ""); i.target = self; m.addItem(i) }
    return m
  }
  @objc private func throwsAway() { of.threw() }
  @objc private func rest() { of.rest() }
  @objc private func away() { of.putAway() }

  /// for a check: it and its words, as they stand
  func shoot(_ to: String) {
    for (v, f) in [(body.contentView, to), (words?.contentView, to.replacing(".png", with: "-words.png"))] {
      guard let v, let r = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { continue }
      if let l = (v as? MascotView)?.layer, let c = NSGraphicsContext(bitmapImageRep: r)?.cgContext { l.render(in: c) } else { v.cacheDisplay(in: v.bounds, to: r) }
      try? r.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: f))
    }
  }
}

private final class MascotView: NSView {
  weak var stage: MascotStage?
  let body = CALayer(), plate = CALayer()
  private var from: CGPoint?, isHeld = false
  override init(frame: NSRect) {
    super.init(frame: frame)
    wantsLayer = true
    layerContentsRedrawPolicy = .never
    body.frame = CGRect(x: (frame.width - Kittens.size.width) / 2, y: 0, width: Kittens.size.width, height: Kittens.size.height)
    for l in [body, plate] { l.contentsGravity = .resizeAspect; l.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull()]; layer?.addSublayer(l) }
    setAccessibilityElement(true)
    setAccessibilityRole(.button)
  }
  required init?(coder: NSCoder) { nil }
  func wears(_ i: CGImage?) { plate.contents = i; if let i { plate.frame = CGRect(x: (bounds.width - CGFloat(i.width) / 2) / 2, y: Kittens.size.height + 2, width: CGFloat(i.width) / 2, height: CGFloat(i.height) / 2) } }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
  override func mouseDown(with e: NSEvent) { (from, isHeld) = (NSEvent.mouseLocation, false) }
  override func mouseDragged(with e: NSEvent) {
    guard let was = from else { return }
    let now = NSEvent.mouseLocation
    if !isHeld { guard max(abs(now.x - was.x), abs(now.y - was.y)) > 4 else { return }; isHeld = true; stage?.taken() }
    stage?.dragged(now.x - was.x, now.y - was.y)
    from = now
  }
  override func mouseUp(with e: NSEvent) { if isHeld { stage?.letGo() } else if from != nil { stage?.pressed() }; (from, isHeld) = (nil, false) }
  override func menu(for event: NSEvent) -> NSMenu? { stage?.menu() }
  override func accessibilityPerformPress() -> Bool { stage?.pressed(); return true }
}

/// on its card, before the yes
struct MascotStill: View { var body: some View { HStack(spacing: 24) { ForEach(["calls", "sleeps"], id: \.self) { n in if let i = Kittens.picture(n) { Image(decorative: i, scale: 2).resizable().scaledToFit() } } }.padding(.vertical, 12) } }

private struct MascotWords: View {
  let words: String
  var body: some View {
    Txt(words, .body, T.text).lineLimit(2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 240).fixedSize()
      .padding(.horizontal, 14).padding(.vertical, 9).background(T.card, in: .rect(cornerRadius: 14, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(T.ink(0.14), lineWidth: 1))
  }
}

private extension NSPanel {
  /// Over the other apps on every desktop, never the one that gets the keys, and not over an app that fills the screen
  static func clear(_ size: CGSize) -> NSPanel {
    let p = NSPanel(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    (p.isOpaque, p.backgroundColor, p.hasShadow, p.hidesOnDeactivate, p.isReleasedWhenClosed, p.becomesKeyOnlyIfNeeded) = (false, .clear, false, false, false, true)
    (p.level, p.animationBehavior, p.collectionBehavior) = (.floating, .none, [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone])
    p.title = "Oracle One"
    return p
  }
}
