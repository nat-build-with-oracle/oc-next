import OracleCore
import OracleKit
import SwiftUI

/// What waits for the person: allow a tool, or pick from a menu. The same card in the chat, on top of the list and among all
/// that waits, so the same question always looks and works the same. In a list its head opens the chat, and only a request
/// that can be read there to its last letter can be allowed there.
struct AskCard: View {
  enum Place { case chat, list }
  let ask: Ask, chat: Chat, nav: Nav
  var place = Place.chat
  /// Another card may slide under the finger that has just answered the last one, or that was on its way to a row of the
  /// list. For half a second its buttons do not hear a tap.
  @State private var hears = false
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      if place == .list { Button { nav.go(chat.id) } label: { AskHead(ask: ask, chat: chat, nav: nav, place: place) }.buttonStyle(.row(T.inner)).accessibilityHint(L("เปิดแชทนี้", "Opens this chat")) }
      else { AskHead(ask: ask, chat: chat, nav: nav, place: place) }
      Group {
        switch ask.kind {
        case .approval: AskApproval(ask: ask, chat: chat, nav: nav, place: place)
        case .menu(let question, let options): AskMenu(ask: ask, question: question, options: options, chat: chat, nav: nav, place: place)
        }
      }.allowsHitTesting(hears)
      // that the line is broken is said above the list or over the text field
      if nav.store.isOff { Txt(L("ตอบได้เมื่อต่อติดแล้ว", "You can answer once it is connected"), .small, T.needs).whole() }
      else if place == .list, let p = nav.store.conversation(chat.id).problem { Txt(Say.problem(p), .small, T.danger).whole() }
    }
    .padding(16).frame(maxWidth: place == .chat ? 560 : .infinity, alignment: .leading).paperCard(ring: T.needs.opacity(place == .chat ? 0.5 : 0.35))
    .accessibilityElement(children: .contain)
    .task(id: ask.id) { hears = false; try? await Task.sleep(for: .seconds(0.5)); hears = true }
    .id(ask.id)
  }
}

extension Ask {
  /// whose face and colour its card wears: in a group the one who asks, not the group's first
  func face(in chat: Chat) -> Face { from.flatMap { who in chat.members.first { $0.name == who }?.face } ?? chat.face }
}

/// who asks, what for, where, and since when
private struct AskHead: View {
  let ask: Ask, chat: Chat, nav: Nav, place: AskCard.Place
  @Environment(\.dynamicTypeSize) private var reader
  private var title: String {
    switch ask.kind {
    case .approval(let tool, _, _, _): Say.askTitle(tool, who)
    case .menu: ask.boxes.isEmpty ? L("\(who) ให้คุณเลือก", "\(who) asks you to pick") : L("\(who) ให้คุณเลือก ได้หลายข้อ", "\(who) asks you to pick one or more")
    }
  }
  /// in a group, a topic or a task that is not the chat itself
  private var who: String { Say.asker(ask, chat, called: nav.speaker(chat)) }
  /// away from its chat it says which one that is, where the title has another name
  private var about: String? { place == .list && (ask.from ?? nav.speaker(chat)) != Say.name(chat) ? Say.name(chat) : nil }
  var body: some View {
    HStack(alignment: reader.isAccessibilitySize ? .top : .center, spacing: 12) {
      FaceView(ask.face(in: chat), size: 44)
      VStack(alignment: .leading, spacing: 1) {
        Txt(title, .name, T.text).whole().multilineTextAlignment(.leading)
        // a menu is seen on a screen: nobody knows since when it stands there
        TimelineView(.periodic(from: ask.at, by: 60)) { t in
          let folder = (ask.place(in: chat)?.folder as NSString?)?.lastPathComponent
          let facts = [about, folder, ask.isApproval ? Say.waits(ask.at, t.date) : nil].compactMap { $0 }
          // both in one line, or each in its own: "waiting" is never parted from how long
          ViewThatFits(in: .horizontal) {
            Txt(facts.joined(separator: " · "), .small, T.text2).lineLimit(1).fixedSize()
            VStack(alignment: .leading, spacing: 0) { ForEach(facts, id: \.self) { Txt($0, .small, T.text2).whole() } }
          }
        }
      }
      Spacer(minLength: 0)
      if place == .list { Chevron(open: false) }
    }.contentShape(Rectangle()).accessibilityElement(children: .combine)
  }
}

