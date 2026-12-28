import OracleCore
import OracleKit
import SwiftUI

/// a menu an oracle stopped at: the question, and choices to tap. One of them may ask for words. Or boxes to tick, and a button that sends them
struct AskMenu: View {
  let ask: Ask, question: String, options: [AskOption], chat: Chat, nav: Nav, place: AskCard.Place
  @State private var writes: Int?
  @State private var words = ""
  @State private var all = false
  private var off: Bool { nav.store.isOff }
  private var tint: Tint { .of(ask.face(in: chat)) }
  private var gate: AskGate { .shared }
  private var isSeveral: Bool { !ask.boxes.isEmpty }
  private func say(_ a: AskAnswer) { if nav.store.answer(ask, in: chat.id, a) != nil { Touch.answered() } }
  /// a list has room for the first few; one that takes words is answered in the chat
  private var shown: [AskOption] { place == .chat ? options : Array(options.filter { !$0.takesText }.prefix(3)) }
  var body: some View {
    let q = question.trimmingCharacters(in: .whitespacesAndNewlines), long = Asked.isLong(question: q), may = AskGate.shared.mayAllow(ask)
    VStack(alignment: .leading, spacing: 12) {
      Txt(q, .body, T.text).lineLimit(long && !(all && place == .chat) ? 7 : nil).whole()
      AskClock(ask)
      // some questions are a whole plan: nobody agrees to one by its first lines
      if long, place == .chat { Button(all ? L("ย่อ", "Show less") : L("อ่านทั้งหมด", "Read all of it")) { readAll() }.buttonStyle(may ? Pill() : Pill(kind: .tint(tint), wide: true)).mark(.readAll) }
      if may, isSeveral, place != .chat { Button(L("ตอบในแชท", "Answer in the chat")) { nav.go(chat.id) }.buttonStyle(Pill(kind: .tint(tint), wide: true)) }
      else if may { choices } else if place == .list { Button(L("อ่านแล้วตอบในแชท", "Read and answer in the chat")) { nav.go(chat.id) }.buttonStyle(Pill(kind: .tint(tint), wide: true)) }
    }
  }
  /// the line one was reading stays where it is, the rest opens below it
  private func readAll() {
    nav.scroller.stay()
    all.toggle()
    if all { nav.store.holdAnswers(); AskGate.shared.finished(ask) }
  }
  private var choices: some View {
    VStack(spacing: 8) {
      ForEach(shown) { o in if isSeveral { box(o) } else if writes == o.id { field(o) } else { choice(o) } }
      if isSeveral {
        let all = gate.several(ask), n = gate.ticked(ask).count
        Button(n == 0 ? L("ส่งคำตอบ", "Send the answer") : L("ส่ง \(n) ข้อ", n == 1 ? "Send 1 answer" : "Send \(n) answers")) { if let all { say(all) } }.buttonStyle(Pill(kind: .tint(tint), wide: true)).disabled(off || all == nil).padding(.top, 4)
      }
      if place == .chat { if !off { Button { say(.cancel) } label: { quiet(L("ไม่เลือก", "Cancel")) }.buttonStyle(.row(T.inner)).accessibilityHint(L("\(nav.speaker(chat)) จะหยุดรอ", "\(nav.speaker(chat)) stops waiting")) } }
      else if shown.count < options.count { Button { nav.go(chat.id) } label: { quiet(L("ตัวเลือกอื่นอยู่ในแชท", "More choices in the chat")) }.buttonStyle(.row(T.inner)) }
    }
  }
  private func quiet(_ words: String) -> some View { Txt(words, .label, T.text2).frame(maxWidth: .infinity, minHeight: 44) }
  private func choice(_ o: AskOption) -> some View {
    Button { if o.takesText { words = ""; writes = o.id } else { say(.choose(o.id, text: nil)) } } label: { face(o, on: nil) }
    // without a line it cannot be chosen, but still be read
    .buttonStyle(Press(shape: RoundedRectangle(cornerRadius: 24, style: .continuous), ground: T.ink(0.05), fades: false)).disabled(off)
    .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).accessibilityLabel(["\(o.id)", o.words, o.sub ?? ""].filter { !$0.isEmpty }.joined(separator: ", "))
  }
  /// a tap ticks it, and nothing is sent. The one for words opens a field under it
  private func box(_ o: AskOption) -> some View {
    let on = gate.ticked(ask).contains(o.id)
    return VStack(spacing: 8) {
      Button { gate.tick(o.id, ask) } label: { face(o, on: on) }.buttonStyle(Press(shape: RoundedRectangle(cornerRadius: 24, style: .continuous), ground: on ? tint.fill.opacity(0.14) : T.ink(0.05), fades: false)).disabled(off)
        .accessibilityElement(children: .ignore).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton).accessibilityLabel([o.words, o.sub ?? ""].filter { !$0.isEmpty }.joined(separator: ", "))
      if o.takesText, on {
        WordsField(L("พิมพ์คำตอบ", "Type your answer"), text: Binding(get: { gate.own[ask.id] ?? "" }, set: { gate.own[ask.id] = $0 }), lines: 1...5, takesFocus: true).padding(.horizontal, 16).padding(.vertical, 10).frame(minHeight: 44).background(T.ink(0.06), in: .rect(cornerRadius: 22, style: .continuous))
      }
    }
  }
  /// on: a box, and whether it is ticked
  private func face(_ o: AskOption, on: Bool?) -> some View {
    HStack(spacing: 12) {
      if let on { Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 24)).foregroundStyle(on ? T.accent : T.text2).frame(width: 28, height: 28) }
      else { Text("\(o.id)").sign(15, .semibold).monospacedDigit().foregroundStyle(T.text).frame(minWidth: 28, minHeight: 28).background(T.ink(0.08), in: .circle) }
      VStack(alignment: .leading, spacing: 0) {
        Txt(o.words, .body.weight(.medium), off ? T.text2 : T.text).whole()
        if let s = o.sub, !s.isEmpty { Txt(s, .small, T.text2).whole() }
      }.multilineTextAlignment(.leading)
      Spacer(minLength: 0)
      if o.takesText { Image(systemName: "keyboard").font(.system(size: 15)).foregroundStyle(T.text2) }
    }.padding(.leading, 10).padding(.trailing, 14).padding(.vertical, 8).frame(minHeight: 48)
  }
  private func field(_ o: AskOption) -> some View {
    let clean = words.trimmingCharacters(in: .whitespacesAndNewlines)
    return HStack(alignment: .bottom, spacing: 4) {
      RoundButton("chevron.left", L("กลับไปที่ตัวเลือก", "Back to the choices")) { writes = nil }
      WordsField(o.words, text: $words, lines: 1...5, takesFocus: true).padding(.horizontal, 16).padding(.vertical, 10).frame(minHeight: 44).background(T.ink(0.06), in: .rect(cornerRadius: 22, style: .continuous))
      RoundButton("arrow.up", L("ส่งคำตอบ", "Send this answer"), size: 34, ground: clean.isEmpty ? T.ink(0.07) : tint.fill, ink: clean.isEmpty ? T.text2 : tint.onFill) { say(.choose(o.id, text: clean)) }.disabled(clean.isEmpty || off)
    }
  }
}
