import OracleCore
import OracleKit
import SwiftUI

/// A request that waits for the person: allow a tool, or pick from a menu. No card around it: the amber hand and the amber
/// button are enough. The same thing in the chat and in the list of all that waits.
struct AskCard: View {
  let ask: Ask, chat: Chat, nav: Nav
  /// away from its chat it says whose it is
  var away = false
  @State private var reads = false
  @State private var answers = 0
  private var isOff: Bool { if case .offline = nav.store.connection { return true }; return false }
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      head
      switch ask.kind {
      case .approval:
        parts
        AskKeys(may: AskGate.shared.mayAllow(ask), always: Say.always(ask), read: { reads = true }, answer: answer)
      case .menu(let question, let options):
        if !question.isEmpty { Txt(question, .row, T.text).fixedSize(horizontal: false, vertical: true) }
        AskClock(ask)
        // the question is never cut here: whoever sees the choices has all of it over them
        AskChoices(options: options, answer: answer).onAppear { AskGate.shared.finished(ask) }
      }
      if isOff { Txt(L("ตอบได้เมื่อต่อกลับมา", "You can answer when the connection is back"), .small, T.text2) }
    }
    .disabled(isOff).sensoryFeedback(.success, trigger: answers).accessibilityElement(children: .contain).accessibilityLabel(Say.ask(ask))
    .sheet(isPresented: $reads) {
      AskReader(ask, chat: chat, store: nav.store, style: AskStyle(ground: T.sheet, text: T.text, second: T.text2, code: T.well, before: T.danger.opacity(0.09), after: T.ink(0.05), tint: T.needsFill, onTint: T.onNeeds, danger: T.danger)) { reads = false }
    }
  }
  private func answer(_ a: AskAnswer) {
    // a tap that came too soon after the last one, or a second one, is no answer: then the hand feels nothing either
    guard nav.store.answer(ask, in: chat.id, a) != nil else { return }
    answers += 1
    if !away { nav.focus.take() }
  }

  private var title: String { let who = Say.asker(ask, chat, called: chat.who(nav.store)); if case .approval(let tool, _, _, _) = ask.kind { return Say.askTitle(tool, who) }; return L("\(who) ให้คุณเลือก", "\(who) asks you to pick") }
  /// where it happens: the same command means another thing in another folder. Branch and time stay together, so that no
  /// time stands alone on a second line
  private var place: String { let at = ask.place(in: chat); return [away && chat.kind == .topic ? Say.name(chat) : nil, at?.folder, [at?.branch, Say.time(ask.at)].compactMap { $0 }.joined(separator: "\u{a0}·\u{a0}")].compactMap { $0 }.joined(separator: " · ") }
  @ViewBuilder private var head: some View {
    if away { Button { nav.go(chat.id) } label: { who }.buttonStyle(RowPress()).accessibilityElement(children: .combine).accessibilityHint(L("เปิดแชท", "Opens the chat")) } else { who.accessibilityElement(children: .combine) }
  }
  private var who: some View {
    HStack(alignment: .top, spacing: 12) {
      if away { RowFace(chat: chat, size: 40) } else { Sign(ask.isApproval ? "hand.raised.fill" : "list.bullet", 17, T.needsSign, weight: .semibold).slot(24, 24) }
      VStack(alignment: .leading, spacing: 2) {
        Txt(title, .name.weight(.semibold), T.text).fixedSize(horizontal: false, vertical: true)
        Txt(place, .small, T.text2).monospacedDigit().few(2)
      }.multilineTextAlignment(.leading)
      if away { Spacer(minLength: 4); Sign("chevron.right", 12, T.text3, weight: .medium).slot(12, 24) }
    }
  }
  /// what it wants to do: the command, or the file with its old and new text. What does not fit is counted
  private var parts: some View {
    VStack(alignment: .leading, spacing: 12) {
      ForEach(ask.parts) { p in
        let left = Asked.hidden(p)
        VStack(alignment: .leading, spacing: 4) {
          if let t = Say.part(p.kind) { SectionWord(t) }
          Txt(Asked.text(p, in: ask.place(in: chat)?.cwd), .code, T.text).lineLimit(left > 0 ? Asked.limit : nil).fixedSize(horizontal: false, vertical: true)
          if left > 0 { Txt(L("และอีก \(left) บรรทัด", "and \(left) more lines"), .small, T.text2) }
        }
      }
    }.well()
  }
}

