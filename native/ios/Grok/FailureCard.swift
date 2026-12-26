import OracleCore
import OracleKit
import SwiftUI

/// a turn that gave no answer: what happened in plain words, and the one thing that helps
struct FailureCard: View {
  let message: Message, chat: Chat, nav: Nav
  @State private var open = false
  var body: some View {
    if let f = message.failure {
      let t = Say.failure(f, chat.who(nav.store)), calm = f.kind == .limit || f.kind == .stopped
      VStack(alignment: .leading, spacing: 12) {
        HStack(alignment: .top, spacing: 12) {
          Sign(t.symbol, 17, calm ? T.text : T.danger, weight: .medium).slot(24, 24)
          VStack(alignment: .leading, spacing: 4) {
            VStack(alignment: .leading, spacing: 4) {
              Txt(t.title, .name.weight(.semibold), calm ? T.text : T.danger)
              if let to = f.resetDate, isLast { Pair(spacing: 5) { Text(L("กลับมาใช้ได้", "Ready again")); Countdown(to: to) }.lettered(.row).foregroundStyle(T.text) }
              Txt(t.why, .preview, T.text2).fixedSize(horizontal: false, vertical: true)
            }.accessibilityElement(children: .combine)
            if hasMore(f, t.why) {
              Button { nav.scroller.stay(); open.toggle() } label: { HStack(spacing: 6) { Txt(L("รายละเอียด", "Details"), .preview, T.text2); Chevron(open: open) }.frame(minHeight: 44) }.buttonStyle(Dims()).padding(.bottom, -8)
                .accessibilityValue(open ? L("เปิดอยู่", "open") : L("ปิดอยู่", "closed"))
            }
          }
        }
        if open { LongText(text: f.detail).well() }
        if isLast { fixes(f, t.fix) }
      }.padding(.vertical, 8).frame(maxWidth: 560, alignment: .leading)
    }
  }
  /// an old failure is history: only the newest one still has something to fix
  private var isLast: Bool { let c = nav.store.conversation(chat.id); return c.messages.last?.id == message.id && !c.isBusy && c.queue.isEmpty }
  private func hasMore(_ f: Failure, _ why: String) -> Bool { !f.detail.isEmpty && !why.contains(Transcript.oneLine(f.detail)) }

  @ViewBuilder private func fixes(_ f: Failure, _ fix: Say.Fix) -> some View {
    // a chat that a herdr pane holds takes its model from there, so another one cannot be picked here
    let picks = fix == .model && !nav.store.models.isEmpty && chat.place?.pane == nil
    if fix != .none {
      Keys(fills: true) {
        if f.kind == .login { Button(L("คัดลอกคำสั่ง", "Copy the command")) { Clip.copy("claude /login") }.buttonStyle(Capsuled(large: true, wide: true)) }
        Button(L("ลองอีกครั้ง", "Try again")) { nav.store.retry(chat.id) }.buttonStyle(Capsuled(kind: picks ? .quiet : .main, large: true, wide: true))
        if picks { Menu(L("ใช้โมเดลอื่น", "Another model")) { ModelChoices(nav: nav, id: chat.id) { nav.store.retry(chat.id) } }.menuStyle(.button).buttonStyle(Capsuled(kind: .main, large: true, wide: true)) }
      }
    }
  }
}
