import OracleCore
import OracleKit
import SwiftUI

/// a request that waits for the person: allow a tool, or pick from a menu. The same card in the chat, in the side panel
/// and in the menu bar, so the same question always looks and works the same.
struct AskCard: View {
  enum Place { case chat, panel, menuBar }
  let ask: Ask, chat: Chat, nav: Nav
  var place = Place.chat
  @State private var denying = false
  /// the choice whose words are being typed
  @State private var typing: Int?
  @State private var words = ""
  /// a long command was opened to its end
  @State private var whole = false
  @State private var field = ComposerFocus()

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      switch ask.kind {
      case .approval(let tool, _, _, _):
        head("shield.lefthalf.filled", Say.askTitle(tool, who), above: nil)
        AskInput(parts: ask.parts, folder: ask.place(in: chat)?.cwd, perLine: perLine, whole: $whole)
          // it has just changed under the pointer: a second click of the same hand is no answer
          .onChange(of: whole) { if whole { nav.store.holdAnswers(); AskGate.shared.finished(ask) } }
        if denying { reason } else {
          let seen = whole || !AskInput.isLong(ask.parts, perLine)
          decisions(seen: seen).background { if hasKeys, place == .chat, nav.cardTakesKeys { keys(long: AskInput.isLong(ask.parts, perLine)) } }
        }
      case .menu(let question, let options):
        head("list.bullet", question.isEmpty ? L("\(who) ให้คุณเลือก", "\(who) asks you to pick") : question, above: question.isEmpty ? nil : L("\(who) ให้คุณเลือก", "\(who) asks you to pick"))
        AskClock(ask)
        // the question is the title, and a title is never cut here: whoever sees the choices has it before them
        choices(options).onAppear { AskGate.shared.finished(ask) }
      }
    }
    .padding(place == .chat ? 14 : 10).frame(maxWidth: place == .chat ? 480 : .infinity, alignment: .leading)
    .background(T.raised, in: .rect(cornerRadius: 16, style: .continuous))
    // the ring on all sides is what says "this one waits"
    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(T.needs.opacity(0.75), lineWidth: 1.5))
    .accessibilityElement(children: .contain).accessibilityLabel(Say.ask(ask))
  }

  private var who: String { Say.asker(ask, chat, called: Who.name(chat, nav.store)) }
  /// its chat is already on the screen: nothing to open
  private var here: Bool { place == .chat || (place == .panel && nav.chat == chat.id && nav.page == .chat) }
  private var perLine: Int { place == .chat ? 52 : 31 }
  /// the menu bar's shortcuts answer the last request of the open chat only, the one at its end
  private var hasKeys: Bool { nav.chat == chat.id && chat.asks.last?.id == ask.id && place != .menuBar }
  private func tip(_ words: String, _ keys: String) -> String { hasKeys ? words + "  " + keys : words }
  private func answer(_ a: AskAnswer) { if nav.store.answer(ask, in: chat.id, a) != nil, place == .chat { nav.focus.take() } }
  private func back() { denying = false; typing = nil; words = ""; if place == .chat { nav.focus.take() } }

  // ── who, and what about ──
  @ViewBuilder private func head(_ symbol: String, _ title: String, above: String?) -> some View {
    let whole = HStack(alignment: .top, spacing: 10) {
      if place == .chat { Sign(symbol: symbol, tint: T.needs, ink: T.needsText) } else { ChatFace(chat: chat, size: 30) }
      VStack(alignment: .leading, spacing: 1) {
        if let above { Txt(above, .small, T.text3).lineLimit(1) }
        Txt(title, .cardTitle, T.text).fixedSize(horizontal: false, vertical: true)
        if let context { Txt(context, .small, T.text3).lineLimit(1).truncationMode(.middle) }
      }
      Spacer(minLength: 0)
      if !here { Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .medium)).foregroundStyle(T.text3).padding(.top, 5) }
    }
    if here { whole } else {
      Button { nav.go(chat.id); if place == .menuBar { Boot.showMain() } } label: { whole.contentShape(Rectangle()) }.buttonStyle(.plain).hand().help(L("เปิดแชทนี้", "Open this chat"))
    }
  }
  /// what this is about: the topic or the session's title when the name does not say it, the folder, the time
  private var context: String? {
    var parts: [String] = []
    if place != .chat, chat.kind == .topic || chat.kind == .session { parts.append(Say.name(chat)) }
    if ask.isApproval, let p = ask.place(in: chat) { parts.append(place == .chat ? p.folder : Who.folder(p)) }
    if ask.isApproval, place != .chat { parts.append(Say.time(ask.at)) }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }

  // ── allow or deny ──
  private func decisions(seen: Bool) -> some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 8) { allow(seen); if seen { always(short: false) }; Spacer(minLength: 8); deny }
      HStack(spacing: 0) { allow(seen); if seen { always(short: true).padding(.leading, 6) }; Spacer(minLength: 6); deny }
      VStack(alignment: .leading, spacing: 8) { HStack(spacing: 8) { allow(seen); Spacer(minLength: 0); deny }; if seen { always(short: false) } }
    }
  }
  /// the menu bar's keys do not know that a long command was opened here, so the card in the chat answers to them itself:
  /// the first press opens the command, the next one allows it
  private func keys(long: Bool) -> some View {
    Group {
      Button("") { if whole || !long { answer(.allow) } else { whole = true } }.keyboardShortcut(.return)
      Button("") { if whole || !long { answer(.allowAlways) } else { whole = true } }.keyboardShortcut(.return, modifiers: [.command, .shift])
    }.opacity(0).accessibilityHidden(true)
  }
  /// nothing is allowed half read: until a long command is open, the filled button opens it
  @ViewBuilder private func allow(_ seen: Bool) -> some View {
    if seen { Button(L("อนุญาต", "Allow")) { answer(.allow) }.buttonStyle(SoftButton(kind: .primary)).help(tip(L("ให้ทำครั้งนี้ครั้งเดียว", "Let it do this once"), "⌘↩")) }
    else { Button(L("ดูทั้งหมดก่อน", "Read it all first")) { whole = true }.buttonStyle(SoftButton(kind: .primary)).help(L("เปิดดูจนจบ แล้วค่อยอนุญาต", "Open it to the end, then allow")) }
  }
  private func always(short: Bool) -> some View {
    Button(Say.always(ask, short: short)) { answer(.allowAlways) }.buttonStyle(SoftButton()).accessibilityLabel(Say.always(ask))
      .help(tip(L("อนุญาต แล้วไม่ถามอีก: ", "Allow, and do not ask again: ") + Say.always(ask), "⇧⌘↩"))
  }
  private var deny: some View {
    Button(L("ไม่อนุญาต", "Deny")) { denying = true }.buttonStyle(SoftButton()).help(tip(L("ไม่ให้ทำ จะบอกเหตุผลด้วยก็ได้", "Say no, with a reason if you like"), "⇧⌘D"))
  }
  private var reason: some View {
    VStack(alignment: .leading, spacing: 8) {
      GrowField(text: $words, focus: field, placeholder: L("เพราะอะไร หรือให้ทำอะไรแทน (ไม่ใส่ก็ได้)", "Why, or what to do instead (optional)"), send: refuse, back: back)
      HStack(spacing: 8) {
        Button(L("ส่งว่าไม่อนุญาต", "Send denial"), action: refuse).buttonStyle(SoftButton(kind: .danger)).help(L("ส่งคำตอบ  ↩", "Send it  ↩"))
        Button(L("กลับ", "Back"), action: back).buttonStyle(SoftButton(kind: .plain)).help(L("ยังไม่ตอบ  Esc", "Do not answer yet  Esc"))
      }
    }
  }
  private func refuse() { let r = words.trimmingCharacters(in: .whitespacesAndNewlines); answer(.deny(reason: r.isEmpty ? nil : r)) }

  // ── a menu ──
  private func choices(_ options: [AskOption]) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      ForEach(options) { o in
        ChoiceRow(option: o, open: typing == o.id, tip: o.takesText ? L("พิมพ์คำตอบเอง", "Type your own answer") : tip(L("ตอบข้อนี้", "Answer with this"), "\(o.id)")) {
          if o.takesText { words = ""; typing = typing == o.id ? nil : o.id } else { answer(.choose(o.id, text: nil)) }
        }
        if typing == o.id {
          VStack(alignment: .leading, spacing: 8) {
            GrowField(text: $words, focus: field, placeholder: L("พิมพ์คำตอบของคุณ", "Type your answer"), send: { send(o) }, back: back)
            HStack(spacing: 8) {
              Button(L("ส่งคำตอบ", "Send answer")) { send(o) }.buttonStyle(SoftButton(kind: .primary)).disabled(typed.isEmpty).help(L("ส่ง  ↩", "Send  ↩"))
              Button(L("กลับ", "Back"), action: back).buttonStyle(SoftButton(kind: .plain)).help("Esc")
            }
          }.padding(.vertical, 6)
        }
      }
      if typing == nil {
        HStack(spacing: 8) {
          if hasKeys, place == .chat { Txt(L("กดเลขบนคีย์บอร์ดก็ได้", "Or press the number"), .small, T.text3) }
          Spacer(minLength: 0)
          Button(L("ไม่เลือก", "Dismiss")) { answer(.cancel) }.buttonStyle(SoftButton(kind: .plain, height: 28)).help(L("ปิดคำถามนี้ แล้วพิมพ์คุยต่อได้เลย", "Close this question and carry on typing"))
        }.padding(.top, 4)
      }
    }
  }
  private var typed: String { words.trimmingCharacters(in: .whitespacesAndNewlines) }
  private func send(_ o: AskOption) { if !typed.isEmpty { answer(.choose(o.id, text: typed)) } }
}

