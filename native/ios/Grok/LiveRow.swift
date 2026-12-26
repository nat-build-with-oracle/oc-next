import OracleCore
import OracleKit
import SwiftUI

extension LiveTurn {
  /// a tool that still runs says more than "is answering"
  @MainActor var words: String { if let s = steps.last, s.kind == .tool, s.state == .running { Say.step(s).text } else { Say.doing(doing) } }
}
extension Chat {
  /// what the open chat says about its work, so that its row and its details say the same. nil: only the core's own words
  @MainActor func doing(_ nav: Nav) -> String? {
    guard state.isWorking, nav.chat == id, let t = nav.conversation?.turn else { return nil }
    guard kind == .group else { return t.words }
    return t.name.map { Say.doing(Doing(.write, detail: $0)) }
  }
}

/// The answer being made: one line that says what goes on now and opens into the steps so far, and the words growing
/// under it. When it is done the same line says how long it took.
struct LiveRow: View {
  let nav: Nav, c: Conversation, chat: Chat
  var body: some View {
    if let t = c.turn {
      VStack(alignment: .leading, spacing: 0) {
        if chat.kind == .group, let n = t.name { Speaker(name: n, chat: chat).padding(.bottom, 4) }
        // (whoever speaks in a group ends a moment after one stopped him)
        now(waits ? L("หยุดรอคำตอบของคุณ", "Stopped until you answer") : chat.kind != .group ? t.words : c.canStop ? L("กำลังตอบ", "Answering") : L("กำลังหยุด", "Stopping"), since: t.since, turn: t)
        if nav.openSteps.contains(t.id) { StepsList(steps: t.steps, plan: t.plan).padding(.bottom, 16) }
        else if let p = plan(t) { p.padding(.bottom, 12) }
        if !t.text.isEmpty { MarkdownView(t.text, style: T.markdown).equatable().frame(maxWidth: .infinity, alignment: .leading) }
      }.frame(maxWidth: .infinity, alignment: .leading).lane().padding(.top, 24).accessibilityElement(children: .contain).accessibilityLabel(t.name ?? chat.who(nav.store))
    } else if case .working(let d, let since) = chat.state, !isStopped {
      // the list knows it a moment before the transcript does
      now(Say.doing(d), since: since, turn: nil).frame(maxWidth: .infinity, alignment: .leading).lane().padding(.top, 24)
    }
  }
  private var waits: Bool { !chat.asks.isEmpty }
  /// and the other way round: an answer that was just stopped still counts as work there for some seconds
  private var isStopped: Bool { c.messages.last.map { $0.author == .note && $0.text == "stopped" } ?? false }

  private func now(_ words: String, since: Date, turn: LiveTurn?) -> some View {
    let steps = turn.map { $0.steps.count } ?? 0, more = steps > 0 || turn?.plan.isEmpty == false, open = turn.map { nav.openSteps.contains($0.id) } ?? false
    return Button { nav.scroller.stay(); if let t = turn { if open { nav.openSteps.remove(t.id) } else { nav.openSteps.insert(t.id) } } } label: {
      HStack(spacing: 10) {
        if waits { Sign("hand.raised.fill", 13, T.needsSign).slot(12) } else { PulseDots(T.text, size: 10, count: 1).frame(width: 12, height: 10) }
        Txt(words, Role(15, .medium, line: 20, thai: 24), waits ? T.needs : T.text).lineLimit(2).truncationMode(.middle).multilineTextAlignment(.leading)
        Clock(since: since)
        if more { Chevron(open: open) }
      }.frame(minHeight: 44)
    }.buttonStyle(Dims()).disabled(!more).accessibilityHint(more ? L("ดูว่าทำอะไรไปบ้าง", "Shows what was done so far") : "")
  }
  /// where it is in its plan, in one line
  private func plan(_ t: LiveTurn) -> Txt? {
    guard !t.plan.isEmpty else { return nil }
    let done = t.plan.count { $0.state == .done }, step = t.plan.first { $0.state == .doing } ?? t.plan.first { $0.state == .todo }
    return Txt(L("แผน \(done)/\(t.plan.count)", "Plan \(done)/\(t.plan.count)") + (step.map { "  " + $0.text } ?? ""), .preview, T.text2)
  }
}

/// something is under way: the dot, in the middle of a line of these letters, however large they are
struct Beat: View {
  let role: Role
  var size: CGFloat = 10
  var body: some View { Txt(" ", role, T.text).frame(width: size).overlay { PulseDots(T.text, size: size, count: 1) }.accessibilityHidden(true) }
}

/// a running clock in the small type
struct Clock: View {
  let since: Date
  var body: some View { RunningClock(since: since).lettered(.small).foregroundStyle(T.text2).fixedSize() }
}
