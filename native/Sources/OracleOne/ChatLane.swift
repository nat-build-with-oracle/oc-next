import OracleCore
import OracleKit
import SwiftUI

/// the messages in one centred column, then what waits for an answer, then what is being done now
struct ChatLane: View {
  let nav: Nav, c: Conversation, chat: Chat, column: CGFloat, foot: CGFloat
  var body: some View {
    if c.phase == .loading, c.messages.isEmpty, c.turn == nil { ChatWaits() }
    else if case .failed(let why) = c.phase, c.messages.isEmpty {
      // an agent that writes down nothing we can read still has a terminal
      if why == "no transcript", let b = Here.board.body(chat.id), !b.pane.isEmpty { ScreenView(b: b, foot: foot) } else { ChatLost(nav: nav, c: c, why: why) }
    }
    else if c.isEmpty, chat.asks.isEmpty { ChatEmpty(nav: nav, c: c, chat: chat, foot: foot) }
    else {
      let hits = nav.hits, now = hits.isEmpty ? nil : hits[hits.count - 1 - min(nav.hit, hits.count - 1)], rows = c.rows
      ChatScroll(nav.scroller, hasOlder: c.hasOlder, loadOlder: { nav.store.loadOlder(c.id) }) {
        Color.clear.frame(height: 10)
        if !c.hasOlder, !unread, !cut { Txt(L("จุดเริ่มต้นของแชท", "The start of this chat"), .small, T.text3).padding(.vertical, 6).lane(column, top: 0, .center) }
        ForEach(rows) { r in
          BubbleRow(nav: nav, row: r, chat: BubbleChat(chat), column: column, find: nav.find ?? "", isHit: r.id == now).equatable()
            .lane(column, top: 0).message(r.id)
        }
        if let f = failed(rows), chat.asks.isEmpty, c.turn == nil { FailureCard(message: f, chat: chat, nav: nav).lane(column) }
        LiveView(nav: nav, c: c, chat: chat, column: column).lane(column, top: 0)
        ForEach(chat.asks) { a in AskCard(ask: a, chat: chat, nav: nav).lane(column).transition(.opacity.combined(with: .offset(y: 6))) }
        Color.clear.frame(height: foot + 14)
      }
    }
  }
  /// what was said before could not be fetched: then this is not the start of the chat, only what was typed since
  private var unread: Bool { if case .failed = c.phase { return true }; return false }
  /// it begins further up than what was read
  private var cut: Bool { c.messages.first.map { $0.author == .note && $0.id.hasPrefix("cut-") || $0.id.hasPrefix("gap-") } ?? false || c.messages.dropFirst().first?.id.hasPrefix("gap-") == true }
  /// only the newest failure offers its way out; older ones are a line in the past
  private func failed(_ rows: [LaneRow]) -> Message? { rows.last.flatMap { $0.message.failure == nil ? nil : $0.message } }
}

extension View {
  /// in the chat's column
  func lane(_ column: CGFloat, top: CGFloat = 14, _ side: Alignment = .leading) -> some View { frame(maxWidth: .infinity, alignment: side).padding(.top, top).frame(width: column).frame(maxWidth: .infinity) }
}

/// the answer being made: its plan, what it did so far, its words, and one line that says what it does now
private struct LiveView: View {
  let nav: Nav, c: Conversation, chat: Chat, column: CGFloat
  var body: some View {
    if let t = c.turn {
      let who = t.name.flatMap { n in chat.members.first { $0.name == n } }
      VStack(alignment: .leading, spacing: 8) {
        if !t.steps.isEmpty { StepsFold(nav: nav, id: t.id, steps: t.steps, words: L("ทำไปแล้ว \(t.steps.count) ขั้น", t.steps.count == 1 ? "1 step so far" : "\(t.steps.count) steps so far"), live: true) }
        if !t.plan.isEmpty { PlanCard(plan: t.plan, live: true) }
        if !t.text.isEmpty { Bubble(mine: false, top: true, bottom: true, face: Here.face(chat)) { MarkdownView(t.text, style: T.markdown).equatable() }.frame(maxWidth: BubbleWidth.of(t.text, column), alignment: .leading) }
        if chat.asks.isEmpty { working(t, who) }
      }
      .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 12)
    }
  }
  private func working(_ t: LiveTurn, _ who: Member?) -> some View {
    let face = who?.face ?? Here.face(chat)
    return HStack(spacing: 10) {
      FaceView(face, size: 24).padding(4).overlay { SpinArc(Tint.of(face).name, width: 2, part: 0.7) }
      Txt(t.name.map { L("\($0) กำลังตอบ", "\($0) is answering") } ?? Say.doing(t.doing), .body, T.text2).lineLimit(1)
      RunningClock(since: t.since).font(Role.small.font).foregroundStyle(T.text3).fixedSize()
      // what was begun in the terminal, or by another oracle, stops as it does there
      if !c.canStop, chat.state.isWorking { StopThere(c: c) }
    }.frame(minHeight: 36)
  }
}

/// a small symbol close to its word
struct TightLabel: LabelStyle {
  func makeBody(configuration c: Configuration) -> some View { HStack(spacing: 5) { c.icon.font(.system(size: 10, weight: .semibold)); c.title } }
}

/// Esc in the terminal of this chat
private struct StopThere: View {
  let c: Conversation
  @State private var busy = false
  var body: some View {
    Button(L("หยุด", "Stop")) { busy = true; Task { do { try await Here.reach.interrupt(Here.board.body(c.id)?.id ?? "") } catch { c.problem = error.localizedDescription }; busy = false } }
      .buttonStyle(Pill(kind: .quiet, height: 24)).disabled(busy).help(L("กด Esc ในเทอร์มินัลของแชทนี้", "Presses Esc in this chat's terminal"))
  }
}
