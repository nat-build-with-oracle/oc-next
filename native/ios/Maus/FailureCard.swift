import OracleCore
import OracleKit
import SwiftUI

/// a question that got no answer: what happened, when it goes on, and the one thing that helps
struct FailureCard: View {
  let failure: Failure, at: Date?, chat: Chat, nav: Nav
  @State private var raw = false
  var body: some View {
    let t = Say.failure(failure, nav.speaker(chat)), opens = failure.opens(since: at), over = opens.map { $0 <= .now } ?? false
    let ink = [.limit, .stopped, .offline].contains(failure.kind) ? T.needs : T.danger
    VStack(alignment: .leading, spacing: 14) {
      HStack(alignment: .top, spacing: 12) {
        Image(systemName: t.symbol).font(.system(size: 18, weight: .medium)).foregroundStyle(ink).frame(width: 44, height: 44).background(ink.opacity(0.13), in: .circle).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
          Txt(over ? L("โควตากลับมาแล้ว", "The limit has reset") : t.title, .name, T.text).whole()
          Txt(over ? L("ข้อความของคุณยังไม่ได้เริ่มทำ ลองส่งอีกครั้ง", "Your message has not been started. Send it again.") : t.why, .preview, T.text2).whole()
          if let opens, !over { HStack(spacing: 6) { Image(systemName: "clock"); Countdown(to: opens) }.role(.small.weight(.medium)).foregroundStyle(ink).padding(.top, 4) }
        }
        Spacer(minLength: 0)
      }.accessibilityElement(children: .combine)
      if raw { Txt(failure.detail, .code, T.text).whole().frame(maxWidth: .infinity, alignment: .leading).padding(12).background(T.ink(0.05), in: .rect(cornerRadius: T.inner, style: .continuous)).textSelection(.enabled) }
      SideBySide {
        if !failure.detail.isEmpty { Button(raw ? L("ซ่อนรายละเอียด", "Hide details") : L("รายละเอียด", "Details")) { raw.toggle() }.buttonStyle(Pill(wide: true)) }
        FixButton(fix: over ? .retry : t.fix, chat: chat, nav: nav, kind: .tint(.of(chat)), wide: true)
      }
    }.padding(16).frame(maxWidth: 560, alignment: .leading).paperCard(ring: ink.opacity(0.45)).accessibilityElement(children: .contain)
  }
}

/// the button that repairs it: send again, or another model and then send again
struct FixButton: View {
  let fix: Say.Fix, chat: Chat, nav: Nav
  var kind = Pill.Kind.quiet
  var wide = false
  var body: some View {
    switch fix {
    case .retry: Button(L("ลองอีกครั้ง", "Try again")) { again() }.buttonStyle(Pill(kind: kind, wide: wide))
    case .model:
      Menu {
        Section(L("ใช้โมเดลนี้แล้วส่งอีกครั้ง", "Use this model and send again")) {
          let now = nav.store.model(of: chat.id) ?? "default"
          ForEach(nav.store.models) { m in Button { nav.store.setModel(m.id, for: chat.id); again() } label: { Text(m.name + (m.id == now ? L(" (ใช้อยู่)", " (now)") : "")); if let a = m.about { Text(a) } } }
        }
      } label: { Text(L("เปลี่ยนโมเดล", "Change model")) }.buttonStyle(Pill(kind: kind, wide: wide))
    case .none: EmptyView()
    }
  }
  private func again() { nav.store.retry(chat.id); Touch.sent() }
}

extension Failure {
  /// When the limit opens, counted from the moment it was hit. The kit's date is always in the future, so an old limit
  /// would seem to last another day, or a year.
  @MainActor func opens(since at: Date?) -> Date? {
    guard kind == .limit, var d = resetDate else { return nil }
    guard let at else { return d }
    let day = resets?.first?.isNumber == true
    while let back = Calendar.current.date(byAdding: day ? .day : .year, value: -1, to: d), back > at { d = back }
    return d
  }
}
