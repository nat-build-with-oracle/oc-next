import OracleCore
import OracleKit
import SwiftUI

/// a menu an oracle stopped at: the question, and numbered choices one can click or press
struct CardsMenu: View {
  let ask: Ask, question: String, options: [AskOption], chat: Chat, nav: Nav, place: AskCard.Place
  /// the choice whose words are being written
  @State private var writing: Int?
  @State private var words = ""
  @State private var whole = false
  private var small: Bool { place != .chat }
  private var off: Bool { if case .offline = nav.store.connection { return true }; return false }
  private var hasKeys: Bool { place == .chat && nav.chat == chat.id && chat.asks.last?.id == ask.id }
  private func say(_ a: AskAnswer) { if nav.store.answer(ask, in: chat.id, a) != nil, place == .chat { nav.focus.take() } }
  /// some questions are a whole plan: nobody agrees to one by its first lines
  private var isShut: Bool { !AskGate.shared.mayAllow(ask) }
  private var gate: AskGate { .shared }
  private var isSeveral: Bool { !ask.boxes.isEmpty }

  var body: some View {
    CardsShell(title: isSeveral ? L("\(Say.asker(ask, chat, called: Here.name(chat))) ให้คุณเลือก ได้หลายข้อ", "\(Say.asker(ask, chat, called: Here.name(chat))) asks you to pick one or more") : L("\(Say.asker(ask, chat, called: Here.name(chat))) ให้คุณเลือก", "\(Say.asker(ask, chat, called: Here.name(chat))) asks you to pick"), symbol: "list.number", ask: ask, chat: chat, nav: nav, place: place) {
      text
      AskClock(ask)
      VStack(spacing: 6) { ForEach(options) { o in if isSeveral { box(o) } else if writing == o.id { field(o) } else { row(o) } } }.disabled(off || isShut)
      HStack(spacing: 8) {
        if isShut { Txt(L("อ่านคำถามให้หมดก่อน แล้วจึงเลือกได้", "Read all of the question, then you can choose"), .small, T.text2) }
        else if hasKeys, let last = options.last(where: { !$0.takesText && $0.id < 10 })?.id, last > 1 { Txt(isSeveral ? L("คลิก หรือกด 1 ถึง \(last) แล้ว ↩", "Click, or press 1 to \(last), then ↩") : L("คลิก หรือกด 1 ถึง \(last)", "Click, or press 1 to \(last)"), .small, T.text3) }
        Spacer(minLength: 0)
        Button(L("ไม่เลือก", "Cancel")) { say(.cancel) }.buttonStyle(Pill(kind: .quiet, height: small ? 24 : 28)).disabled(off)
          .help(L("ปิดคำถามนี้ \(Here.name(chat)) จะหยุดรอ", "Close this question. \(Here.name(chat)) stops waiting."))
        if isSeveral {
          let all = gate.several(ask), n = gate.ticked(ask).count
          Button(n == 0 ? L("ส่งคำตอบ", "Send") : L("ส่ง \(n) ข้อ", "Send \(n)")) { if let all { say(all) } }.buttonStyle(Pill(kind: .tint(.of(Here.face(chat))), height: small ? 24 : 28)).disabled(off || isShut || all == nil)
        }
      }
    }
  }
  private var text: some View {
    let q = question.trimmingCharacters(in: .whitespacesAndNewlines), long = Asked.isLong(question: q)
    return VStack(alignment: .leading, spacing: 6) {
      Txt(q, small ? Role(13, .medium, line: 18, thai: 21) : Role(15, line: 22, thai: 25), T.text).lineLimit(long && !whole ? 6 : nil).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
      if long { Button(whole ? L("ย่อ", "Show less") : L("อ่านทั้งหมด", "Read all of it")) { whole.toggle(); if whole { nav.store.holdAnswers(); AskGate.shared.finished(ask) } }.buttonStyle(Pill(kind: isShut ? .tint(.of(Here.face(chat))) : .quiet, height: 24)) }
    }
  }
  private func row(_ o: AskOption) -> some View {
    Button { if o.takesText { words = ""; writing = o.id } else { say(.choose(o.id, text: nil)) } } label: { CardsChoice(option: o, small: small, key: hasKeys && !o.takesText && o.id < 10) }
      .buttonStyle(CardsChoiceStyle()).accessibilityLabel("\(o.id). \(o.words)")
      .help(o.takesText ? L("เปิดช่องให้พิมพ์", "Opens a field to type in") : L("ตอบข้อนี้", "Answer with this") + (hasKeys && o.id < 10 ? " (\(o.id))" : ""))
  }
  /// one of several: a click ticks it, and nothing is sent before the button. The one for words opens a field under it
  private func box(_ o: AskOption) -> some View {
    let on = gate.ticked(ask).contains(o.id)
    return VStack(alignment: .leading, spacing: 0) {
      Button { gate.tick(o.id, ask) } label: { CardsChoice(option: o, small: small, key: false, on: on) }.buttonStyle(CardsChoiceStyle())
        .accessibilityLabel(o.words).accessibilityValue(on ? L("เลือกอยู่", "ticked") : L("ยังไม่เลือก", "not ticked")).help(on ? L("เอาออก", "Take it out") : L("เลือกข้อนี้ด้วย", "Pick this one, too"))
      if o.takesText, on {
        SheetField(height: small ? 30 : 36) {
          KeyField(L("พิมพ์คำตอบ", "Type your answer"), text: Binding(get: { gate.own[ask.id] ?? "" }, set: { gate.own[ask.id] = $0 }), size: small ? 13 : 14, color: T.text, hint: T.text3) { k in
            switch k { case .take: if let all = gate.several(ask) { say(all) }; return true; case .escape: gate.tick(o.id, ask); if place == .chat { nav.focus.take() }; return true; default: return false }
          }
        }.padding(.top, 6)
      }
    }
  }
  private func field(_ o: AskOption) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Txt(o.words, Role(small ? 13 : 14, .medium, line: 19, thai: 22), T.text)
      SheetField(height: small ? 30 : 36) {
        KeyField(L("พิมพ์คำตอบ", "Type your answer"), text: $words, size: small ? 13 : 14, color: T.text, hint: T.text3) { k in
          switch k { case .take: send(o); return true; case .escape: writing = nil; if place == .chat { nav.focus.take() }; return true; default: return false }
        }
      }
      HStack(spacing: 8) {
        Spacer(minLength: 0)
        Button(L("กลับ", "Back")) { writing = nil }.buttonStyle(Pill(kind: .quiet, height: 28)).help(L("กลับไปที่ตัวเลือก Esc", "Back to the choices Esc"))
        Button(L("ส่ง", "Send")) { send(o) }.buttonStyle(Pill(kind: .tint(.of(Here.face(chat))), height: 28)).disabled(words.trimmingCharacters(in: .whitespaces).isEmpty).help(L("ส่งคำตอบ ↩", "Send this answer ↩"))
      }
    }
    .padding(12).background(T.ink(0.045), in: .rect(cornerRadius: 12, style: .continuous))
  }
  private func send(_ o: AskOption) { let t = words.trimmingCharacters(in: .whitespacesAndNewlines); if !t.isEmpty { say(.choose(o.id, text: t)) } }
}

