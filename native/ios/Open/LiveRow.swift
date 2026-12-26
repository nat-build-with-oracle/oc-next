import OracleCore
import OracleKit
import SwiftUI

/// the answer that is being made: the same steps line and bubble it will have when it is done, so nothing jumps
struct LiveRow: View {
  let nav: Nav, c: Conversation, chat: Chat, lane: CGFloat
  var body: some View {
    let t = c.turn, who = chat.members.first { $0.name == t?.name }, room = lane - (who == nil ? 0 : 40)
    VStack(alignment: .leading, spacing: 4) {
      if let t {
        if !t.steps.isEmpty { StepsBlock(nav: nav, id: t.id, title: L("ทำไปแล้ว \(t.steps.count) ขั้น", t.steps.count == 1 ? "1 step so far" : "\(t.steps.count) steps so far"), steps: t.steps) }
        if !t.text.isEmpty {
          MarkdownView(t.text, style: T.markdown(), find: "").equatable().padding(.horizontal, 14).padding(.vertical, 9)
            .background(T.bubble, in: BubbleShape(mine: false, first: true, last: true))
            .contentShape(.contextMenuPreview, .rect(cornerRadius: R.card)).contextMenu { Button(L("คัดลอก", "Copy"), systemImage: "doc.on.doc") { Clip.copy(t.text) } }
            .frame(maxWidth: Bubble.isWide(t.text) ? room : min(640, room - 20), alignment: .leading)
        }
      }
    }
    .padding(.top, t.map { $0.steps.isEmpty && $0.text.isEmpty } ?? true ? 0 : 14).padding(.leading, who == nil ? 0 : 40)
    .frame(maxWidth: .infinity, alignment: .leading)
    // opened steps stay open when the answer is done
    .onChange(of: t?.id) { old, new in if let old, new == nil, nav.openSteps.remove(old) != nil, let m = c.messages.last, m.author == .oracle { nav.openSteps.insert(m.id) } }
  }
}

/// at the end of the chat while it works: who, what and how long. Stop is beside the text field, where it stays in sight
/// while one reads further up
struct WorkingLine: View {
  let nav: Nav, c: Conversation, chat: Chat
  var body: some View {
    let now: (Doing, Date)? = if let t = c.turn { (t.doing, t.since) } else if case .working(let d, let s) = chat.state { (d, s) } else { nil }
    if let (doing, since) = now, chat.asks.isEmpty || c.canStop {
      let name = c.turn?.name ?? (chat.kind == .group ? doing.detail : nil), face = chat.members.first { $0.name == name }?.face ?? chat.face, waits = !chat.asks.isEmpty
      HStack(spacing: 10) {
        FaceView(face, size: 28, corner: Face.soft)
        if waits { Icon("hand.raised.fill", 14, T.needsText) } else { PulseDots(T.ink(of: face, 3), size: 6, gap: 3.5, rise: 3, seconds: 0.9).frame(height: 9) }
        Txt(waits ? L("รอคุณตอบ", "Waiting for you") : name.map { L("\($0) กำลังตอบ", "\($0) is answering") } ?? Say.doing(doing), .preview, waits ? T.needsText : T.text3).lineLimit(2).truncationMode(.middle)
        if !waits { Clock(since, .preview, T.text3) }
      }.frame(maxWidth: .infinity, minHeight: 32, alignment: .leading).padding(.top, 14).accessibilityElement(children: .combine)
    }
  }
}
