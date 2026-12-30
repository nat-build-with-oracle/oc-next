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
  /// when `show` set out for a message. Its first steps still lie near the end, and that is no coming back to it
  @ObservationIgnored private var setOut = Date.distantPast
  @ObservationIgnored private var beyond = false
  @ObservationIgnored private var loading = false
  @ObservationIgnored private var settled = CGSize.zero
  @ObservationIgnored private var last: (offset: CGFloat, foot: CGFloat, height: CGFloat, view: CGFloat) = (0, 0, 0, 0)
  public init() {}

  private func ask(_ wish: (inout ScrollPosition) -> Void) { place = nil; setOut = .distantPast; wish(&position); asked += 1 }
  /// to the newest message
  public func jump(animated: Bool = true) {
    holdsEnd = true
    // a very long way is not animated: it would only blur past
    if animated && last.foot < 2400 { withAnimation(.easeOut(duration: 0.25)) { ask { $0.scrollTo(edge: .bottom) } } } else { ask { $0.scrollTo(edge: .bottom) } }
  }
  /// a chat was opened
  public func reset() { loading = false; jump(animated: false) }
  /// To one message, and light it up. words: to the words a search marked in it, which in a message taller than the screen may lie
  /// far from its middle
  public func show(_ message: String, words: Bool = false) {
    holdsEnd = false
    withAnimation(.easeOut(duration: 0.25)) { ask { $0.scrollTo(id: message, anchor: .center) } }
    setOut = .now
    let mine = asked
    if words { Task { await toWords(of: message, mine) } }
    // there: when the message is one of the last, the chat is at its end again
    Task { try? await Task.sleep(for: .seconds(0.5)); if asked == mine, !isHeld, atBottom, !holdsEnd { holdsEnd = true } }
    flash = message
    Task { try? await Task.sleep(for: .seconds(1.2)); if self.flash == message { withAnimation(.easeOut(duration: 0.3)) { self.flash = nil } } }
  }
  /// Where the words a search marked lie in the whole of the messages: message -> piece of text -> how far down
  @ObservationIgnored private var marks: [String: [UUID: CGFloat]] = [:]
  func marked(_ message: String, _ piece: UUID, at y: CGFloat?) {
    marks[message, default: [:]][piece] = y
    if marks[message]?.isEmpty == true { marks[message] = nil }
  }
  /// The way to the message has ended. Its first marked words are still out of sight: on to them
  private func toWords(of message: String, _ mine: Int) async {
    try? await Task.sleep(for: .seconds(0.35))
    guard asked == mine, !isHeld, byHand.timeIntervalSinceNow < -0.4, let y = marks[message]?.values.min() else { return }
    let room = min(40, last.view / 4)
    guard last.view > 0, y < last.offset + room || y > last.offset + last.view - room else { return }
    withAnimation(.easeOut(duration: 0.2)) { ask { $0.scrollTo(y: max(0, min(y - last.view / 2, last.height - last.view))) } }
    setOut = .now
  }
  /// further up (or down, below zero)
  public func move(by points: CGFloat) { holdsEnd = false; ask { $0.scrollTo(y: max(0, last.offset - points)) } }
  /// older messages are being fetched and will come in above: the same words stay under the eye then. false: nothing more comes
  public func waitsAbove(_ on: Bool) { loading = on; if on { holdsEnd = false } }
  /// something in the messages is about to open or close: its first line stays under the finger, what follows makes room
  public func stay() { move(by: 0) }
  /// the messages on the screen, the first one on top
  @ObservationIgnored var seen: [String] = []
  /// where one read before the width changed: which part of the whole, and in which message. Until something else moves the messages
  @ObservationIgnored private var place: (part: CGFloat, top: String?)?
  /// the window has another width and the words wrap anew: the same part of the whole stays on top, so a device turned back shows
  /// what it showed before. Where that is another message (long code beside long words): the first line of the one that was read
  func turned(_ foot: CGFloat, _ height: CGFloat, _ view: CGFloat) -> Bool {
    guard !holdsEnd, last.height > 0 else { return false }
    let p = place ?? (last.offset / last.height, seen.first)
    last = (p.part * height, foot, height, view)
    ask { $0.scrollTo(y: p.part * height) }
    place = p
    Task { try? await Task.sleep(for: .seconds(0.1)); if place != nil, last.height == height, let top = p.top, !seen.contains(top) { position.scrollTo(id: top, anchor: .top); asked += 1 } }
    return true
  }
  /// for a check: where it is
  public var numbers: String { "offset \(Int(last.offset)) height \(Int(last.height)) view \(Int(last.view)) foot \(Int(last.foot)) atBottom \(atBottom) holdsEnd \(holdsEnd)" }

  func saw(offset: CGFloat, foot: CGFloat, moved: Bool, up: Bool, height: CGFloat, view: CGFloat, hasOlder: Bool, loadOlder: @escaping () -> Void) {
    if loading, height > last.height {
      // older messages came in above: move down by just as much, in the same frame, so the same words stay under the eye
      loading = false
      let grown = height - last.height
      last = (offset + grown, foot - grown, height, view)
      ask { $0.scrollTo(y: offset + grown) }
      return
    }
    let shrank = height < last.height
    last = (offset, foot, height, view)
    settle(offset, foot)
    let end = foot < 48 || height <= view
    if atBottom != end { atBottom = end }
    let step = (max(0, foot) / 40).rounded() * 40
    if below != step { below = step }
    if !moved {
      // what had been opened is closed again, and the end is back on the screen
      if shrank, end, !holdsEnd, !loading { holdsEnd = true }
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
      place = nil
      // the smallest pull upwards lets go of the end, also while an answer runs in; reaching the end takes hold again
      let hold = up ? foot < 4 : end
      if holdsEnd != hold { holdsEnd = hold }
    } else if setOut.timeIntervalSinceNow > -0.5 {
      // on the way to a message
    } else if holdsEnd, !end, sized.timeIntervalSinceNow > -0.4 {
      // the scroll view's own correction after the window or the text changed size: back to the end, a few times at most
      if tries < 4 { tries += 1; ask { $0.scrollTo(edge: .bottom) } }
    } else if holdsEnd != end { holdsEnd = end }
  }
  /// The end stands above the text field with nothing under it, and no hand did that: seen once in many starts. Back to the end, when the
  /// screen has come to rest
  func settle(_ offset: CGFloat, _ foot: CGFloat) {
    guard foot < -1, offset > 1, !beyond else { return }
    beyond = true
    Task { try? await Task.sleep(for: .seconds(0.4)); beyond = false; if last.foot < -1, last.offset > 1, !isHeld, byHand.timeIntervalSinceNow < -0.4 { ask { $0.scrollTo(edge: .bottom) } } }
  }
}