private struct CardsChoice: View {
  let option: AskOption, small: Bool, key: Bool
  /// a box, and whether it is ticked
  var on: Bool?
  var body: some View {
    HStack(spacing: 10) {
      if let on { Image(systemName: on ? "checkmark.square.fill" : "square").font(.system(size: 17, weight: .medium)).foregroundStyle(on ? T.accent : T.text2).frame(width: 24, height: 24) }
      else { Text("\(option.id)").font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(T.text2).frame(width: 24, height: 24).background(T.ink(0.08), in: .rect(cornerRadius: 6, style: .continuous)) }
      VStack(alignment: .leading, spacing: 0) {
        Txt(option.words, Role(small ? 13 : 14, .medium, line: 19, thai: 22), T.text).fixedSize(horizontal: false, vertical: true)
        if let s = option.sub, !s.isEmpty { Txt(s, small ? .small : .body, T.text2).fixedSize(horizontal: false, vertical: true) }
      }.multilineTextAlignment(.leading)
      Spacer(minLength: 0)
      if option.takesText { Image(systemName: "character.cursor.ibeam").font(.system(size: 13)).foregroundStyle(T.text3) }
    }
    .padding(.horizontal, 10).padding(.vertical, 7).frame(minHeight: small ? 38 : 46)
  }
}

/// one choice: a soft box that answers when it is pressed
struct CardsChoiceStyle: ButtonStyle {
  func makeBody(configuration c: Configuration) -> some View { Drawn(label: c.label, pressed: c.isPressed) }
  private struct Drawn<L: View>: View {
    let label: L, pressed: Bool
    @State private var over = false
    @Environment(\.isEnabled) private var on
    var body: some View {
      label.background(T.ink(over && on ? 0.10 : 0.045), in: .rect(cornerRadius: 12, style: .continuous)).contentShape(.rect(cornerRadius: 12))
        .scaleEffect(pressed ? 0.99 : 1).opacity(on ? 1 : 0.5).hand().onHover { over = $0 }.animation(.easeOut(duration: 0.12), value: over)
    }
  }
}
