import OracleCore
import SwiftUI

// The endless canvas: what lies on it can be pushed about in every direction and brought near or far with two fingers, under the fingers, like paper on a table. As wide as the
// window it holds: let go near that size, and it snaps there. The system's own scroll view does the moving, so it goes along with the hand and rolls out as everything else does.

/// between how far and how near, what counts as nearly the width, and so much ground lies round everything
enum BoardSize {
  static let far: CGFloat = 0.2, near: CGFloat = 5, catches: CGFloat = 0.14, ground: CGFloat = 1600
  /// where it shall rest when it is let go at this size
  static func rests(_ z: CGFloat) -> CGFloat { abs(z - 1) < catches ? 1 : min(near, max(far, z)) }
}
/// What of the endless canvas is in the window now, in its own measure. The system tells a view inside only that it is there, not whether anybody can see it: and what nobody has
/// seen is still new, and its picture is not fetched
@MainActor @Observable final class SlateSight {
  private(set) var rect = CGRect.zero
  /// (not with every frame: a few steps on the way, and where it rests)
  func moves(_ r: CGRect, rests: Bool = false) { if rests ? r != rect : abs(r.midX - rect.midX) + abs(r.midY - rect.midY) > 60 || abs(r.width - rect.width) > 60 { rect = r } }
  static let space = "slate board"
  /// where each of them lies: a press beside all of them is one on the ground
  @ObservationIgnored fileprivate(set) var lies: [String: CGRect] = [:]
  func isBare(_ p: CGPoint) -> Bool { !lies.values.contains { $0.insetBy(dx: -6, dy: -6).contains(p) } }
}
extension EnvironmentValues {
  /// nil: it lies in an ordinary scroll view
  @Entry var slateSight: SlateSight? = nil
  /// so many times as large as it was laid out: pictures are read that much sharper
  @Entry var slateZoom: CGFloat = 1
}

/// says where a row lies, on the endless canvas only
struct Lies: ViewModifier {
  let id: String
  @Environment(\.slateSight) private var sight
  func body(content: Content) -> some View {
    if let sight { content.onGeometryChange(for: CGRect.self) { $0.frame(in: .named(SlateSight.space)) } action: { sight.lies[id] = $0 }.onDisappear { sight.lies[id] = nil } } else { content }
  }
}

extension EnvironmentValues { fileprivate func on(_ z: CGFloat, _ s: SlateSight) -> Self { var e = self; (e.slateZoom, e.slateSight) = (z, s); return e } }

public struct SlateBoard: View {
  let rows: [SlateRow], width: CGFloat, look: SlateLook, face: Face, pad: CGFloat, does: SlateDoes
  /// width: at which everything is laid out, and that is its size when it rests
  public init(_ rows: [SlateRow], width: CGFloat, look: SlateLook, face: Face, pad: CGFloat = 16, does: SlateDoes) { (self.rows, self.width, self.look, self.face, self.pad, self.does) = (rows, width, look, face, pad, does) }
  @Environment(\.self) private var env
  @State private var zoom: CGFloat = 1
  @State private var isAway = false
  /// another number: back to the width
  @State private var home = 0
  @State private var sight = SlateSight()
  public var body: some View {
    let g = BoardSize.ground, ink = SlateDots.ink(face)
    BoardScroll(width: width, home: home, sight: sight, ground: does.ground, zoom: $zoom, isAway: $isAway) { high in
      AnyView(SlateView(rows, width: width, look: look, face: face, pad: pad, low: 40, corner: 0, hasGround: false, does: does).fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { high($0) }
        .padding(g).background { SlateDots(ink: ink) }
        .coordinateSpace(.named(SlateSight.space)).environment(\.self, env.on(zoom, sight)))
    }
    .background(look.well)
    .overlay(alignment: .topTrailing) {
      if isAway {
        Button { home += 1 } label: {
          HStack(spacing: 7) { Image(systemName: "arrow.left.and.right").font(.system(size: 12, weight: .bold)); Text("\(Int((zoom * 100).rounded())) %").font(.system(size: 13, weight: .semibold)).monospacedDigit() }
            .foregroundStyle(look.text).padding(.horizontal, 14).frame(height: 38).background(look.tile, in: .capsule).overlay(PillRim(look.ink(0.16), lineWidth: 1)).contentShape(Capsule())
        }.buttonStyle(.plain).hand().help(L("กลับไปพอดีความกว้าง", "Back to the width")).accessibilityLabel(L("ขนาด \(Int((zoom * 100).rounded())) เปอร์เซ็นต์ กลับไปพอดีความกว้าง", "\(Int((zoom * 100).rounded())) percent. Back to the width")).padding(12).transition(.opacity)
      }
    }.animation(Motion.isLess ? nil : .easeOut(duration: 0.16), value: isAway)
  }
}

