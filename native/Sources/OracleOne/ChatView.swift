import OracleCore
import OracleKit
import SwiftUI

/// one conversation: its head, its messages (or its terminal in their place), and the text field that floats over their end
struct ChatView: View {
  let nav: Nav
  /// room for the window's own buttons, when the chat starts at the window's left edge
  var lead: CGFloat = 0
  var showsList = false
  @State private var width: CGFloat = 800
  /// how tall the text field and what stands on it are: the messages end above it
  @State private var foot: CGFloat = 76
  @State private var end = EndKeeper()
  @State private var dropping = false
  var body: some View {
    VStack(spacing: 0) {
      if let c = nav.conversation, let chat = nav.current {
        let inset: CGFloat = width < 560 ? 16 : 24, column = min(840, width - 2 * inset)
        ChatHeader(nav: nav, chat: chat, lead: lead, showsList: showsList)
        ZStack(alignment: .top) {
          if nav.page == .screen, let b = Here.board.body(chat.id), !b.pane.isEmpty { ScreenView(b: b, foot: foot) }
          else if nav.page == .all, let all = Everywhere(Here.board.soul(of: chat.id), nav) { AllLane(nav: nav, all: all, column: column, foot: foot) }
          else { ChatLane(nav: nav, c: c, chat: chat, column: column, foot: foot) }
          VStack(spacing: 0) {
            Spacer(minLength: 0)
            if nav.page != .screen { ChatJump(nav: nav, c: c).padding(.bottom, 10) }
            Composer(nav: nav, c: c, chat: chat).frame(maxWidth: 840).padding(.horizontal, inset).padding(.bottom, 16).frame(maxWidth: .infinity)
              .background(alignment: .bottom) { VStack(spacing: 0) { LinearGradient(colors: [T.page.opacity(0), T.page], startPoint: .top, endPoint: .bottom).frame(height: 20); T.page }.frame(height: 50).allowsHitTesting(false) }
              .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { foot = $0 }
          }
          if dropping { ChatDrop() }
          if nav.find != nil { FindBar(nav: nav, c: c).padding(.top, 8).padding(.horizontal, 12).frame(maxWidth: .infinity, alignment: .trailing) }
        }
      } else {
        HStack { if showsList { ShowList(nav: nav).padding(.leading, lead) }; Spacer() }.frame(height: 52).background(Color.clear.dragsWindow())
        ChatNone(nav: nav)
      }
    }
    .onGeometryChange(for: CGSize.self) { $0.size } action: { width = $0.width; end.resized(nav.scroller) }
    .onChange(of: nav.scroller.atBottom) { _, now in end.saw(now) }
    .onChange(of: nav.chat) { end.saw(true) }
    // a chat opened before its last line was known is read once the line is there
    .onChange(of: nav.current?.last?.id) { if let id = nav.chat, nav.store.open == id, nav.store.isFront { nav.store.markRead(id) } }
    .takesFiles(over: $dropping) { if let id = nav.chat, Here.board.body(id)?.pane.isEmpty == false { nav.store.attach($0, to: id); nav.focus.take() } }
    // somebody one looked at stands in the list of lately, too
    .onChange(of: nav.chat, initial: true) { if let b = Here.board.body(nav.chat), let s = Here.board.soul(of: nav.chat), Talked.time(b, nav.current, in: s) == 0 { Talked.touch(b) } }
  }
}

/// Whoever reads the newest message still does when the window or a panel changes the width. The scroll view alone loses
/// the end on a big step, because the text wraps anew after it has moved.
@MainActor private final class EndKeeper {
  private var atEnd = true, busy = false, turn = 0
  func saw(_ now: Bool) { if !busy { atEnd = now } }
  func resized(_ s: ChatScroller) {
    guard atEnd else { return }
    busy = true
    turn += 1
    let mine = turn
    // never from inside the layout that told us: a scroll position set there starts the next layout, without an end
    Task {
      try? await Task.sleep(for: .seconds(0.06))
      if !s.atBottom { s.jump(animated: false) }
      try? await Task.sleep(for: .seconds(0.12))
      guard mine == turn else { return }
      s.jump(animated: false)
      try? await Task.sleep(for: .seconds(0.06))
      if mine == turn { busy = false }
    }
  }
}

/// back to the newest message; says so when something came meanwhile
private struct ChatJump: View {
  let nav: Nav, c: Conversation
  @State private var seen: String?
  var body: some View {
    let s = nav.scroller, last = c.messages.last?.id, news = seen != nil && last != seen
    ZStack {
      if s.below >= 200 {
        Button { s.jump() } label: {
          HStack(spacing: 6) { Image(systemName: "arrow.down").font(.system(size: 13, weight: .semibold)); if news { Text(L("ข้อความใหม่", "New message")) } }
        }.buttonStyle(JumpStyle(wide: news)).help(L("ไปข้อความล่าสุด ⌘↓", "To the newest ⌘↓")).accessibilityLabel(L("ไปข้อความล่าสุด", "To the newest message"))
          .transition(.opacity.combined(with: .offset(y: 6)))
      }
    }
    .moves(.easeOut(duration: 0.18), s.below >= 200)
    .onChange(of: s.atBottom, initial: true) { _, now in seen = now ? nil : last }
    .onChange(of: c.id) { seen = nil }
  }
}
private struct JumpStyle: ButtonStyle {
  let wide: Bool
  func makeBody(configuration c: Configuration) -> some View {
    c.label.font(.system(size: 13, weight: .medium)).foregroundStyle(wide ? T.accentText : T.text).padding(.horizontal, wide ? 14 : 0).frame(minWidth: 36, minHeight: 36)
      .background(T.sheet, in: .capsule).overlay(Capsule().strokeBorder(T.ink(0.12), lineWidth: 0.5)).shadow(color: Floating.shadow, radius: 6, y: 3)
      .scaleEffect(c.isPressed ? 0.96 : 1).contentShape(Capsule()).hand()
  }
}

/// what floats throws a soft shadow in light, and none in dark (the hair line is enough there)
enum Floating { static let shadow = Color(light: "#000000", dark: "#000000", lightAlpha: 0.08, darkAlpha: 0) }

private struct ChatDrop: View {
  var body: some View {
    RoundedRectangle(cornerRadius: 18, style: .continuous).fill(T.page.opacity(0.85))
      .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(T.accent, style: StrokeStyle(lineWidth: 2, dash: [7, 5])))
      .overlay { VStack(spacing: 8) { Image(systemName: "paperclip").font(.system(size: 22, weight: .medium)).foregroundStyle(T.accentText); Txt(L("วางเพื่อแนบ", "Drop to attach"), .cardTitle, T.text) } }
      .padding(12).allowsHitTesting(false)
  }
}
