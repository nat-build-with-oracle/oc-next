import OracleCore
import OracleKit
import SwiftUI

/// a turn that gave no answer: what happened, and the one thing that helps
struct FailureCard: View {
  let message: Message, chat: Chat, nav: Nav
  var body: some View {
    if let f = message.failure {
      // an old failure with talk after it is only history: nothing to press
      CardsTrouble(failure: f, at: message.at, chat: chat, nav: nav, isLast: nav.store.conversation(chat.id).messages.last?.id == message.id && !chat.state.isWorking).frame(maxWidth: 560, alignment: .leading)
    }
  }
}

private struct CardsTrouble: View {
  let failure: Failure, at: Date?, chat: Chat, nav: Nav, isLast: Bool
  @State private var raw = false
  var body: some View {
    let t = Say.failure(failure, Here.name(chat)), opens = failure.opens(since: at), over = opens.map { $0 <= .now } ?? false
    let ink = [.limit, .stopped, .offline].contains(failure.kind) ? T.needs : T.danger
    VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .top, spacing: 10) {
        Image(systemName: t.symbol).font(.system(size: 14, weight: .medium)).foregroundStyle(ink).frame(width: 32, height: 32).background(ink.opacity(0.13), in: .circle).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
          Txt(over ? L("โควตากลับมาแล้ว", "The limit is open again") : t.title, Role(15, .semibold, line: 21, thai: 24), T.text)
          Txt(over ? L("ข้อความของคุณยังไม่ได้เริ่มทำ ลองส่งอีกครั้ง", "Your message has not been started. Send it again.") : t.why, .body, T.text2).fixedSize(horizontal: false, vertical: true)
          if let opens, !over, isLast { HStack(spacing: 5) { Image(systemName: "clock").font(.system(size: 11)); Countdown(to: opens).font(Role.time.font) }.foregroundStyle(ink).padding(.top, 3) }
        }
        Spacer(minLength: 0)
      }
      if raw, !failure.detail.isEmpty { CardsCode(text: failure.detail, title: L("ข้อความจากระบบ", "What the system said"), copies: true) }
      HStack(spacing: 8) {
        if !failure.detail.isEmpty { Button(raw ? L("ซ่อนรายละเอียด", "Hide details") : L("รายละเอียด", "Details")) { raw.toggle() }.buttonStyle(Pill(height: isLast ? 36 : 28)).help(L("ข้อความเดิมจากระบบ", "The system's own words")) }
        Spacer(minLength: 0)
        if isLast { CardsFix(fix: over ? .retry : t.fix, chat: chat, nav: nav, height: 36, main: true) }
      }
    }
    .padding(16).frame(maxWidth: .infinity, alignment: .leading).sheetCard()
  }
}

/// the button that repairs it: send again, or another model and then send again
struct CardsFix: View {
  let fix: Say.Fix, chat: Chat, nav: Nav, height: CGFloat
  /// the card's one filled button
  var main = false
  private var kind: Pill.Kind { main ? .primary : .quiet }
  var body: some View {
    switch fix {
    case .retry: Button(L("ลองอีกครั้ง", "Try again")) { again() }.buttonStyle(Pill(kind: kind, height: height)).help(L("ส่งข้อความล่าสุดของคุณอีกครั้ง", "Sends your last message again"))
    case .model:
      let now = nav.store.model(of: chat.id) ?? "default"
      Button {} label: { HStack(spacing: 6) { Text(L("เปลี่ยนโมเดล", main ? "Change model" : "Model")); Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold)) } }
        .buttonStyle(Pill(kind: kind, height: height))
        .opensMenu(L("เปลี่ยนโมเดล", "Change model"), L("เลือกโมเดลอื่น แล้วส่งข้อความล่าสุดอีกครั้ง", "Pick another model, then your last message goes out again")) {
        Section(L("ใช้โมเดลนี้แล้วส่งอีกครั้ง", "Use this model and send again")) {
          ForEach(nav.store.models) { m in Button { nav.store.setModel(m.id, for: chat.id); again() } label: { Text(m.name + (m.id == now ? L(" (ใช้อยู่)", " (now)") : "")); if let a = m.about { Text(a) } } }
        }
      }
    case .none: EmptyView()
    }
  }
  /// a chat nobody opened yet has to be read first: only then its last message is known
  private func again() { let s = nav.store, id = chat.id; Task { if s.conversation(id).messages.isEmpty { await s.sync(id) }; s.retry(id) } }
}

extension Failure {
  /// when the limit opens, counted from the moment it was hit. The kit's date is always in the future, so an old limit
  /// would seem to last another day, or a year.
  @MainActor func opens(since at: Date?) -> Date? {
    guard kind == .limit, var d = resetDate else { return nil }
    guard let at else { return d }
    let day = resets?.first?.isNumber == true
    while let back = Calendar.current.date(byAdding: day ? .day : .year, value: -1, to: d), back > at { d = back }
    return d
  }
}