/// one numbered choice: the whole row answers
private struct ChoiceRow: View {
  let option: AskOption, open: Bool, tip: String, action: () -> Void
  @State private var over = false
  var body: some View {
    Button(action: action) {
      HStack(alignment: .center, spacing: 10) {
        Text("\(option.id)").font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(T.text).frame(width: 22, height: 22).background(T.raised, in: .rect(cornerRadius: 6)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(T.ink(0.12)))
        VStack(alignment: .leading, spacing: 0) {
          Txt(option.label, Role.preview.weight(.medium), T.text)
          if let s = option.sub, !s.isEmpty { Txt(s, .small, T.text2) }
        }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
        if option.takesText { Image(systemName: "pencil").font(.system(size: 12)).foregroundStyle(T.text2) }
      }
      .padding(.horizontal, 8).padding(.vertical, 6).frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
      .background(over || open ? T.selected : T.page, in: .rect(cornerRadius: 10, style: .continuous)).contentShape(.rect(cornerRadius: 10))
    }.buttonStyle(.plain).hand().onHover { over = $0 }.help(tip)
  }
}

/// what the tool was given. A command as it is; a change of a file as path, old and new words
struct AskInput: View {
  let parts: [AskPart], folder: String?, perLine: Int
  @Binding var whole: Bool
  static func isLong(_ parts: [AskPart], _ perLine: Int) -> Bool { parts.contains { Foldable.isLong($0.text, perLine) } }
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      ForEach(parts) { p in
        switch p.kind {
        case .main: CodeBox(text: p.text, perLine: perLine, whole: $whole)
        case .file: CodeBox(text: Say.path(p.text, in: folder), perLine: perLine, whole: $whole).help(p.text)
        case .before, .removed: CodeBox(text: p.text, title: Say.part(p.kind), ground: T.danger.opacity(0.1), perLine: perLine, whole: $whole)
        case .after, .content: CodeBox(text: p.text, title: Say.part(p.kind), ground: T.success.opacity(0.12), perLine: perLine, whole: $whole)
        case .more: CodeBox(text: p.text, title: Say.part(p.kind), perLine: perLine, whole: $whole)
        }
      }
    }
  }
}
