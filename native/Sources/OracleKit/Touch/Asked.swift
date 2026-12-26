#if os(iOS)
import OracleCore
import SwiftUI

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
  private func say(_ a: AskAnswer) { if store.answer(ask, in: chat.id, a) != nil { done() } }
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
      .scrollEdgeEffectStyle(.hard, for: .top).background(style.ground).navigationTitle(title).navigationBarTitleDisplayMode(.inline).navigationSubtitle(ask.place(in: chat)?.folder ?? "")
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("ปิด", "Close"), systemImage: "xmark", action: done).mark(.close) } }
      // on a ground of its own: the lines of a command must not run through the question whether it may run
      .safeAreaInset(edge: .bottom, spacing: 0) {
        VStack(spacing: 10) { if denying { why } else { answers } }.padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 10).frame(maxWidth: .infinity)
          .background(style.ground).overlay(alignment: .top) { Divider() }
      }
    }.tint(style.text)
    .presentationDetents([.large]).presentationSizing(.page)
    .onAppear { AskGate.shared.isReading = true; store.holdAnswers() }.onDisappear { AskGate.shared.isReading = false }
    // answered somewhere else, or it went away. Asked of the store: the chat given here is as old as the sheet
    .onChange(of: store.chat(chat.id)?.asks.contains { $0.id == ask.id } ?? false) { _, still in if !still { done() } }
  }
  private var title: String { if case .approval(let tool, _, _, _) = ask.kind { return Say.askTitle(tool, Say.asker(ask, chat, called: chat.kind == .topic ? chat.about : nil)) }; return "" }
  private func ground(_ k: AskPart.Kind) -> Color { switch k { case .before, .removed: style.before; case .after, .content: style.after; default: style.code } }
  @ViewBuilder private var answers: some View {
    if isOff { Txt(L("ต่อ purrbot ไม่ได้ ตอบได้เมื่อกลับมาออนไลน์", "Not connected to purrbot. Answer when it is back."), Role(13, line: 18, thai: 21), style.second) }
    else if !may { Txt(L("เลื่อนอ่านจนจบ แล้วจึงอนุญาตได้", "Scroll to the end, then you can allow it"), Role(13, line: 18, thai: 21), style.second) }
    HStack(spacing: 10) {
      Button { denying = true } label: { Text(L("ไม่อนุญาต", "Deny")).foregroundStyle(style.danger).frame(maxWidth: .infinity, minHeight: 34) }.buttonStyle(.glass).mark(.deny)
      Button { say(.allow) } label: { Text(L("อนุญาต", "Allow")).foregroundStyle(may ? style.onTint : style.second).frame(maxWidth: .infinity, minHeight: 34) }.buttonStyle(.glassProminent).tint(may ? style.tint : style.code).disabled(!may).mark(.allow)
    }.font(.body.weight(.semibold)).disabled(isOff)
    Button(Say.always(ask)) { say(.allowAlways) }.font(.subheadline.weight(.medium)).foregroundStyle(may && !isOff ? style.text : style.second).frame(minHeight: 40).disabled(!may || isOff).mark(.allowAlways)
  }
  private var why: some View {
    HStack(spacing: 10) {
      Button(L("กลับไปที่คำตอบ", "Back to the answers"), systemImage: "chevron.backward") { denying = false }.labelStyle(.iconOnly).font(.body.weight(.semibold)).touchable()
      TextField("", text: $reason, prompt: Text(L("เหตุผล (ไม่ใส่ก็ได้)", "Reason (optional)")).foregroundStyle(style.second)).accessibilityLabel(L("เหตุผล", "Reason")).font(.body).submitLabel(.send).onSubmit(deny).padding(.horizontal, 16).frame(minHeight: 46).background(style.code, in: .capsule)
      Button(action: deny) { Text(L("ไม่อนุญาต", "Deny")).font(.body.weight(.semibold)).frame(minHeight: 34) }.buttonStyle(.glassProminent).tint(style.danger).mark(.denySend)
    }
  }
  private func deny() { let r = reason.trimmingCharacters(in: .whitespacesAndNewlines); say(.deny(reason: r.isEmpty ? nil : r)) }
}
#endif
