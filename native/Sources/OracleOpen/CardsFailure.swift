import OracleCore
import OracleKit
import SwiftUI

/// a turn that gave no answer: what happened, and the one thing that helps
struct FailureCard: View {
  let message: Message, chat: Chat, nav: Nav
  @State private var open = false

  var body: some View {
    if let f = message.failure {
      let t = Say.failure(f, Who.name(chat, nav.store)), calm = f.kind == .stopped
      VStack(alignment: .leading, spacing: 10) {
        HStack(alignment: .top, spacing: 10) {
          Sign(symbol: t.symbol, tint: calm ? T.text3 : f.kind == .limit ? T.needs : T.danger, ink: calm ? T.text2 : f.kind == .limit ? T.needsText : T.dangerText)
          VStack(alignment: .leading, spacing: 1) {
            Txt(t.title, .cardTitle, T.text)
            Txt(t.why, .preview, T.text2).fixedSize(horizontal: false, vertical: true)
          }
          Spacer(minLength: 0)
          if let to = opens(f) { Countdown(to: to).font(.system(size: 12, weight: .medium)).foregroundStyle(T.needsText).lineLimit(1).fixedSize().padding(.horizontal, 9).frame(height: 24).background(T.needs.opacity(0.16), in: .capsule).help(Say.day(to)) }
          // an old one further up takes one line less
          if !isLast { more(f) }
        }
        if open {
          HStack(alignment: .top, spacing: 4) {
            Txt(f.detail.isEmpty ? L("ไม่มีรายละเอียด", "No details") : f.detail, .code, T.text2).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if !f.detail.isEmpty { CopyIcon(what: f.detail, words: L("คัดลอกข้อผิดพลาด", "Copy the error")).padding(-3) }
          }.padding(10).background(T.codeBlock, in: .rect(cornerRadius: 12, style: .continuous))
        }
        if isLast { ViewThatFits(in: .horizontal) {
          HStack(spacing: 8) { fixes(t.fix, f); Spacer(minLength: 0); more(f) }
          VStack(alignment: .leading, spacing: 6) { HStack(spacing: 8) { fixes(t.fix, f) }; more(f).padding(.leading, -8) }
        } }
      }.padding(14).frame(maxWidth: 480, alignment: .leading).raisedCard(16)
    }
  }
  private func more(_ f: Failure) -> some View {
    Button { open.toggle() } label: { HStack(spacing: 5) { Text(L("รายละเอียด", "Details")); Chevron(open: open) } }.buttonStyle(SoftButton(kind: .plain, height: 28)).help(L("ข้อความจริงจากระบบ", "What the engine said"))
  }
  /// an old failure further up is history: nothing to press there
  private var isLast: Bool { let c = nav.store.conversation(chat.id); return c.messages.last?.id == message.id && c.turn == nil && c.queue.isEmpty }
  /// a limit opens again within a week or so; a date further away is one that has passed (the text has no year)
  private func opens(_ f: Failure) -> Date? { f.kind == .limit && isLast ? f.resetDate.flatMap { $0.timeIntervalSinceNow < 9 * 86400 ? $0 : nil } : nil }
  @ViewBuilder private func fixes(_ fix: Say.Fix, _ f: Failure) -> some View {
    let waits = f.kind == .limit && opens(f) != nil, retry = L("ลองอีกครั้ง", "Try again")
    if fix == .model, chat.kind != .group, !nav.store.models.isEmpty {
      Menu { ModelChoices(nav: nav, chat: chat) { nav.store.retry(chat.id) } } label: { Text(L("ลองด้วยโมเดลอื่น", "Try another model")) }
        .menuStyle(.button).menuIndicator(.hidden).buttonStyle(SoftButton(kind: waits || f.kind == .model ? .primary : .soft)).fixedSize().help(L("เลือกโมเดล แล้วส่งข้อความล่าสุดให้ใหม่", "Pick a model and send your last message again"))
    }
    if fix != .none { Button(retry) { nav.store.retry(chat.id) }.buttonStyle(SoftButton(kind: waits || f.kind == .model ? .soft : .primary)).help(L("ส่งข้อความล่าสุดของคุณอีกครั้ง", "Send your last message again")) }
  }
}

/// the models one can pick, with a mark at the one in use. `then`: what follows (try again)
struct ModelChoices: View {
  let nav: Nav, chat: Chat
  var then: () -> Void = {}
  var body: some View {
    let now = nav.store.model(of: chat.id) ?? "default"
    ForEach(nav.store.models) { m in
      Toggle(isOn: Binding(get: { m.id == now }, set: { _ in nav.store.setModel(m.id, for: chat.id); then() })) { Text(m.name); if let a = m.about { Text(a) } }
    }
  }
}
