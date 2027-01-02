import AppKit
import OracleCore
import OracleKit
import SwiftUI

/// Where the one on the screen stands: a clear window as large as itself, and one for its words, so that whatever lies beside it belongs to the other apps. It is moved only while it walks. Standing, it
/// is one finished picture in one layer, and nothing of it is drawn again
@MainActor final class MascotStage: NSObject {
  /// of the pictures (320 x 410), in points
  static let size = CGSize(width: 94, height: 120)
  /// points and steps of its feet in a second
  private static let speed = 150.0, feet = 6.0
  private unowned let of: Mascot
  private let body = NSPanel.clear(size), view: MascotView
  private var words: NSPanel?, link: CADisplayLink?, last: CFTimeInterval = 0, gone = 0.0, steps: [MascotMind.Step] = [], say: String?, side = ""
  /// from 0 to 1 along the lower edge of the screen with the menu bar
  private(set) var x = 1.0, picture = "", said: String?, frames = 0
  var isMoving: Bool { link != nil }

  init(_ of: Mascot) {
    (self.of, view) = (of, MascotView(frame: CGRect(origin: .zero, size: Self.size)))
    super.init()
    body.contentView = view
    view.stage = self
  }
  func close() { stop(); hush(); body.orderOut(nil) }

  // ── where ──
  private var room: CGRect { (NSScreen.screens.first ?? NSScreen.main)?.visibleFrame ?? .zero }
  private var way: Double { max(1, room.width - Self.size.width) }
  func stand(_ to: Double) {
    x = min(1, max(0, to))
    // (a check has it past the edge of the last screen, where nobody looks)
    let at = Boot.shared.isStage ? CGPoint(x: (NSScreen.screens.map(\.frame.maxX).max() ?? 0) - 1, y: 0) : CGPoint(x: (room.minX + way * x).rounded(), y: room.minY)
    if Boot.shared.isStage { body.level = .normal }
    body.setFrameOrigin(at)
    if !body.isVisible { if Boot.shared.isStage { body.orderBack(nil) } else { body.orderFrontRegardless() } }
    if let words { words.setFrameOrigin(beside(words.frame.size)) }
  }
  /// over its head, and never past the edge of the screen
  private func beside(_ s: CGSize) -> CGPoint { Boot.shared.isStage ? body.frame.origin : CGPoint(x: min(room.maxX - s.width - 8, max(room.minX + 8, body.frame.midX - s.width / 2)), y: body.frame.maxY + 2) }

  // ── what ──
  func play(_ all: [MascotMind.Step], say: String?) { stop(); (steps, self.say) = (all, say); next() }
  private func next() {
    guard let s = steps.first else { return }
    switch s {
    case .show(let p): steps.removeFirst(); show(p, say); next()
    case .walk(let to):
      hush()
      if Mascot.isStill { steps.removeFirst(); stand(to); next(); return }
      side = to < x ? "-left" : ""
      (last, gone) = (0, 0)
      draw("walk-1" + side)
      // (of the screen and not of its window: that one says nothing while macOS thinks that nobody sees it, and it would stand in mid-step)
      guard let l = NSScreen.screens.first?.displayLink(target: self, selector: #selector(beat)) else { steps.removeFirst(); stand(to); next(); return }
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
    draw((Int(gone * Self.feet) % 2 == 0 ? "walk-1" : "walk-2") + side)
    let by = passed * Self.speed / way
    if abs(to - x) <= by { stand(to); end(); steps.removeFirst(); next() } else { stand(x + (to > x ? by : -by)) }
  }
  private func end() { link?.invalidate(); link = nil }
  /// it stays where it is now
  func stop() { if link != nil { end(); of.stopped(at: x) }; steps = [] }
  func show(_ p: Parts.Mascot.Pose, _ say: String?) { draw(p.rawValue); if let say { speak(say) } else { hush() } }
  private func draw(_ name: String) { guard name != picture else { return }; picture = name; view.layer?.contents = Self.pictures[name] }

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
  }
  private func hush() { words?.orderOut(nil); (words, said) = (nil, nil); view.setAccessibilityLabel(L("แหมวบนจอ", "Kitten on the screen")) }

  // ── from the hand ──
  func pressed() { of.pressed() }
  func taken() { stop(); hush(); draw("idle") }
  func dragged(_ by: CGFloat) { stand(x + by / way) }
  func letGo() { of.put(x); if let p = of.pose { show(p, of.words) } }
  func menu() -> NSMenu {
    let m = NSMenu()
    for (t, a) in [(L("พักหนึ่งชั่วโมง", "Rest for an hour"), #selector(rest)), (L("เก็บแหมว", "Put away"), #selector(away))] { let i = NSMenuItem(title: t, action: a, keyEquivalent: ""); i.target = self; m.addItem(i) }
    return m
  }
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

  /// finished pictures, each read once
  static let pictures: [String: CGImage] = {
    let folder = Boot.shared.madeUp("mascot").map { URL(fileURLWithPath: $0) } ?? Bundle.main.resourceURL?.appending(path: "mascot")
    var all: [String: CGImage] = [:]
    for n in Parts.Mascot.Pose.allCases.map(\.rawValue) + ["walk-1", "walk-2"] {
      guard let u = folder?.appending(path: n + ".png"), let s = CGImageSourceCreateWithURL(u as CFURL, nil), let i = CGImageSourceCreateImageAtIndex(s, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) else { continue }
      all[n] = i
      // (it looks to the right in them)
      if n.hasPrefix("walk") { all[n + "-left"] = mirrored(i) }
    }
    return all
  }()
  private static func mirrored(_ i: CGImage) -> CGImage? {
    guard let c = CGContext(data: nil, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    c.translateBy(x: CGFloat(i.width), y: 0); c.scaleBy(x: -1, y: 1)
    c.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height))
    return c.makeImage()
  }
}

private final class MascotView: NSView {
  weak var stage: MascotStage?
  private var from: CGPoint?, isHeld = false
  override init(frame: NSRect) {
    super.init(frame: frame)
    wantsLayer = true
    layerContentsRedrawPolicy = .never
    layer?.contentsGravity = .resizeAspect
    setAccessibilityElement(true)
    setAccessibilityRole(.button)
  }
  required init?(coder: NSCoder) { nil }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
  override func mouseDown(with e: NSEvent) { (from, isHeld) = (NSEvent.mouseLocation, false) }
  override func mouseDragged(with e: NSEvent) {
    guard let was = from else { return }
    let now = NSEvent.mouseLocation
    if !isHeld { guard abs(now.x - was.x) > 4 else { return }; isHeld = true; stage?.taken() }
    stage?.dragged(now.x - was.x)
    from = now
  }
  override func mouseUp(with e: NSEvent) { if isHeld { stage?.letGo() } else if from != nil { stage?.pressed() }; (from, isHeld) = (nil, false) }
  override func menu(for event: NSEvent) -> NSMenu? { stage?.menu() }
  override func accessibilityPerformPress() -> Bool { stage?.pressed(); return true }
}

/// on its card, before the yes
struct MascotStill: View { var body: some View { HStack(spacing: 24) { ForEach(["calls", "sleeps"], id: \.self) { n in if let i = MascotStage.pictures[n] { Image(decorative: i, scale: 2).resizable().scaledToFit() } } }.padding(.vertical, 12) } }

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
