import OracleCore
import OracleKit
import SwiftUI

/// A request that waits for the person: allow a tool, or pick from a menu. The same card in the chat and in "Waiting", so
/// the same question always looks and works the same.
struct AskCard: View {
  let ask: Ask, chat: Chat, nav: Nav
  /// not in its own chat: it says whose it is, and opens it
  var isAway = false
  @Environment(WholeRequest.self) private var whole: WholeRequest?
  @State private var denying = false
  /// the choice whose words are being typed
  @State private var typing: Int?
  @State private var words = ""
  private var store: OracleStore { nav.store }
  /// in a group or a task that is not the chat itself
  private var who: String { Say.asker(ask, chat, called: Who.name(chat, store)) }
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      switch ask.kind {
      case .approval(let tool, _, _, _):
        head("shield.lefthalf.filled", Say.askTitle(tool, who), above: nil)
        AskInput(ask: ask, folder: ask.place(in: chat)?.cwd, read: read)
        if denying {
          AnswerField(words: $words, hint: L("เพราะอะไร หรือให้ทำอะไรแทน (ไม่ใส่ก็ได้)", "Why, or what to do instead (optional)"), button: L("ส่งว่าไม่อนุญาต", "Send denial"), kind: .danger, mark: .denySend, needsWords: false, send: refuse, back: back)
        } else { decisions }
      case .menu(let question, let options):
        let title = L("\(who) ให้คุณเลือก", "\(who) asks you to pick")
        head("list.bullet", question.isEmpty ? title : question, above: question.isEmpty ? nil : title)
        AskClock(ask)
        // the question is the title, and that is never cut: whoever sees the choices has all of it over them
        choices(options).onAppear { AskGate.shared.finished(ask) }
      }
      if isAway, JustAnswered.shared.lost.contains(ask.id) { LostNote() }
      if store.isOffline { Txt(L("ต่อ purrbot ไม่ได้ ตอบได้เมื่อกลับมาออนไลน์", "Not connected to purrbot. Answer when it is back."), .small, T.text3).fixedSize(horizontal: false, vertical: true) }
    }
    // the ring on all sides is what says "this one waits"
    .padding(16).card(line: T.needs.opacity(0.75), width: 1.5)
    .accessibilityElement(children: .contain).accessibilityLabel(Say.ask(ask))
  }
  private func read() { whole?.show(ask, of: chat) }
  private func answer(_ a: AskAnswer) {
    if isAway { JustAnswered.shared.answer(ask, in: chat, a, store) } else if store.answer(ask, in: chat.id, a) != nil { nav.focus.take() }
  }
  private func back() { denying = false; typing = nil; words = "" }

  // ── who, and what about ──
  @ViewBuilder private func head(_ symbol: String, _ title: String, above: String?) -> some View {
    let whole = HStack(alignment: .top, spacing: 12) {
      Pictured {
        if isAway { ChatFace(chat: chat, size: 44) } else { Sign(symbol: symbol, tint: T.needs, ink: T.needsText, size: 40) }
      } words: {
        VStack(alignment: .leading, spacing: 0) {
          if let above { Txt(above, .small, T.text3) }
          Txt(title, .title, T.text)
          TimelineView(.periodic(from: ask.at, by: 60)) { t in if let c = context(t.date) { Txt(c, .small, T.text3) } }
        }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
      }
      if isAway { Icon("chevron.right", 13, T.text3, .semibold).padding(.top, 5) }
    }
    if isAway { Button { nav.go(chat.id) } label: { whole.contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityHint(L("เปิดแชทนี้", "Opens this chat")) } else { whole.accessibilityElement(children: .combine) }
  }
  /// what this is about: the topic or the session's title when the name does not say it, the folder, and how long it has been
  /// waiting. A question on a terminal has no time: purrbot does not say when it came up
  private func context(_ now: Date) -> String? {
    var parts: [String] = []
    if isAway, chat.kind == .topic || chat.kind == .session { parts.append(Say.name(chat)) }
    if ask.isApproval {
      if let p = ask.place(in: chat) { parts.append(isAway ? Who.folder(p) : p.folder) }
      parts.append(Say.waits(ask.at, now))
    }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }

  // ── allow or deny ──
  /// the same places as in the reader: no at the left, yes at the right, both under a thumb
  @ViewBuilder private var decisions: some View {
    let may = AskGate.shared.mayAllow(ask)
    VStack(spacing: 4) {
      Pair {
        Button(L("ไม่อนุญาต", "Deny")) { denying = true }.buttonStyle(SoftButton(fills: true)).mark(.deny)
        // nothing is allowed half read: until a long one was read to its end, the filled button opens it
        if may { Button(L("อนุญาต", "Allow")) { answer(.allow) }.buttonStyle(SoftButton(kind: .primary, fills: true)).mark(.allow) }
        else { Button(L("อ่านทั้งหมดก่อน", "Read it all first"), action: read).buttonStyle(SoftButton(kind: .primary, fills: true)).mark(.readAll) }
      }
      if may { Button(Say.always(ask)) { answer(.allowAlways) }.buttonStyle(SoftButton(kind: .plain, height: 40, fills: true)).mark(.allowAlways) }
    }.disabled(store.isOffline)
  }
  private func refuse() { answer(.deny(reason: words.isEmpty ? nil : words)) }

  // ── a menu ──
  @ViewBuilder private func choices(_ options: [AskOption]) -> some View {
    VStack(spacing: 6) {
      ForEach(options) { o in
        ChoiceRow(option: o, open: typing == o.id) { if o.takesText { words = ""; typing = typing == o.id ? nil : o.id } else { answer(.choose(o.id, text: nil)) } }
        if typing == o.id { AnswerField(words: $words, hint: L("พิมพ์คำตอบของคุณ", "Type your answer"), button: L("ส่งคำตอบ", "Send answer"), kind: .primary, mark: nil, needsWords: true, send: { answer(.choose(o.id, text: words)) }, back: back).padding(.vertical, 6) }
      }
      if typing == nil { Button(L("ไม่เลือก", "Dismiss")) { answer(.cancel) }.buttonStyle(SoftButton(kind: .plain, height: 40, fills: true)).accessibilityHint(L("ปิดคำถามนี้ แล้วพิมพ์คุยต่อได้เลย", "Closes this question, then carry on typing")) }
    }.disabled(store.isOffline)
  }
}

