import OracleCore
import OracleKit
import SwiftUI

/// a turn that gave no answer: what happened, and the one thing that helps
struct FailureCard: View {
  let message: Message, chat: Chat, nav: Nav
  @State private var open = false
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    if let f = message.failure {
      let t = Say.failure(f, Who.name(chat, nav.store)), calm = f.kind == .stopped
      VStack(alignment: .leading, spacing: 12) {
        Pictured {
          Sign(symbol: t.symbol, tint: calm ? T.text3 : f.kind == .limit ? T.needs : T.danger, ink: calm ? T.text2 : f.kind == .limit ? T.needsText : T.dangerText)
        } words: {
          VStack(alignment: .leading, spacing: 2) {
            Txt(t.title, .title, T.text)
            Txt(t.why, .preview, T.text2)
            if let to = opens(f) { HStack(spacing: 5) { Icon("clock", 13, T.needsText); Countdown(to: to).font(Role.small.weight(.semibold).scaled(reader).font).foregroundStyle(T.needsText) }.padding(.top, 4).accessibilityElement(children: .combine) }
          }.fixedSize(horizontal: false, vertical: true)
        }
        if open {
          VStack(alignment: .leading, spacing: 4) {
            Txt(f.detail.isEmpty ? L("ไม่มีรายละเอียด", "No details") : f.detail, .code, T.text2).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            if !f.detail.isEmpty { Button(L("คัดลอก", "Copy")) { Clip.copy(f.detail) }.buttonStyle(SoftButton(height: 36)) }
          }.padding(12).background(T.codeBlock, in: .rect(cornerRadius: R.box, style: .continuous))
        }
        VStack(spacing: 4) {
          if isLast, t.fix != .none { Pair { fixes(t.fix, f) } }
          Button { nav.scroller.stay(); open.toggle() } label: { HStack(spacing: 6) { Text(open ? L("ซ่อนรายละเอียด", "Hide the details") : L("รายละเอียด", "Details")).lineLimit(1); Chevron(open: open) } }.buttonStyle(SoftButton(kind: .plain, height: 40, fills: true))
        }
      }.padding(16).card()
    }
  }
  /// an old failure further up is history: nothing to press there
  private var isLast: Bool { let c = nav.store.conversation(chat.id); return c.messages.last?.id == message.id && c.turn == nil && c.queue.isEmpty }
  /// a limit opens again within a week or so; a date further away is one that has passed (the text has no year)
  private func opens(_ f: Failure) -> Date? { f.kind == .limit && isLast ? f.resetDate.flatMap { $0.timeIntervalSinceNow < 9 * 86400 ? $0 : nil } : nil }
  /// again at the left, another model at the right; the one that is likely to help is filled
  @ViewBuilder private func fixes(_ fix: Say.Fix, _ f: Failure) -> some View {
    let other = fix == .model && ModelChoices.can(chat, nav.store), waits = other && (f.kind == .model || opens(f) != nil)
    Button(L("ลองอีกครั้ง", "Try again")) { nav.store.retry(chat.id) }.buttonStyle(SoftButton(kind: waits ? .soft : .primary, fills: true))
    if other { Menu(L("ใช้โมเดลอื่น", "Another model")) { ModelChoices(store: nav.store, chat: chat) { nav.store.retry(chat.id) } }.buttonStyle(SoftButton(kind: waits ? .primary : .soft, fills: true)) }
  }
}