/// Deny at the left, Allow at the right, both as wide as a thumb likes. Deny first asks why, in the same place; the reason
/// may stay empty.
private struct AskKeys: View {
  /// nothing is allowed half read: until a long request was read to its end, the button opens it
  let may: Bool, always: String, read: () -> Void, answer: (AskAnswer) -> Void
  @State private var denying = false
  @State private var reason = ""
  @FocusState private var typing: Bool
  var body: some View {
    if denying {
      VStack(spacing: 12) {
        TextField("", text: $reason, prompt: Text(L("เหตุผล (ไม่ใส่ก็ได้)", "Reason (optional)")).foregroundStyle(T.text2), axis: .vertical).lineLimit(1...4).focused($typing).fieldGround().accessibilityLabel(L("เหตุผล", "Reason"))
        Keys(fills: true) {
          Button(L("กลับ", "Back")) { denying = false }.buttonStyle(Capsuled(large: true, wide: true))
          Button(L("ไม่อนุญาต", "Deny"), action: deny).buttonStyle(Capsuled(kind: .danger, large: true, wide: true)).mark(.denySend)
        }
      }.onAppear { typing = true }
    } else {
      VStack(spacing: 4) {
        Keys(fills: true) {
          Button(L("ไม่อนุญาต", "Deny")) { denying = true }.buttonStyle(Capsuled(large: true, wide: true)).mark(.deny)
          if may { Button(L("อนุญาต", "Allow")) { answer(.allow) }.buttonStyle(Capsuled(kind: .needs, large: true, wide: true)).mark(.allow) }
          else { Button(L("อ่านทั้งหมดก่อน", "Read it all first"), action: read).buttonStyle(Capsuled(kind: .needs, large: true, wide: true)).mark(.readAll) }
        }
        if may { Button(always) { answer(.allowAlways) }.buttonStyle(Capsuled(kind: .bare)).mark(.allowAlways) }
      }
    }
  }
  private func deny() { let r = reason.trimmingCharacters(in: .whitespacesAndNewlines); answer(.deny(reason: r.isEmpty ? nil : r)) }
}

/// the choices of a menu: a tap answers. One that takes words opens a field in its place
private struct AskChoices: View {
  let options: [AskOption], answer: (AskAnswer) -> Void
  @State private var writing: Int?
  @State private var words = ""
  @FocusState private var typing: Bool
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(options) { o in
        Hair()
        if writing == o.id { field(o) } else { row(o) }
      }
      Hair()
      Button(L("ไม่เลือก", "Pick nothing")) { answer(.cancel) }.buttonStyle(Capsuled(kind: .bare)).padding(.leading, -16).padding(.top, 4)
    }
  }
  private func row(_ o: AskOption) -> some View {
    Button { if o.takesText { words = ""; writing = o.id } else { answer(.choose(o.id, text: nil)) } } label: {
      HStack(alignment: .firstTextBaseline, spacing: 12) {
        Txt("\(o.id)", .name.weight(.semibold), T.needs).monospacedDigit().frame(minWidth: 20, alignment: .leading)
        VStack(alignment: .leading, spacing: 2) { Txt(o.label, .row, T.text); if let s = o.sub, !s.isEmpty { Txt(s, .preview, T.text2) } }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 8)
        Sign(o.takesText ? "pencil" : "chevron.right", o.takesText ? 15 : 12, T.text3, weight: .medium)
      }.padding(.vertical, 12).frame(minHeight: 56)
    }.buttonStyle(RowPress())
  }
  private func field(_ o: AskOption) -> some View {
    let clean = words.trimmingCharacters(in: .whitespacesAndNewlines)
    return VStack(alignment: .trailing, spacing: 8) {
      TextField("", text: $words, prompt: Text(o.label).foregroundStyle(T.text2), axis: .vertical).lineLimit(1...5).focused($typing).fieldGround().accessibilityLabel(o.label)
      HStack(spacing: 8) {
        Button(L("กลับ", "Back")) { writing = nil }.buttonStyle(Capsuled(kind: .bare))
        Button(L("ส่งคำตอบ", "Send answer")) { answer(.choose(o.id, text: clean)) }.buttonStyle(Capsuled(kind: .main)).disabled(clean.isEmpty)
      }
    }.padding(.vertical, 12).onAppear { typing = true }
  }
}