/// one numbered choice: the whole row answers
private struct ChoiceRow: View {
  let option: AskOption, open: Bool, action: () -> Void
  @Environment(\.isEnabled) private var on
  var body: some View {
    Button(action: action) {
      HStack(alignment: .center, spacing: 12) {
        Txt("\(option.id)", .preview.weight(.semibold), T.text).monospacedDigit().frame(minWidth: 28, minHeight: 28).background(T.raised, in: .rect(cornerRadius: 28 * Face.soft, style: .continuous))
        VStack(alignment: .leading, spacing: 0) {
          Txt(option.label, .body.weight(.medium), on ? T.text : T.text3)
          if let s = option.sub, !s.isEmpty { Txt(s, .about, T.text3) }
        }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
        if option.takesText { Icon("pencil", 15, T.text3) }
      }.padding(.horizontal, 12).padding(.vertical, 9).frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
    }.buttonStyle(PressStyle(ground: open ? T.selected : T.page))
  }
}

/// words that go with an answer: why not, or an answer of one's own
private struct AnswerField: View {
  @Binding var words: String
  let hint: String, button: String, kind: SoftButton.Kind, mark: Mark?, needsWords: Bool, send: () -> Void, back: () -> Void
  @FocusState private var typing: Bool
  var body: some View {
    VStack(spacing: 10) {
      GrowField(hint, text: $words, isOnCard: true).focused($typing).onAppear { typing = true }
      Pair {
        Button(L("กลับ", "Back"), action: back).buttonStyle(SoftButton(fills: true))
        Button(button) { words = words.trimmingCharacters(in: .whitespacesAndNewlines); send() }.buttonStyle(SoftButton(kind: kind, fills: true)).disabled(needsWords && words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).accessibilityIdentifier(mark?.rawValue ?? "")
      }
    }
  }
}

/// what the tool was given: a command as it is, a change of a file as its path, the old and the new words. A long part shows
/// its first lines and how many more there are; all of it is read in the sheet
struct AskInput: View {
  let ask: Ask, folder: String?, read: () -> Void
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      ForEach(ask.parts) { p in
        let more = Asked.hidden(p)
        VStack(alignment: .leading, spacing: 4) {
          if p.kind != .main, p.kind != .file, let t = Say.part(p.kind) { Txt(t, .small.weight(.medium), T.text2) }
          Txt(Asked.text(p, in: folder), .code, T.text).lineLimit(more > 0 ? Asked.limit : nil).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
          if more > 0 { Button(L("ดูอีก \(more) บรรทัด", "Read \(more) more lines"), action: read).buttonStyle(SoftButton(height: 36)) }
        }.padding(12).background(ground(p.kind), in: .rect(cornerRadius: R.box, style: .continuous))
      }
    }
  }
  private func ground(_ k: AskPart.Kind) -> Color { switch k { case .before, .removed: T.danger.opacity(0.1); case .after, .content: T.success.opacity(0.12); default: T.codeBlock } }
}

/// the request that is read in full, one for a page
@MainActor @Observable final class WholeRequest {
  struct Reading: Identifiable { let ask: Ask, chat: Chat; var id: String { ask.id } }
  fileprivate var now: Reading?
  func show(_ ask: Ask, of chat: Chat) { now = Reading(ask: ask, chat: chat) }
}
extension View {
  /// on every page with requests: the sheet that shows one in full. It hangs on the page and not on the card: opened from inside
  /// what scrolls, iOS gives the foot of the sheet no ground, and its buttons lie bare on the words
  func readsRequests(_ store: OracleStore) -> some View { modifier(ReadsRequests(store: store)) }
}
private struct ReadsRequests: ViewModifier {
  let store: OracleStore
  @State private var whole = WholeRequest()
  private let style = AskStyle(ground: T.page, text: T.text, second: T.text3, code: T.codeBlock, before: T.danger.opacity(0.1), after: T.success.opacity(0.12), tint: T.primary, onTint: T.onPrimary, danger: T.dangerText)
  func body(content: Content) -> some View {
    content.environment(whole).sheet(item: $whole.now) { r in AskReader(r.ask, chat: store.chat(r.chat.id) ?? r.chat, store: store, style: style) { whole.now = nil } }
  }
}
