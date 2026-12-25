#if os(iOS)
import OracleCore
import SwiftUI

/// how much of a request a card on a phone shows
public enum Asked {
  /// a card shows this many lines of a part; more is read in the sheet
  public static let limit = 7
  static func lines(_ text: String) -> Int { text.split(separator: "\n", omittingEmptySubsequences: false).reduce(0) { $0 + max(1, Int((Double($1.count) / 34).rounded(.up))) } }
  /// how many lines a card leaves out of this part; 0 = the card shows all of it, whatever the text size
  public static func hidden(_ p: AskPart) -> Int { let n = lines(p.text); return n > limit + 1 ? n - limit : 0 }
  /// some part does not fit on a card: it has to be read in the sheet first
  public static func isLong(_ a: Ask) -> Bool { a.parts.contains { hidden($0) > 0 } }
  /// a part as it is shown: a file without the chat's folder, which the card names already
  @MainActor public static func text(_ p: AskPart, in folder: String?) -> String { p.kind == .file ? Say.path(p.text, in: folder) : p.text }
}

/// Nothing is allowed half read. A request that a card can only show in part must be read to its end in the sheet; only
/// then may it be allowed, wherever its buttons are. All three looks ask this one place.
@MainActor @Observable public final class AskGate {
  public static let shared = AskGate()
  private var read: Set<String> = []
  public func mayAllow(_ a: Ask) -> Bool { read.contains(a.id) || !Asked.isLong(a) }
  func finished(_ a: Ask) { read.insert(a.id) }
}

/// how the sheet that shows a whole request looks
public struct AskStyle {
  public var ground: Color, text: Color, second: Color
  public var code: Color, before: Color, after: Color
  public var tint: Color, onTint: Color, danger: Color
  public init(ground: Color, text: Color = .primary, second: Color = .secondary, code: Color = .primary.opacity(0.05), before: Color = .red.opacity(0.10), after: Color = .green.opacity(0.12), tint: Color, onTint: Color = .white, danger: Color = .red) {
    self.ground = ground; self.text = text; self.second = second; self.code = code; self.before = before; self.after = after; self.tint = tint; self.onTint = onTint; self.danger = danger
  }
}

/// A whole request, to read to its end, with the answers under it. "Allow" wakes up when the last line has been on the screen.
public struct AskReader: View {
  let ask: Ask, chat: Chat, store: OracleStore, style: AskStyle, done: () -> Void
  @State private var atEnd = false
  @State private var denying = false
  @State private var reason = ""
  @Environment(\.dynamicTypeSize) private var reader
  public init(_ ask: Ask, chat: Chat, store: OracleStore, style: AskStyle, done: @escaping () -> Void) { self.ask = ask; self.chat = chat; self.store = store; self.style = style; self.done = done }
  private var isOff: Bool { if case .offline = store.connection { return true }; return false }
  private var may: Bool { atEnd || AskGate.shared.mayAllow(ask) }
  private func say(_ a: AskAnswer) { store.answer(ask, in: chat.id, a); done() }
  public var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          ForEach(ask.parts) { p in
            VStack(alignment: .leading, spacing: 6) {
              if let t = Say.part(p.kind) { Txt(t, Role(13, .medium, line: 18, thai: 21), style.second) }
              // here a path is shown whole: this is the place to read it
              Txt(p.text, Role(14, line: 20, thai: 24, mono: true), style.text).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                .padding(14).background(ground(p.kind), in: .rect(cornerRadius: 14, style: .continuous))
            }
          }
          Txt(L("จบแล้ว", "That is all of it"), Role(13, line: 18, thai: 21), style.second).frame(maxWidth: .infinity)
            // seen = the end was on the screen
            .onScrollVisibilityChange(threshold: 0.5) { if $0 { atEnd = true; AskGate.shared.finished(ask) } }
        }.padding(16)
      }
      .background(style.ground).navigationTitle(title).navigationBarTitleDisplayMode(.inline).navigationSubtitle(chat.place?.folder ?? "")
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("ปิด", "Close"), systemImage: "xmark", action: done).mark(.close) } }
      .safeAreaBar(edge: .bottom) { VStack(spacing: 10) { if denying { why } else { answers } }.padding(.horizontal, 16).padding(.vertical, 10) }
    }
    .presentationDetents([.large]).presentationSizing(.page)
    // answered somewhere else, or it went away
    .onChange(of: chat.asks.contains { $0.id == ask.id }) { _, still in if !still { done() } }
  }
  private var title: String { if case .approval(let tool, _, _, _) = ask.kind { return Say.askTitle(tool, Say.name(chat)) }; return "" }
  private func ground(_ k: AskPart.Kind) -> Color { switch k { case .before, .removed: style.before; case .after, .content: style.after; default: style.code } }
  @ViewBuilder private var answers: some View {
    if isOff { Txt(L("ต่อ purrbot ไม่ได้ ตอบได้เมื่อกลับมาออนไลน์", "Not connected to purrbot. Answer when it is back."), Role(13, line: 18, thai: 21), style.second) }
    else if !may { Txt(L("เลื่อนอ่านจนจบ แล้วจึงอนุญาตได้", "Scroll to the end, then you can allow it"), Role(13, line: 18, thai: 21), style.second) }
    HStack(spacing: 10) {
      Button { denying = true } label: { Text(L("ไม่อนุญาต", "Deny")).foregroundStyle(style.danger).frame(maxWidth: .infinity, minHeight: 34) }.buttonStyle(.glass).mark(.deny)
      Button { say(.allow) } label: { Text(L("อนุญาต", "Allow")).foregroundStyle(may ? style.onTint : style.second).frame(maxWidth: .infinity, minHeight: 34) }.buttonStyle(.glassProminent).tint(style.tint).disabled(!may).mark(.allow)
    }.font(.body.weight(.semibold)).disabled(isOff)
    Button(L("อนุญาตตลอดแชทนี้", "Allow for this chat")) { say(.allowAlways) }.font(.subheadline.weight(.medium)).frame(minHeight: 40).disabled(!may || isOff).mark(.allowAlways)
  }
  private var why: some View {
    HStack(spacing: 10) {
      TextField(L("เหตุผล (ไม่ใส่ก็ได้)", "Reason (optional)"), text: $reason).font(.body).submitLabel(.send).onSubmit(deny).padding(.horizontal, 16).frame(minHeight: 46).background(style.code, in: .capsule)
      Button(action: deny) { Text(L("ไม่อนุญาต", "Deny")).font(.body.weight(.semibold)).frame(minHeight: 34) }.buttonStyle(.glassProminent).tint(style.danger).mark(.denySend)
    }
  }
  private func deny() { let r = reason.trimmingCharacters(in: .whitespacesAndNewlines); say(.deny(reason: r.isEmpty ? nil : r)) }
}
#endif