/// the messages of one chat. Opens at the newest one, stays there while an answer grows, stays still when the person
/// reads further up, and asks for older messages near the top without a jump. Give every message `.message(message.id)`; messages in
/// a stack of the look's own need `.scrollTargetLayout()` on that stack, else a turned device loses the place.
public struct ChatScroll<Content: View>: View {
  @Bindable var scroller: ChatScroller
  let hasOlder: Bool, loadOlder: () -> Void
  /// where a chat stands that is shorter than its room
  let short: UnitPoint
  /// older messages cost nothing here: they come by themselves until the room is full, because what has no way up cannot be scrolled to
  let fills: Bool
  let content: Content
  public init(_ scroller: ChatScroller, hasOlder: Bool, short: UnitPoint = .bottom, fills: Bool = true, loadOlder: @escaping () -> Void, @ViewBuilder content: () -> Content) { self.scroller = scroller; self.hasOlder = hasOlder; self.short = short; self.fills = fills; self.loadOlder = loadOlder; self.content = content() }
  /// view: how much of the messages can be seen, without the bars over them (a text field that grows, a keyboard)
  private struct Seen: Equatable { var offset: CGFloat, height: CGFloat, view: CGFloat, foot: CGFloat, width: CGFloat }
  public var body: some View {
    let _ = scroller.asked
    ScrollView(.vertical) { VStack(spacing: 0) { content }.coordinateSpace(.named(MarkedWords.space)).scrollTargetLayout().thinScrollers().hearsHand(scroller) }
      .environment(\.marking, scroller)
      .scrollPosition(Binding(get: { scroller.position }, set: { scroller.position = $0 }))
      .defaultScrollAnchor(.bottom, for: .initialOffset)
      .defaultScrollAnchor(short, for: .alignment)
      // when the content grows: hold the lower edge while reading the end, the upper edge while reading further up
      .defaultScrollAnchor(scroller.holdsEnd ? .bottom : .top, for: .sizeChanges)
      .onScrollTargetVisibilityChange(idType: String.self, threshold: 0.05) { scroller.seen = $0 }
      .onScrollGeometryChange(for: Seen.self) { g in
        let tall = Self.tall(g)
        return Seen(offset: g.contentOffset.y + Self.top(g.contentInsets), height: g.contentSize.height, view: tall - Self.bars(g.contentInsets), foot: g.contentSize.height + g.contentInsets.bottom - (g.contentOffset.y + tall), width: g.containerSize.width)
      } action: { old, new in if new.width != old.width, scroller.turned(new.foot, new.height, new.view) { return }; if fills, hasOlder, new.height > 0, new.view > 0, new.height <= new.view { loadOlder() }; scroller.saw(offset: new.offset, foot: new.foot, moved: new.height == old.height && new.view == old.view, up: new.offset < old.offset, height: new.height, view: new.view, hasOlder: hasOlder, loadOlder: loadOlder) }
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
  /// scrollTo(y:) counts from under the upper bar, contentOffset from the upper edge of the screen
  private static func top(_ i: EdgeInsets) -> CGFloat {
    #if os(iOS)
    i.top
    #else
    0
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

extension EnvironmentValues {
  @Entry fileprivate var marking: ChatScroller?
  @Entry fileprivate var messageID: String?
}
extension View {
  /// one message of a chat: what scrolls to it finds it by this, and the words a search marks in it know whose they are
  public func message(_ id: String) -> some View { environment(\.messageID, id).id(id) }
  /// tells the chat where the first marked words of a piece of text are. part: how far down in it, 0 its top, 1 its foot; nil: none in it
  func tellsMark(_ part: CGFloat?) -> some View { background { if let part { MarkedWords(part: part) } } }
}
private struct MarkedWords: View {
  static let space = "messages"
  let part: CGFloat
  @Environment(\.marking) private var scroller
  @Environment(\.messageID) private var message
  @State private var me = UUID()
  var body: some View {
    let part = part
    Color.clear.accessibilityHidden(true)
      .onGeometryChange(for: CGFloat.self) { let f = $0.frame(in: .named(Self.space)); return f.minY + f.height * part } action: { if let message { scroller?.marked(message, me, at: $0) } }
      .onDisappear { if let message { scroller?.marked(message, me, at: nil) } }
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