#if os(iOS)
/// The board has no end, so that its own numbers never say that there is nothing more at a side. This does: do things lie out of sight at the left, or at the right?
public final class BoardView: UIScrollView { public internal(set) var hides: (_ left: Bool) -> Bool = { _ in false } }
#endif
#if os(iOS)
import UIKit
private struct BoardScroll: UIViewControllerRepresentable {
  let width: CGFloat, home: Int, sight: SlateSight, ground: ((CGPoint) -> Void)?
  @Binding var zoom: CGFloat
  @Binding var isAway: Bool
  let content: (_ high: @escaping (CGFloat) -> Void) -> AnyView
  func makeUIViewController(context: Context) -> Table { Table() }
  func updateUIViewController(_ t: Table, context: Context) {
    (t.sight, t.ground) = (sight, ground)
    t.tells = { z, away in Task { @MainActor in if zoom != z { zoom = z }; if isAway != away { isAway = away } } }
    t.lays(content { [weak t] in t?.grows($0) }, width: width)
    if t.home != home { t.home = home; t.goesHome(true) }
  }
  final class Table: UIViewController, UIScrollViewDelegate {
    weak var sight: SlateSight?
    var home = 0, ground: ((CGPoint) -> Void)?, tells: (CGFloat, Bool) -> Void = { _, _ in }
    private let scroll = BoardView(), host = UIHostingController(rootView: AnyView(EmptyView()))
    private var width: CGFloat = 0, high: CGFloat = 0, seen = CGSize.zero, isMet = false
    private var g: CGFloat { BoardSize.ground }
    override func viewDidLoad() {
      super.viewDidLoad()
      view.backgroundColor = .clear; host.view.backgroundColor = .clear; host.safeAreaRegions = []
      scroll.hides = { [weak self] left in
        guard let self, isMet else { return false }
        let z = scroll.zoomScale, x = scroll.contentOffset.x
        return left ? g * z < x - 6 : (g + width) * z > x + seen.width + 6
      }
      scroll.delegate = self; scroll.minimumZoomScale = BoardSize.far; scroll.maximumZoomScale = BoardSize.near
      scroll.showsVerticalScrollIndicator = false; scroll.showsHorizontalScrollIndicator = false; scroll.contentInsetAdjustmentBehavior = .never; scroll.decelerationRate = .normal
      scroll.frame = view.bounds; scroll.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      addChild(host); scroll.addSubview(host.view); view.addSubview(scroll); host.didMove(toParent: self)
      let twice = UITapGestureRecognizer(target: self, action: #selector(taps)); twice.numberOfTapsRequired = 2; twice.cancelsTouchesInView = false; scroll.addGestureRecognizer(twice)
      let once = UITapGestureRecognizer(target: self, action: #selector(presses)); once.cancelsTouchesInView = false; once.require(toFail: twice); scroll.addGestureRecognizer(once)
    }
    /// where nothing lies
    @objc private func presses(_ t: UITapGestureRecognizer) { if let ground, sight?.isBare(t.location(in: host.view)) == true { ground(t.location(in: nil)) } }
    func lays(_ v: AnyView, width w: CGFloat) { loadViewIfNeeded(); host.rootView = v; if w != width { width = w; sizes() } }
    func grows(_ h: CGFloat) { if abs(h - high) > 0.5 { high = h; sizes() } }
    private func sizes() {
      guard width > 0, high > 0 else { return }
      let z = scroll.zoomScale, was = scroll.contentOffset
      host.view.bounds = CGRect(x: 0, y: 0, width: width + 2 * g, height: max(high, 200) + 2 * g)
      let all = CGSize(width: host.view.bounds.width * z, height: host.view.bounds.height * z)
      host.view.center = CGPoint(x: all.width / 2, y: all.height / 2); scroll.contentSize = all
      if isMet { scroll.contentOffset = was } else { goesHome(false) }
    }
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); if view.bounds.size != seen { seen = view.bounds.size; if !isAwayNow { goesHome(false) } } }
    /// the left edge of what lies there, when it is as wide as the window
    private var edge: CGFloat { g - (seen.width - width) / 2 }
    private var isAwayNow: Bool { isMet && (abs(scroll.zoomScale - 1) > 0.005 || abs(scroll.contentOffset.x - edge) > 2) }
    func goesHome(_ slow: Bool) {
      guard seen.width > 0, high > 0 else { return }
      // (as deep as it was: only the size and the side go back)
      let z = scroll.zoomScale, deep = isMet ? (scroll.contentOffset.y + seen.height / 2) / z - seen.height / 2 : g
      let y = min(max(deep, g), max(g, g + high - seen.height + 24)), to = CGPoint(x: edge, y: y)
      let go = { self.scroll.zoomScale = 1; self.scroll.contentOffset = to }
      isMet = true
      if slow, !UIAccessibility.isReduceMotionEnabled { UIView.animate(springDuration: 0.32, bounce: 0.16, animations: go) { _ in self.rests() } } else { go(); rests() }
    }
    private func rests() {
      let z = scroll.zoomScale
      // (its words are drawn anew as sharp as they are large now)
      let sharp = min(3, max(1, z)) * (view.window?.screen.scale ?? traitCollection.displayScale)
      func each(_ v: UIView) { if v.contentScaleFactor != sharp { v.contentScaleFactor = sharp }; v.subviews.forEach(each) }
      if z > 1.05 || host.view.contentScaleFactor > sharp { each(host.view) }
      tells(z, isAwayNow); sees(true)
    }
    @objc private func taps(_ t: UITapGestureRecognizer) {
      if isAwayNow { return goesHome(true) }
      // (near where the finger is)
      let p = t.location(in: host.view), z: CGFloat = 2, size = CGSize(width: seen.width / z, height: seen.height / z)
      UIView.animate(springDuration: 0.34, bounce: 0.12) { self.scroll.zoom(to: CGRect(x: p.x - size.width / 2, y: p.y - size.height / 2, width: size.width, height: size.height), animated: false) } completion: { _ in self.rests() }
    }
    func viewForZooming(in s: UIScrollView) -> UIView? { host.view }
    func scrollViewDidEndZooming(_ s: UIScrollView, with v: UIView?, atScale z: CGFloat) {
      if BoardSize.rests(z) == 1, abs(z - 1) > 0.0001 || abs(s.contentOffset.x - edge) > 1 { UIImpactFeedbackGenerator(style: .light).impactOccurred(); goesHome(true) } else { rests() }
    }
    func scrollViewWillEndDragging(_ s: UIScrollView, withVelocity v: CGPoint, targetContentOffset to: UnsafeMutablePointer<CGPoint>) {
      let z = s.zoomScale
      // as wide as the window it falls back to its edge, unless it was meant to go aside
      if abs(z - 1) < 0.005, abs(to.pointee.x - edge) < 90 { to.pointee.x = edge }
      // (nobody gets lost: something of it stays in sight)
      let lowX = (g - 0.0) * z - seen.width + 80, highX = (g + width) * z - 80, lowY = g * z - seen.height + 80, highY = (g + high) * z - 80
      to.pointee.x = min(max(to.pointee.x, lowX), highX); to.pointee.y = min(max(to.pointee.y, lowY), highY)
    }
    private func sees(_ rests: Bool) { let z = max(0.01, scroll.zoomScale); sight?.moves(CGRect(x: scroll.contentOffset.x / z, y: scroll.contentOffset.y / z, width: seen.width / z, height: seen.height / z), rests: rests) }
    func scrollViewDidScroll(_ s: UIScrollView) { if isMet { sees(false) } }
    func scrollViewDidZoom(_ s: UIScrollView) { if isMet { sees(false) } }
    func scrollViewDidEndDecelerating(_ s: UIScrollView) { rests() }
    func scrollViewDidEndDragging(_ s: UIScrollView, willDecelerate more: Bool) { if !more { rests() } }
  }
}
#else
import AppKit
private struct BoardScroll: NSViewRepresentable {
  let width: CGFloat, home: Int, sight: SlateSight, ground: ((CGPoint) -> Void)?
  @Binding var zoom: CGFloat
  @Binding var isAway: Bool
  let content: (_ high: @escaping (CGFloat) -> Void) -> AnyView
  func makeNSView(context: Context) -> Table { let t = Table(); Table.last = t; return t }
  func updateNSView(_ t: Table, context: Context) {
    (t.sight, t.ground) = (sight, ground)
    t.tells = { z, away in Task { @MainActor in if zoom != z { zoom = z }; if isAway != away { isAway = away } } }
    t.lays(content { [weak t] in t?.grows($0) }, width: width)
    if t.home != home { t.home = home; t.goesHome(true) }
  }
  final class Table: NSScrollView {
    weak var sight: SlateSight?
    var home = 0, ground: ((CGPoint) -> Void)?, tells: (CGFloat, Bool) -> Void = { _, _ in }
    private let host = NSHostingView(rootView: AnyView(EmptyView())), floor = Floor()
    private var width: CGFloat = 0, high: CGFloat = 0, seen = CGSize.zero, isMet = false, isMoving = false
    private var g: CGFloat { BoardSize.ground }
    private final class Floor: NSView { override var isFlipped: Bool { true } }
    init() {
      super.init(frame: .zero)
      drawsBackground = false; hasVerticalScroller = false; hasHorizontalScroller = false; allowsMagnification = true; minMagnification = BoardSize.far; maxMagnification = BoardSize.near
      usesPredominantAxisScrolling = false; horizontalScrollElasticity = .allowed; verticalScrollElasticity = .allowed
      host.sizingOptions = []; floor.addSubview(host); documentView = floor; contentView.postsBoundsChangedNotifications = true
      NotificationCenter.default.addObserver(self, selector: #selector(scrolled), name: NSView.boundsDidChangeNotification, object: contentView)
      for n in [NSScrollView.didEndLiveMagnifyNotification, NSScrollView.didEndLiveScrollNotification] { NotificationCenter.default.addObserver(self, selector: #selector(ended), name: n, object: self) }
    }
    required init?(coder: NSCoder) { nil }
    /// where nothing lies
    private func presses(_ e: NSEvent) {
      guard let ground, sight?.isBare(floor.convert(e.locationInWindow, from: nil)) == true, let all = window?.contentView else { return }
      ground(CGPoint(x: e.locationInWindow.x, y: all.bounds.height - e.locationInWindow.y))
    }
    /// (the card round it holds every press back until it knows that it is not taken along, and then nothing in here hears of it: so it listens at the window)
    private var ear: Any?, down: NSPoint?
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      if let ear { NSEvent.removeMonitor(ear) }
      ear = window == nil ? nil : NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) { [weak self] e in self?.hears(e); return e }
    }
    private func hears(_ e: NSEvent) {
      guard ground != nil, let w = window, e.window === w else { return }
      if e.type == .leftMouseDown { down = e.clickCount == 1 && w.contentView?.hitTest(e.locationInWindow)?.isDescendant(of: self) == true ? e.locationInWindow : nil; return }
      if let d = down, hypot(d.x - e.locationInWindow.x, d.y - e.locationInWindow.y) < 4 { presses(e) }
      down = nil
    }
    func lays(_ v: AnyView, width w: CGFloat) { host.rootView = v; if w != width { width = w; sizes() } }
    func grows(_ h: CGFloat) { if abs(h - high) > 0.5 { high = h; sizes() } }
    private func sizes() {
      guard width > 0, high > 0 else { return }
      let r = CGRect(x: 0, y: 0, width: width + 2 * g, height: max(high, 200) + 2 * g)
      floor.frame = r; host.frame = r
      if !isMet { goesHome(false) }
    }
    override func layout() { super.layout(); if bounds.size != seen { let away = isAwayNow; seen = bounds.size; if !away { goesHome(false) } } }
    private var edge: CGFloat { g - (seen.width - width) / 2 }
    private var isAwayNow: Bool { isMet && (abs(magnification - 1) > 0.005 || abs(contentView.bounds.origin.x - edge) > 2) }
    func goesHome(_ slow: Bool) {
      guard seen.width > 0, high > 0, !isMoving else { return }
      let b = contentView.bounds, deep = isMet ? b.midY - seen.height / 2 : g, y = min(max(deep, g), max(g, g + high - seen.height + 24)), to = CGPoint(x: edge, y: y)
      isMet = true
      guard slow, !Motion.isLess else { magnification = 1; contentView.setBoundsOrigin(to); reflectScrolledClipView(contentView); return tell() }
      isMoving = true
      NSAnimationContext.runAnimationGroup { c in
        c.duration = 0.24; c.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1.04)
        animator().magnification = 1; contentView.animator().setBoundsOrigin(to)
      } completionHandler: { Task { @MainActor in self.isMoving = false; self.magnification = 1; self.contentView.setBoundsOrigin(to); self.reflectScrolledClipView(self.contentView); self.tell() } }
    }
    private func tell() { tells(magnification, isAwayNow); sight?.moves(contentView.bounds, rests: true) }
    @objc private func scrolled(_ n: Notification) { if isMet { sight?.moves(contentView.bounds) } }
    @objc private func ended(_ n: Notification) {
      if BoardSize.rests(magnification) == 1, abs(magnification - 1) > 0.0001 || abs(contentView.bounds.origin.x - edge) < 90 && abs(contentView.bounds.origin.x - edge) > 0.5 { return goesHome(true) }
      let b = contentView.bounds, x = min(max(b.origin.x, g - b.width + 80), g + width - 80), y = min(max(b.origin.y, g - b.height + 80), g + high - 80)
      if x != b.origin.x || y != b.origin.y { NSAnimationContext.runAnimationGroup { c in c.duration = 0.22; contentView.animator().setBoundsOrigin(CGPoint(x: x, y: y)) } completionHandler: { Task { @MainActor in self.tell() } } }
      tell()
    }
    override func smartMagnify(with e: NSEvent) { if isAwayNow { goesHome(true) } else { let p = floor.convert(e.locationInWindow, from: nil); NSAnimationContext.runAnimationGroup { c in c.duration = 0.24; animator().setMagnification(2, centeredAt: p) } completionHandler: { Task { @MainActor in self.tell() } } } }
    /// for a check: as two fingers would leave it
    static weak var last: Table?
    var aside: CGFloat { edge }
    func steps(_ z: CGFloat, _ dx: CGFloat, _ dy: CGFloat) { let b = contentView.bounds; setMagnification(z, centeredAt: CGPoint(x: b.midX, y: b.midY)); contentView.setBoundsOrigin(CGPoint(x: contentView.bounds.origin.x + dx, y: contentView.bounds.origin.y + dy)); ended(Notification(name: NSScrollView.didEndLiveMagnifyNotification)) }
  }
}
#endif
#if os(macOS)
/// a check has no two fingers: it says how large, and how far aside
@MainActor public enum BoardStage {
  public static func moves(_ z: Double, _ dx: Double, _ dy: Double) { BoardScroll.Table.last?.steps(z, dx, dy) }
  public static var words: String { BoardScroll.Table.last.map { String(format: "%.2f at %.0f,%.0f", $0.magnification, $0.contentView.bounds.origin.x - $0.aside, $0.contentView.bounds.origin.y - BoardSize.ground) } ?? "none" }
}
#endif
