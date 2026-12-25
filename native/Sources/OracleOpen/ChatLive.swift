import OracleCore
import OracleKit
import SwiftUI

/// the answer that is being made: the same steps line and bubble it will have when it is done, so nothing jumps
struct LiveTurnView: View {
  let nav: Nav, c: Conversation, chat: Chat, lane: CGFloat
  var body: some View {
    let t = c.turn, who = chat.members.first { $0.name == t?.name }
    VStack(alignment: .leading, spacing: 4) {
      if let t, !t.steps.isEmpty { StepsBlock(nav: nav, id: t.id, title: L("ทำไปแล้ว \(t.steps.count) ขั้น", t.steps.count == 1 ? "1 step so far" : "\(t.steps.count) steps so far"), steps: t.steps) }
      if let t, !t.text.isEmpty {
        MarkdownView(t.text, style: T.markdown(), find: "").equatable().padding(.horizontal, 14).padding(.vertical, 8)
          .background(T.bubble, in: BubbleShape(mine: false, first: true, last: true))
          .contextMenu { Button(L("คัดลอก", "Copy")) { Mac.copy(t.text) } }
          .frame(maxWidth: t.text.contains("```") || t.text.contains("|--") ? lane - 66 : min(720, lane * 0.8), alignment: .leading)
      }
    }
    .padding(.top, t == nil || (t!.steps.isEmpty && t!.text.isEmpty) ? 0 : 12).padding(.leading, who == nil ? 0 : 40)
    .frame(maxWidth: .infinity, alignment: .leading)
    // opened steps stay open when the answer is done
    .onChange(of: t?.id) { old, new in if let old, new == nil, nav.openSteps.remove(old) != nil, let m = c.messages.last, m.author == .oracle { nav.openSteps.insert(m.id) } }
  }
}

/// at the end of the chat while it works: who, what and how long. Stop is in the text field, where it stays in sight
/// while one reads further up
struct WorkingLine: View {
  let nav: Nav, c: Conversation, chat: Chat
  var body: some View {
    let now: (Doing, Date)? = if let t = c.turn { (t.doing, t.since) } else if case .working(let d, let s) = chat.state { (d, s) } else { nil }
    if let (doing, since) = now, chat.asks.isEmpty || c.canStop {
      let name = c.turn?.name ?? (chat.kind == .group ? doing.detail : nil), who = chat.members.first { $0.name == name }
      let face = who?.face ?? chat.face
      let c1 = RGB(face.color), waits = !chat.asks.isEmpty
      HStack(spacing: 8) {
        FaceView(face, size: 26, corner: Face.soft)
        if waits { Image(systemName: "hand.raised.fill").font(.system(size: 12)).foregroundStyle(T.needsText) }
        else { PulseDots(Color(light: c1.readable(on: RGB("#F4F5F7"), 3), dark: c1.readable(on: RGB("#15161A"), 3)), size: 5, gap: 3, rise: 3, seconds: 0.9).frame(height: 8) }
        Txt(waits ? L("รอคุณตอบ", "Waiting for you") : name.map { L("\($0) กำลังตอบ", "\($0) is answering") } ?? Say.doing(doing), .preview, waits ? T.needsText : T.text3).lineLimit(1).truncationMode(.middle)
        if !waits { RunningClock(since: since).font(Role.small.font).foregroundStyle(T.text3).fixedSize() }
      }.frame(maxWidth: .infinity, minHeight: 28, alignment: .leading).padding(.top, 12)
      .accessibilityElement(children: .contain)
    }
  }
}
