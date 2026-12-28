import OracleCore
import OracleKit
import SwiftUI

/// One conversation, or its terminal in the place of the messages. The text field at the bottom floats over both
struct ChatView: View {
  let nav: Nav, id: ChatID
  @State private var size = CGSize(width: 390, height: 800)
  @State private var picks: Message?
  @State private var dropping = false
  private var isNarrow: Bool { Room.of(size.width) == .narrow }
  var body: some View {
    let c = nav.store.conversation(id), chat = nav.store.chat(id).map(Here.dress)
    Group {
      if let chat {
        if nav.page == .screen, let b = Here.board.body(id), !b.pane.isEmpty { screen(b, c, chat) } else { talk(c, chat) }
      }
      // the list is here and this chat is not in it
      else if nav.store.isListed { ChatNone(nav: nav) }
      else { ZStack { if nav.store.isOff { ChatLost(nav: nav, c: c, why: "") } else { ChatWaits() } }.background(T.page) }
    }
    .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
    .overlay { if dropping { DropHere() } }
    .takesFiles(over: $dropping) { if Here.board.body(id)?.pane.isEmpty == false { nav.store.attach($0, to: id); nav.focus.take() } }
    .sheet(item: $picks) { m in SelectSheet(message: m) { picks = nil } }
    .navigationTitle(chat?.name ?? "").navigationBarTitleDisplayMode(.inline)
    .toolbar { if let chat { ChatTools(nav: nav, chat: chat, isNarrow: size.width < (nav.isSplit && !nav.listHidden ? 560 : 720), isTight: size.width < 450 && UIDevice.current.userInterfaceIdiom == .pad) }; OthersWait(nav: nav, id: id) }
    // a chat opened before its last line was known is read once the line is there
    .onChange(of: chat?.last?.id) { if nav.store.open == id, nav.store.isFront { nav.store.markRead(id) } }
  }
  private var side: CGFloat { isNarrow ? 12 : 24 }
  private var column: CGFloat { max(200, min(720, size.width - 2 * side)) }

  private func foot<V: View>(_ c: Conversation, _ chat: Chat, _ v: V) -> some View {
    v.background(T.page).scrollEdgeEffectStyle(.soft, for: .bottom).scrollEdgeEffectStyle(.softTop, for: .top)
      .safeAreaBar(edge: .bottom, spacing: 0) {
        Group { if nav.find != nil { FindBar(nav: nav, c: c) } else { Composer(nav: nav, c: c, chat: chat, most: size.height * 0.3) } }
          .frame(maxWidth: column + 8).padding(.horizontal, side - 4).padding(.vertical, 8)
      }
  }
  private func screen(_ b: OracleCore.Body, _ c: Conversation, _ chat: Chat) -> some View {
    foot(c, chat, terminal(b))
  }
  private func terminal(_ b: OracleCore.Body, note: String? = nil) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      if let note { Txt(note, .preview, T.text2).padding(.horizontal, 6) }
      Txt([b.computer, b.hsession, b.pane, (b.cwd as NSString).lastPathComponent].filter { !$0.isEmpty }.joined(separator: " · "), .small, T.text2).lineLimit(1).truncationMode(.middle).padding(.horizontal, 6)
      TerminalText(b: b, least: 10, most: 14).background(T.side, in: .rect(cornerRadius: T.corner, style: .continuous)).clipShape(.rect(cornerRadius: T.corner, style: .continuous))
    }.padding(.horizontal, isNarrow ? 8 : 16).padding(.top, 8).frame(maxWidth: .infinity, maxHeight: .infinity)
  }
  private func talk(_ c: Conversation, _ chat: Chat) -> some View {
    foot(c, chat, Group {
      if c.phase == .loading, c.messages.isEmpty, c.turn == nil { ChatWaits() }
      else if case .failed(let why) = c.phase, c.messages.isEmpty { if why == "no transcript", let b = Here.board.body(id), !b.pane.isEmpty { terminal(b, note: L("แชทนี้ไม่มีบทสนทนาให้อ่าน นี่คือจอเทอร์มินัลของมัน", "There is no transcript of this chat. This is its terminal")) } else { ChatLost(nav: nav, c: c, why: why) } }
      else if c.isEmpty, chat.asks.isEmpty { ChatEmpty(nav: nav, chat: chat) }
      // (VoiceOver comes to the button after the messages: read first, it lies over them and cannot be pressed)
      else { lane(c, chat).overlay(alignment: .bottom) { Newest(nav: nav, c: c).frame(maxWidth: column, alignment: .trailing).padding(.bottom, 12).accessibilitySortPriority(-1) } }
    }.mark(.chat))
  }

  private func lane(_ c: Conversation, _ chat: Chat) -> some View {
    let rows = c.rows, hits = nav.hits, now = hits.isEmpty ? nil : hits[hits.count - 1 - min(nav.hit, hits.count - 1)], who = LaneChat(chat), column = column
    // what was said before could not be fetched, or was not read: then this is not the start of the chat
    var isWhole: Bool { if case .failed = c.phase { return false }; return !c.hasOlder && !c.messages.prefix(2).contains { $0.id.hasPrefix("cut-") || $0.id.hasPrefix("gap-") } }
    return ChatScroll(nav.scroller, hasOlder: c.hasOlder, loadOlder: { nav.store.loadOlder(id) }) {
      if isWhole { Txt(L("จุดเริ่มต้นของแชท", "The start of this chat"), .small, T.text2).padding(.top, 20) }
      else if c.hasOlder { ProgressView().padding(.vertical, 20).accessibilityLabel(L("กำลังเปิดข้อความเก่า", "Loading older messages")) }
      ForEach(rows) { r in
        OneMessage(nav: nav, row: r, chat: who, width: column, find: nav.find ?? "", isHit: r.id == now) { picks = $0 }.equatable().lane(column).message(r.id)
      }
      if let m = rows.last?.message, let f = m.failure, chat.asks.isEmpty, c.turn == nil { FailureCard(failure: f, at: m.at, chat: chat, nav: nav).padding(.top, 16).lane(column) }
      if let t = c.turn {
        LiveRow(nav: nav, turn: t, chat: chat, width: column).lane(column)
        // what was begun in the terminal, or by another oracle, stops as it does there
        if !c.canStop, chat.state.isWorking, chat.asks.isEmpty { StopThere(c: c).lane(column) }
      }
      ForEach(chat.asks) { AskCard(ask: $0, chat: chat, nav: nav).padding(.top, 16).lane(column).transition(.opacity.combined(with: .offset(y: 8))) }
      Color.clear.frame(height: 16)
    }
  }
}
extension View {
  /// in the chat's column
  fileprivate func lane(_ column: CGFloat) -> some View { frame(maxWidth: .infinity, alignment: .leading).frame(width: column).frame(maxWidth: .infinity) }
}

