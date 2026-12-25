import OracleCore
import SwiftUI

/// where a chat is scrolled to, and how to move it
@MainActor @Observable public final class ChatScroller {
  /// the newest message is on the screen
  public private(set) var atBottom = true
  /// points between the screen's lower edge and the end, in steps (for "jump to the newest")
  public private(set) var below: CGFloat = 0
  /// lights up for a moment after `show`: the message a quote or a search points at
  public private(set) var flash: String?
  /// where the scroll view is asked to be. Not observed: SwiftUI writes it back after every move, and a view that reads
  /// what is written back lays out again, moves again and may never come to rest. `asked` tells the view of a new wish.
  @ObservationIgnored var position = ScrollPosition(edge: .bottom)
  private(set) var asked = 0
  var holdsEnd = true
  /// the person's own scrolling, told by the scroll view itself: everything else that moves is layout
  @ObservationIgnored var byHand = Date.distantPast
  /// a finger is on the messages, or they still glide from its push
  @ObservationIgnored var isHeld = false
  @ObservationIgnored private var sized = Date.distantPast
  @ObservationIgnored private var tries = 0
  @ObservationIgnored private var loading = false
  @ObservationIgnored private var settled = CGSize.zero
  @ObservationIgnored private var last: (offset: CGFloat, foot: CGFloat, height: CGFloat, view: CGFloat) = (0, 0, 0, 0)
  public init() {}

  private func ask(_ wish: (inout ScrollPosition) -> Void) { wish(&position); asked += 1 }
  /// to the newest message
  public func jump(animated: Bool = true) {
    holdsEnd = true
    // a very long way is not animated: it would only blur past
    if animated && last.foot < 2400 { withAnimation(.easeOut(duration: 0.25)) { ask { $0.scrollTo(edge: .bottom) } } } else { ask { $0.scrollTo(edge: .bottom) } }
  }
  /// a chat was opened
  func reset() { loading = false; jump(animated: false) }
  /// to one message, and light it up
  public func show(_ message: String) {
    holdsEnd = false
    withAnimation(.easeOut(duration: 0.25)) { ask { $0.scrollTo(id: message, anchor: .center) } }
    flash = message
    Task { try? await Task.sleep(for: .seconds(1.2)); if self.flash == message { withAnimation(.easeOut(duration: 0.3)) { self.flash = nil } } }
  }
  /// further up (or down, below zero)
  public func move(by points: CGFloat) { holdsEnd = false; ask { $0.scrollTo(y: max(0, last.offset - points)) } }
  var numbers: String { "offset \(Int(last.offset)) height \(Int(last.height)) view \(Int(last.view)) foot \(Int(last.foot)) atBottom \(atBottom) holdsEnd \(holdsEnd)" }

  func saw(offset: CGFloat, foot: CGFloat, moved: Bool, up: Bool, height: CGFloat, view: CGFloat, hasOlder: Bool, loadOlder: @escaping () -> Void) {
    if loading, height > last.height {
      // older messages came in above: move down by just as much, in the same frame, so the same words stay under the eye
      loading = false
      let grown = height - last.height
      last = (offset + grown, foot - grown, height, view)
      ask { $0.scrollTo(y: offset + grown) }
      return
    }
    last = (offset, foot, height, view)
    let end = foot < 48 || height <= view
    if atBottom != end { atBottom = end }
    let step = (max(0, foot) / 40).rounded() * 40
    if below != step { below = step }
    if !moved {
      // the window got smaller or text wrapped anew: back to the end, once per size, so it can never chase itself
      let size = CGSize(width: view, height: height)
      if sized.timeIntervalSinceNow < -1 { tries = 0 }
      sized = .now
      if holdsEnd, foot > 1, height > view, settled != size { settled = size; ask { $0.scrollTo(edge: .bottom) } }
      return
    }
    if up, offset < 240, hasOlder, !loading {
      loading = true
      holdsEnd = false
      loadOlder()
      return
    }
    guard !loading else { return }
    if isHeld || byHand.timeIntervalSinceNow > -0.25 {
      // the smallest pull upwards lets go of the end, also while an answer runs in; reaching the end takes hold again
      let hold = up ? foot < 4 : end
      if holdsEnd != hold { holdsEnd = hold }
    } else if holdsEnd, !end, sized.timeIntervalSinceNow > -0.4 {
      // the scroll view's own correction after the window or the text changed size: back to the end, a few times at most
      if tries < 4 { tries += 1; ask { $0.scrollTo(edge: .bottom) } }
    } else if holdsEnd != end { holdsEnd = end }
  }
}

