import AppKit
import OracleCore
import OracleKit
import SwiftUI

/// the open chat: header, topics, messages, text field
struct ChatView: View {
  let nav: Nav
  /// room for the window's three buttons, when nothing else is on their left
  var lead: CGFloat = 0
  /// a window of its own has no list to bring back
  var alone = false
  @State private var dropping = false
  /// how much lower the messages' room got in the last moment
  @State private var lost: CGFloat = 0
  @State private var settling: Task<Void, Never>?
  /// when the end of the chat went out of sight
  @State private var leftEnd = Date.distantPast
  @State private var end = EndMark.Place()
  var body: some View {
    if let c = nav.conversation, let chat = nav.current {
      GeometryReader { g in
        let lane = min(760, g.size.width - 24)
        VStack(spacing: 0) {
          ChatHeader(nav: nav, chat: chat, c: c, lead: lead, alone: alone)
          if chat.kind == .oracle || chat.kind == .topic { ChatTabs(nav: nav, chat: chat).id(chat.parent ?? chat.id) }
          if nav.find != nil { FindBar(nav: nav, c: c).frame(maxWidth: lane).padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 6) }
          ZStack {
            switch c.phase {
            case .loading: ChatLoading(chat: chat)
            case .failed(let why): ChatFailed(nav: nav, chat: chat, why: why)
            case .ready: if c.isEmpty, chat.asks.isEmpty { ChatEmpty(nav: nav, chat: chat) } else { Lane(nav: nav, c: c, chat: chat, lane: lane, pane: g.size.width, end: end) }
            }
          }.frame(maxWidth: .infinity, maxHeight: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { old, new in if new < old, nav.find == nil { shrank(old - new) } }
            .onChange(of: nav.scroller.atBottom) { if !nav.scroller.atBottom { leftEnd = .now } }
          Composer(nav: nav, c: c, chat: chat).frame(maxWidth: lane).padding(.horizontal, 12).padding(.bottom, 10).id(chat.id)
        }
      }
      .overlay { if dropping { DropCover(tint: chat.tint) } }
      .takesFiles(over: $dropping) { nav.store.attach($0, to: c.id); nav.focus.take() }
    } else { NoChat(nav: nav, lead: lead) }
  }

  /// a taller text field, a plan above it, a smaller window: the end of the chat stays in sight when it was
  private func shrank(_ by: CGFloat) {
    let held = nav.scroller.atBottom || Date.now.timeIntervalSince(leftEnd) < 0.3 || lost > 0
    lost += by
    settling?.cancel()
    settling = Task {
      // more than once: the plan, the line in the chat and the text field do not all change in one moment
      for wait in [40, 120, 300] {
        try? await Task.sleep(for: .milliseconds(wait))
        guard !Task.isCancelled else { return }
        if held, end.gap > 0.5, end.gap <= lost + 120 { end.go() }
      }
      lost = 0
    }
  }
}

