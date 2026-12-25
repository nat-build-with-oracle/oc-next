import OracleCore
import OracleKit
import SwiftUI

extension LiveTurn {
  /// a tool that still runs says more than "is answering", which the core gives for a followed turn that already has words
  var running: Step? {
    guard var s = steps.last, s.kind == .tool else { return nil }
    // followed through the transcript, a tool without a result still runs
    if !own, s.state == .ok, s.text?.isEmpty != false { s.state = .running }
    return s.state == .running ? s : nil
  }
  @MainActor var words: String { running.map { Say.step($0).text } ?? Say.doing(doing) }
}
extension Chat {
  /// what the open chat says about its work, so its row and the side panel say the same. nil: only the core's own words
  @MainActor func doing(_ nav: Nav) -> String? {
    guard state.isWorking, nav.chat == id, let t = nav.conversation?.turn else { return nil }
    // a group's row names who answers; the core forgets the name while its chat is open
    guard kind == .group else { return t.words }
    return t.name.map { Say.doing(Doing(.write, detail: $0)) }
  }
}

/// the answer being made: steps so far, the words as they come, the plan, and one line that says what goes on now
struct ChatLive: View {
  let nav: Nav, c: Conversation, chat: Chat
  var body: some View {
    if let t = c.turn {
      HStack(alignment: .top, spacing: 8) {
        if chat.kind == .group { Speaker(name: t.name, chat: chat, shows: true) }
        VStack(alignment: .leading, spacing: 8) {
          if let n = t.name { Txt(n, .section, T.ink(of: Speaker.face(n, chat))).padding(.leading, 4).padding(.bottom, -4) }
          if !t.steps.isEmpty { StepsFold(id: t.id, title: L("ทำไปแล้ว \(t.steps.count) ขั้น", t.steps.count == 1 ? "1 step so far" : "\(t.steps.count) steps so far"), failed: failed(t.steps), steps: t.steps, plan: [], nav: nav) }
          if !t.text.isEmpty { Bubble(text: t.text, files: [], own: false, live: t.doing.kind == .write && t.running == nil) }
          if !t.plan.isEmpty { PlanCard(plan: t.plan) }
          working(t)
        }
      }.lane(.leading).padding(.top, 16)
    } else if case .working(let d, let since) = chat.state {
      // the list knows it a moment before the transcript does
      line(Say.doing(d), since: since, waits: false).lane(.leading).padding(.top, 16)
    }
  }
  private func failed(_ s: [Step]) -> String? { let n = s.filter { $0.state == .failed }.count; return n == 0 ? nil : L("\(n) ผิดพลาด", "\(n) failed") }

  private func working(_ t: LiveTurn) -> some View {
    let waits = !chat.asks.isEmpty
    let words = waits ? L("หยุดรอคำตอบของคุณ", "Stopped until you answer") : chat.kind == .group ? L("กำลังตอบ", "Answering") : t.words
    return line(words, since: t.since, waits: waits)
  }
  private func line(_ words: String, since: Date, waits: Bool) -> some View {
    HStack(spacing: 8) {
      if waits { Image(systemName: "hand.raised.fill").font(.system(size: 11)).foregroundStyle(T.needs) } else { PulseDots(T.working, size: 8, count: 1) }
      Txt(words, .row, waits ? T.needs : T.text2).lineLimit(1).truncationMode(.middle)
      RunningClock(since: since).font(Role.small.font).foregroundStyle(T.text2).fixedSize()
      if c.canStop { Button { nav.store.stopTurn(c.id) } label: { Label(L("หยุด", "Stop"), systemImage: "stop.fill").imageScale(.small) }.buttonStyle(Capsuled(kind: .bordered, height: 26)).help(L("หยุดคำตอบนี้ ⌘.", "Stop this answer ⌘.")) }
    }.padding(.leading, 6).frame(minHeight: 28)
  }
}

/// over the text field while one reads further up: back to the newest, or to the question that waits
struct ChatJump: View {
  let nav: Nav, c: Conversation, chat: Chat
  /// the newest answer when one left the end: what came later is new. An answer, for one's own message changes its id once sent
  @State private var left: String?
  var body: some View {
    let away = !nav.scroller.atBottom && nav.scroller.below > 50 && c.phase == .ready && !c.isEmpty
    Group {
      if away, !chat.asks.isEmpty {
        Button { nav.scroller.jump() } label: { Label(L("รอคุณตอบอยู่", "Waiting for you"), systemImage: "arrow.down").padding(.horizontal, 4) }.buttonStyle(Capsuled(kind: .needs, height: 32)).floating()
      } else if away {
        Button { nav.scroller.jump() } label: {
          HStack(spacing: 7) {
            Image(systemName: "arrow.down").font(.system(size: 12, weight: .semibold))
            Txt(news > 0 ? L("\(news) ข้อความใหม่", "\(news) new") : c.isBusy ? L("กำลังตอบอยู่", "Answering now") : L("ล่าสุด", "Newest"), .button, T.text)
          }.foregroundStyle(T.text).padding(.horizontal, 14).frame(height: 32).background(T.raised, in: .capsule).overlay(Capsule().strokeBorder(T.strongLine, lineWidth: 1)).contentShape(Capsule())
        }.buttonStyle(.plain).hand().floating().help(L("ไปข้อความล่าสุด ⌘↓", "Go to the newest message ⌘↓"))
      }
    }
    .onChange(of: nav.scroller.atBottom) { _, end in left = end ? nil : c.messages.last { $0.author == .oracle }?.id }
  }
  private var news: Int {
    guard let left, let i = c.messages.lastIndex(where: { $0.id == left }) else { return 0 }
    return c.messages[(i + 1)...].filter { $0.author == .oracle }.count
  }
}
