import OracleCore
import OracleKit
import SwiftUI

/// one finished message with everything around it: the day or "new" line, the steps, the bubble, files, what went wrong
struct MessageRow: View {
  let nav: Nav, chat: Chat, row: LaneRow, lane: CGFloat
  /// the search is at this message
  var isHit = false
  let pick: (Message) -> Void
  private var m: Message { row.message }
  private var mine: Bool { m.author == .me }
  private var inGroup: Bool { chat.kind == .group && !mine }
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if let d = row.stamp { Txt(Say.day(d), .small, T.text3).frame(maxWidth: .infinity, minHeight: 24).padding(.top, 16).accessibilityAddTraits(.isHeader) }
      if row.isNew { NewLine().padding(.top, 14) }
      if m.author == .note { Txt(Say.note(m), .small, T.text3).multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 24).padding(.top, 12) }
      else if inGroup { room.padding(.top, row.first ? 16 : 3) }
      else { content.padding(.top, row.first ? 14 : 3) }
    }
  }
  private var content: some View {
    let room = lane - (inGroup ? 40 : 0)
    return VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
      if !m.steps.isEmpty { StepsBlock(nav: nav, id: m.id, title: Say.folded(m), failed: Say.failedSteps(m), steps: m.steps, plan: m.plan) }
      if !m.files.isEmpty { MessageFiles(files: m.files, mine: mine, width: min(400, room * 0.82)) }
      if !m.text.isEmpty { bubble(room) }
      if m.failure != nil { FailureCard(message: m, chat: chat, nav: nav).frame(maxWidth: 520, alignment: .leading) }
      if m.delivery == .notSent { NotSent(nav: nav, chat: chat, message: m) }
    }.frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
  }
  /// in a group: whose words these are, once for a run of them
  private var room: some View {
    let who = chat.members.first { $0.name == m.name }
    return HStack(alignment: .bottom, spacing: 8) {
      Group { if row.last, let who { FaceView(who.face, size: 32, corner: Face.soft) } else { Color.clear } }.frame(width: 32, height: 32)
      VStack(alignment: .leading, spacing: 3) {
        if row.first, let n = m.name { Txt(n, .small.weight(.semibold), who.map { T.ink(of: $0.face) } ?? T.text3).lineLimit(1).padding(.leading, 14) }
        content
      }
    }
  }
  private func bubble(_ room: CGFloat) -> some View {
    let tint = chat.tint, wide = Bubble.isWide(m.text), shape = BubbleShape(mine: mine, first: row.first || !m.steps.isEmpty, last: row.last)
    // a ring with a gap: it shows on an orange or gold bubble too
    let lit = nav.scroller.flash == m.id || isHit
    return MarkdownView(m.text, style: mine ? T.markdown(on: tint) : T.markdown(), find: nav.find ?? "").equatable()
      .padding(.horizontal, 14).padding(.vertical, 9).background(mine ? tint.color : T.bubble, in: shape)
      .overlay { if mine, Bubble.isFaint(tint) { shape.stroke(T.strongLine) } }
      .overlay { if lit { BubbleShape(mine: mine, first: true, last: true).stroke(T.needs, lineWidth: 2).padding(-4) } }
      .opacity(m.delivery == .sending ? 0.65 : 1)
      .contentShape([.contextMenuPreview, .dragPreview], shape).contextMenu { MessageMenu(nav: nav, chat: chat, message: m, pick: pick) }
      .frame(maxWidth: wide ? room : mine ? min(560, room * 0.84) : min(640, room - 20), alignment: mine ? .trailing : .leading)
      .accessibilityElement(children: .contain).accessibilityLabel(mine ? L("คุณ", "You") : m.name ?? Who.name(chat, nav.store))
  }
}

enum Bubble {
  /// tables and code get all the room there is; the rest stays easy to read
  static func isWide(_ text: String) -> Bool { text.contains("```") || text.contains("|--") || text.contains("| --") }
  /// a colour that would melt into the page gets a line around it
  static func isFaint(_ c: RGB) -> Bool { c.contrast(T.pageLight) < 1.3 || c.contrast(T.pageDark) < 1.3 }
}

/// 20 round; where it touches the bubble of the same sender, on the sender's side, 6
struct BubbleShape: Shape {
  let mine: Bool, first: Bool, last: Bool
  func path(in r: CGRect) -> Path {
    let big = min(R.card, r.height / 2), top = first ? big : 6, foot = last ? big : 6
    return UnevenRoundedRectangle(topLeadingRadius: mine ? big : top, bottomLeadingRadius: mine ? big : foot, bottomTrailingRadius: mine ? foot : big, topTrailingRadius: mine ? top : big, style: .continuous).path(in: r)
  }
}

/// a long press on a message: when it was, and what one can do with it
private struct MessageMenu: View {
  let nav: Nav, chat: Chat, message: Message, pick: (Message) -> Void
  /// the words this is about: one's own, or the ones an answer came to
  private var question: Message? {
    if message.author == .me { return message }
    let all = nav.store.conversation(chat.id).messages
    return all.firstIndex { $0.id == message.id }.flatMap { all[..<$0].last { $0.author == .me } }
  }
  var body: some View {
    Section(message.at.map(Say.day) ?? "") {
      Button(L("ตอบข้อความนี้", "Reply"), systemImage: "arrowshape.turn.up.left") { nav.reply(to: message); nav.focus.call() }
      Button(L("คัดลอก", "Copy"), systemImage: "doc.on.doc") { Clip.copy(message.text) }
      Button(L("เลือกข้อความ…", "Select text…"), systemImage: "selection.pin.in.out") { pick(message) }
    }
    Section {
      if !message.steps.isEmpty { Button(nav.openSteps.contains(message.id) ? L("ซ่อนขั้นตอน", "Hide the steps") : L("ดูขั้นตอน", "Show the steps"), systemImage: "list.bullet") { nav.openSteps.formSymmetricDifference([message.id]) } }
      if message.delivery == .sent, let q = question, !q.text.isEmpty { Button(L("ถามอีกครั้ง", "Ask again"), systemImage: "arrow.clockwise") { nav.store.say(q.text, to: chat.id); nav.scroller.jump() } }
    }
  }
}

private struct NewLine: View {
  var body: some View {
    let c = T.accentText
    HStack(spacing: 10) { Rectangle().fill(c.opacity(0.5)).frame(height: 1); Txt(L("ข้อความใหม่", "New messages"), .small.weight(.bold), c).fixedSize(); Rectangle().fill(c.opacity(0.5)).frame(height: 1) }.frame(minHeight: 24).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
  }
}

private struct NotSent: View {
  let nav: Nav, chat: Chat, message: Message
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let all = reader.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 0)) : AnyLayout(HStackLayout(spacing: 6))
    all {
      HStack(spacing: 6) { Icon("exclamationmark.circle.fill", 14, T.dangerText); Txt(L("ยังไม่ได้ส่ง", "Not sent"), .small.weight(.medium), T.dangerText) }
      Button(L("ส่งอีกครั้ง", "Send again")) { nav.store.sendAgain(message, in: chat.id) }.buttonStyle(SoftButton(height: 36))
      Button(L("ลบ", "Remove")) { nav.store.forget(message, in: chat.id) }.buttonStyle(SoftButton(kind: .plain, height: 36))
    }
  }
}