/// the messages. It does not read the running turn, so words that stream in do not draw a long chat anew
private struct Lane: View {
  let nav: Nav, c: Conversation, chat: Chat, lane: CGFloat, pane: CGFloat, end: EndMark.Place
  /// the newest message there was while the end was on the screen: what comes later is news
  @State private var seen: String?
  @State private var kept = Kept()
  var body: some View {
    let rows = kept.join(c.rows, reading: !nav.scroller.atBottom), last = rows.last?.id, hits = nav.hits, hit = hits.indices.contains(nav.hit) ? hits[hits.count - 1 - nav.hit] : nil
    ChatScroll(nav.scroller, hasOlder: c.hasOlder, loadOlder: { nav.store.loadOlder(c.id) }) {
      VStack(spacing: 0) {
        if c.hasOlder { Button(L("ดูข้อความก่อนหน้า", "Older messages")) { nav.store.loadOlder(c.id) }.buttonStyle(SoftButton(kind: .plain, height: 28)).padding(.vertical, 4) }
        ForEach(rows) { r in MessageRow(nav: nav, chat: chat, row: r, lane: lane, isHit: r.id == hit).message(r.id) }
        LiveTurnView(nav: nav, c: c, chat: chat, lane: lane)
        ForEach(chat.asks) { AskCard(ask: $0, chat: chat, nav: nav).frame(maxWidth: 520, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 12).id($0.id) }
        WorkingLine(nav: nav, c: c, chat: chat)
      }.scrollTargetLayout()
      .frame(width: lane).frame(width: pane).padding(.top, 8).padding(.bottom, 20).background(alignment: .bottom) { EndMark(place: end).frame(height: 1) }
    }
    .id(c.id)
    // wide code scrolls sideways; a mouse would give it a thick grey bar
    .scrollIndicators(.never, axes: .horizontal)
    // the content is as wide as the pane, not as the room a mouse's wide scroller leaves at first: else it sits 8 pt off
    .frame(width: pane, alignment: .leading)
    // words run out under the header instead of being cut there
    .overlay(alignment: .top) { LinearGradient(colors: [T.page, T.page.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 12).allowsHitTesting(false) }
    .overlay(alignment: .bottom) { if !nav.scroller.atBottom, nav.scroller.below > 120 { ToNewest(count: news(rows)) { nav.scroller.jump() }.padding(.bottom, 8).transition(.opacity) } }
    .moves(.easeOut(duration: 0.16), nav.scroller.atBottom)
    .onChange(of: last, initial: true) { if nav.scroller.atBottom { seen = last } }
    .onChange(of: nav.scroller.atBottom) { if nav.scroller.atBottom { seen = last } }
  }
  private func news(_ rows: [LaneRow]) -> Int {
    guard let seen, let i = rows.lastIndex(where: { $0.id == seen }) else { return 0 }
    return rows[(i + 1)...].filter { $0.message.author == .oracle }.count
  }
}

/// The core holds the newest 60 messages: each new one drops the oldest, and all the others would move up under the eyes of
/// a person who reads further up. The dropped ones stay until the end of the chat is on the screen again
@MainActor private final class Kept {
  private var rows: [LaneRow] = []
  func join(_ new: [LaneRow], reading: Bool) -> [LaneRow] {
    var out = new
    if reading, let first = new.first, let i = rows.firstIndex(where: { $0.id == first.id }), i > 0 { out = rows[..<i] + new }
    rows = out
    return out
  }
}

private struct ToNewest: View {
  let count: Int, action: () -> Void
  @State private var over = false
  var body: some View {
    Button(action: action) {
      HStack(spacing: 6) {
        Image(systemName: "arrow.down").font(.system(size: 12, weight: .semibold))
        Txt(count > 0 ? L("ข้อความใหม่", "New messages") : L("ล่าสุด", "Newest"), .button, T.text)
        if count > 0 { CountChip(count: count) }
      }.foregroundStyle(T.text).padding(.horizontal, 14).frame(height: 32).background(over ? T.hover : T.raised, in: .capsule).overlay(Capsule().strokeBorder(T.strongLine)).shadow(color: .black.opacity(0.1), radius: 6, y: 2).contentShape(Capsule())
    }.buttonStyle(.plain).hand().onHover { over = $0 }.help(L("ไปข้อความล่าสุด  ⌘↓", "Go to the newest  ⌘↓"))
  }
}

/// files over the chat: the whole of it takes them
private struct DropCover: View {
  let tint: RGB
  var body: some View {
    ZStack {
      T.page.opacity(0.7)
      tint.color.opacity(0.14)
      RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(tint.color, style: StrokeStyle(lineWidth: 2, dash: [7, 5])).padding(8)
      Label { Txt(L("วางไฟล์ที่นี่", "Drop files here"), .cardTitle, T.text) } icon: { Image(systemName: "paperclip") }.foregroundStyle(T.text).padding(.horizontal, 18).padding(.vertical, 10).raisedCard()
    }.allowsHitTesting(false)
  }
}

/// a chat in a window of its own: no rail and no list
struct ChatWindow: View {
  let nav: Nav
  @AppStorage("panelWidth") private var panelWidth = 320.0
  var body: some View {
    GeometryReader { g in
      let docked = nav.panel != nil && g.size.width - panelWidth >= Panes.chat
      HStack(spacing: 0) {
        ChatView(nav: nav, lead: 78, alone: true).frame(maxWidth: .infinity)
        if docked { SidePanel(nav: nav, width: $panelWidth, floats: false) }
      }
      .overlay(alignment: .trailing) { if nav.panel != nil, !docked { SidePanel(nav: nav, width: .constant(min(panelWidth, g.size.width - 40)), floats: true) } }
    }
    .background(T.page).layers(nav).ignoresSafeArea().frame(minWidth: 420, minHeight: 480).trafficLights(x: 12, y: 19)
  }
}

/// knows how far the end of the chat really is below its room, and goes there. After a smaller room SwiftUI's own numbers
/// say "at the end" while the last line is still covered, and then its scrollTo does nothing
struct EndMark: NSViewRepresentable {
  @MainActor final class Place { weak var view: NSView? }
  let place: Place
  func makeNSView(context: Context) -> NSView { let v = NSView(); place.view = v; return v }
  func updateNSView(_ v: NSView, context: Context) { place.view = v }
}
extension EndMark.Place {
  var gap: CGFloat { view?.enclosingScrollView.map { ($0.documentView?.bounds.height ?? 0) - $0.contentView.bounds.maxY } ?? 0 }
  func go() {
    guard let s = view?.enclosingScrollView else { return }
    s.contentView.scroll(to: NSPoint(x: s.contentView.bounds.minX, y: s.contentView.bounds.minY + gap))
    s.reflectScrolledClipView(s.contentView)
  }
}