/// the messages of one chat. Opens at the newest one, stays there while an answer grows, stays still when the person
/// reads further up, and asks for older messages near the top without a jump. Give every message `.id(message.id)`.
public struct ChatScroll<Content: View>: View {
  @Bindable var scroller: ChatScroller
  let hasOlder: Bool, loadOlder: () -> Void
  let content: Content
  public init(_ scroller: ChatScroller, hasOlder: Bool, loadOlder: @escaping () -> Void, @ViewBuilder content: () -> Content) { self.scroller = scroller; self.hasOlder = hasOlder; self.loadOlder = loadOlder; self.content = content() }
  /// view: how much of the messages can be seen, without the bars over them (a text field that grows, a keyboard)
  private struct Seen: Equatable { var offset: CGFloat, height: CGFloat, view: CGFloat, foot: CGFloat }
  public var body: some View {
    let _ = scroller.asked
    ScrollView(.vertical) { VStack(spacing: 0) { content }.scrollTargetLayout().thinScrollers().hearsHand(scroller) }
      .scrollPosition(Binding(get: { scroller.position }, set: { scroller.position = $0 }))
      .defaultScrollAnchor(.bottom, for: .initialOffset)
      .defaultScrollAnchor(.bottom, for: .alignment)
      // when the content grows: hold the lower edge while reading the end, the upper edge while reading further up
      .defaultScrollAnchor(scroller.holdsEnd ? .bottom : .top, for: .sizeChanges)
      .onScrollGeometryChange(for: Seen.self) { g in
        let tall = Self.tall(g)
        return Seen(offset: g.contentOffset.y, height: g.contentSize.height, view: tall - Self.bars(g.contentInsets), foot: g.contentSize.height + g.contentInsets.bottom - (g.contentOffset.y + tall))
      } action: { old, new in scroller.saw(offset: new.offset, foot: new.foot, moved: new.height == old.height && new.view == old.view, up: new.offset < old.offset, height: new.height, view: new.view, hasOlder: hasOlder, loadOlder: loadOlder) }
      #if os(iOS)
      .onScrollPhaseChange { _, now in scroller.isHeld = now == .tracking || now == .interacting || now == .decelerating }
      .scrollDismissesKeyboard(.interactively)
      #endif
  }
  /// on iOS containerSize is what is left between the bars; the messages also run on behind them
  private static func tall(_ g: ScrollGeometry) -> CGFloat {
    #if os(iOS)
    g.visibleRect.height
    #else
    g.containerSize.height
    #endif
  }
  private static func bars(_ i: EdgeInsets) -> CGFloat {
    #if os(iOS)
    i.top + i.bottom
    #else
    0
    #endif
  }
}

extension View {
  fileprivate func hearsHand(_ scroller: ChatScroller) -> some View {
    #if os(macOS)
    background(HandScroll { scroller.byHand = .now }.frame(width: 0, height: 0))
    #else
    self
    #endif
  }
}

#if os(macOS)
/// tells when a person scrolls: wheel, trackpad or the scroller's knob
private struct HandScroll: NSViewRepresentable {
  let then: () -> Void
  final class Ear: NSView {
    var then: () -> Void = {}
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      NotificationCenter.default.removeObserver(self)
      guard window != nil, let s = enclosingScrollView else { return }
      for n in [NSScrollView.willStartLiveScrollNotification, NSScrollView.didLiveScrollNotification] { NotificationCenter.default.addObserver(self, selector: #selector(hand), name: n, object: s) }
    }
    @objc func hand() { then() }
  }
  func makeNSView(context: Context) -> Ear { let v = Ear(); v.then = then; return v }
  func updateNSView(_ v: Ear, context: Context) { v.then = then }
}
#endif