/// a tool that wants to run
private struct AskApproval: View {
  let ask: Ask, chat: Chat, nav: Nav, place: AskCard.Place
  @State private var reads = false
  @State private var says = false
  @State private var reason = ""
  private var may: Bool { place == .list ? ask.isWhole : AskGate.shared.mayAllow(ask) }
  /// without a line one can still read it, only not answer
  private var off: Bool { nav.store.isOff }
  private var tint: Tint { .of(ask.face(in: chat)) }
  /// a tap that came too soon after the last one, or a second one, is no answer: then the hand feels nothing either
  private func say(_ a: AskAnswer) { if nav.store.answer(ask, in: chat.id, a) != nil { Touch.answered() } }
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      AskParts(ask: ask, folder: ask.place(in: chat)?.cwd, short: place == .list)
      if says { why } else {
        SideBySide {
          Button(L("ไม่อนุญาต", "Deny")) { say(.deny(reason: nil)) }.buttonStyle(Pill(kind: .danger, wide: true)).disabled(off).mark(.deny)
          if may { Button(L("อนุญาต", "Allow")) { say(.allow) }.buttonStyle(Pill(kind: .tint(tint), wide: true)).disabled(off).mark(.allow) }
          else { Button(L("อ่านทั้งหมดก่อน", "Read it all first")) { if place == .chat { reads = true } else { nav.go(chat.id) } }.buttonStyle(Pill(kind: .tint(tint), wide: true)).mark(.readAll) }
        }
        // (without a line the two that are left over would only be pale words)
        if place == .chat, !off {
          SideBySide {
            Button { says = true } label: { small(L("ไม่อนุญาต พร้อมเหตุผล", "Deny with a reason")) }.buttonStyle(.row(T.inner))
            if may { Button { say(.allowAlways) } label: { small(Say.always(ask)) }.buttonStyle(.row(T.inner)).mark(.allowAlways) }
          }.padding(.vertical, -6)
        }
      }
    }
    .sheet(isPresented: $reads) {
      AskReader(ask, chat: chat, store: nav.store, style: AskStyle(ground: T.side, text: T.text, second: T.text2, code: T.sheet, before: T.danger.opacity(0.10), after: T.success.opacity(0.12), tint: tint.fill, onTint: tint.onFill, danger: T.danger)) { reads = false }
    }
  }
  private func small(_ words: String) -> some View { Txt(words, .label, T.text2).multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 44).padding(.horizontal, 4) }
  private var why: some View {
    HStack(alignment: .bottom, spacing: 4) {
      RoundButton("chevron.left", L("กลับ", "Back")) { says = false; reason = "" }
      WordsField(L("เหตุผล (ไม่ใส่ก็ได้)", "Reason (optional)"), text: $reason, lines: 1...4, takesFocus: true).padding(.horizontal, 16).padding(.vertical, 10).frame(minHeight: 44).background(T.ink(0.06), in: .rect(cornerRadius: 22, style: .continuous))
      Button(L("ไม่อนุญาต", "Deny")) { let r = reason.trimmingCharacters(in: .whitespacesAndNewlines); say(.deny(reason: r.isEmpty ? nil : r)) }.buttonStyle(Pill(kind: .danger)).disabled(off).padding(.leading, 4).mark(.denySend)
    }
  }
}

/// What the tool was given: the command, or the file and what changes in it. What a card has to leave out it says.
struct AskParts: View {
  let ask: Ask, folder: String?
  /// a list shows the beginning only
  var short = false
  var body: some View {
    // but what may be allowed there stands there to its last letter
    let short = short && !ask.isWhole, parts = short ? Array(ask.parts.prefix(2)) : ask.parts
    VStack(alignment: .leading, spacing: 8) {
      ForEach(parts) { p in
        let more = Asked.hidden(p), limit = short ? 3 : Asked.limit
        VStack(alignment: .leading, spacing: 4) {
          if let t = Say.part(p.kind) { Txt(t, .small, T.text2) }
          Txt(Asked.text(p, in: folder), .code, T.text).lineLimit(more > 0 || short ? limit : nil).whole().frame(maxWidth: .infinity, alignment: .leading)
          if more > 0, !short { Txt(L("ยังมีอีก \(more) บรรทัด", "\(more) more lines"), .small.weight(.medium), T.needs) }
        }.padding(.horizontal, 14).padding(.vertical, 10).background(ground(p.kind), in: .rect(cornerRadius: T.inner, style: .continuous)).accessibilityElement(children: .combine)
      }
    }
  }
  private func ground(_ k: AskPart.Kind) -> Color { switch k { case .before, .removed: T.danger.opacity(0.09); case .after, .content: T.success.opacity(0.11); default: T.ink(0.05) } }
}

/// what a hand feels: only what it did itself, and only what matters
@MainActor enum Touch {
  static func answered() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
  static func sent() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
}