/// Esc in the terminal of this chat
private struct StopThere: View {
  let c: Conversation
  @State private var busy = false
  var body: some View {
    Button(L("หยุด", "Stop"), systemImage: "stop.fill") { busy = true; Touch.sent(); Task { do { try await Here.reach.interrupt(Here.board.body(c.id)?.id ?? "") } catch { c.problem = error.localizedDescription }; busy = false } }
      .buttonStyle(Pill()).disabled(busy).padding(.top, 8).accessibilityHint(L("กด Esc ในเทอร์มินัลของแชทนี้", "Presses Esc in this chat's terminal"))
  }
}

/// back to the newest message; says so when something came meanwhile. Not while one searches: that has its own way up and down
private struct Newest: View {
  let nav: Nav, c: Conversation
  @State private var seen: String?
  var body: some View {
    let s = nav.scroller, last = c.messages.last?.id, news = seen != nil && last != seen, away = s.below >= 200 && nav.find == nil
    ZStack {
      if away {
        Button { s.jump() } label: {
          HStack(spacing: 8) { Image(systemName: "arrow.down").font(.system(size: 16, weight: .semibold)); if news { Text(L("ข้อความใหม่", "New message")).font(.subheadline.weight(.semibold)) } }
            .foregroundStyle(news ? T.accentText : T.text).padding(.horizontal, news ? 16 : 0).frame(minWidth: 44, minHeight: 44).contentShape(Capsule())
        }.buttonStyle(.plain).glassEffect(.regular.interactive(), in: .capsule).mark(.newest).accessibilityLabel(news ? L("มีข้อความใหม่ ไปข้อความล่าสุด", "New message, go to the newest") : L("ไปข้อความล่าสุด", "To the newest message"))
          .transition(.opacity.combined(with: .scale(scale: 0.8)))
      }
    }
    .moves(.easeOut(duration: 0.18), away).moves(.easeOut(duration: 0.18), news)
    .onChange(of: s.atBottom, initial: true) { _, now in seen = now ? nil : last }
  }
}

/// What a pane shows right now, asked for every two seconds. As large as reads well, and smaller for a wide terminal; one far too wide scrolls
/// to the side
struct TerminalText: View {
  let b: OracleCore.Body, least: CGFloat, most: CGFloat
  @State private var words: String?
  @State private var why: String?
  @Environment(\.scenePhase) private var phase
  var body: some View {
    GeometryReader { g in
      let text = why ?? words ?? "", edge: CGFloat = 14, size = fit(text, g.size.width - 2 * edge)
      ScrollView([.horizontal, .vertical]) {
        Text(text).font(.system(size: size, design: .monospaced)).foregroundStyle(why == nil ? T.text : T.danger).lineSpacing(size * 0.2).textSelection(.enabled).fixedSize()
          .padding(edge).frame(minWidth: g.size.width, minHeight: g.size.height, alignment: .bottomLeading)
      }.defaultScrollAnchor(.bottomLeading).scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
    }
    .task(id: b.id) { (words, why) = (nil, nil) }
    // nobody looks at it while the app lies behind another one
    .task(id: "\(b.id) \(phase == .active)") {
      while phase == .active || words == nil, !Task.isCancelled {
        do { let s = try await Here.reach.screen(b.id); (words, why) = (s.replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression).trimmingCharacters(in: .newlines), nil) } catch { if !Task.isCancelled { why = Say.problem(error.localizedDescription) } }
        try? await Task.sleep(for: .seconds(2))
      }
    }
  }
  private func fit(_ s: String, _ width: CGFloat) -> CGFloat {
    let longest = s.split(separator: "\n").map { $0.reversed().drop { " ─━".contains($0) }.count }.max() ?? 0
    return longest == 0 ? most : min(most, max(least, width / (CGFloat(longest) * 0.602)))
  }
}
