import OracleCore
import OracleKit
import SwiftUI

/// one finished message with everything around it: the time or "new" line, the steps, the bubble, files, what went wrong
struct MessageRow: View {
  let nav: Nav, chat: Chat, row: LaneRow, lane: CGFloat
  /// the search is at this message
  var isHit = false
  private var m: Message { row.message }
  private var mine: Bool { m.author == .me }
  private var group: Bool { chat.kind == .group }
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if let d = row.stamp { Txt(Say.day(d), .headerSub, T.text3).frame(maxWidth: .infinity, minHeight: 24).padding(.top, 14) }
      if row.isNew { NewLine().padding(.top, 12) }
      if m.author == .note { Txt(Say.note(m), .small, T.text3).multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 24).padding(.top, 10) }
      else if group, !mine { inRoom.padding(.top, row.first ? 14 : 2) }
      else { content.padding(.top, row.first ? 12 : 2) }
    }
  }

  @ViewBuilder private var content: some View {
    VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
      if !m.steps.isEmpty { StepsBlock(nav: nav, id: m.id, title: Say.folded(m), failed: Say.failedSteps(m), steps: m.steps, plan: m.plan) }
      if !m.files.isEmpty { BubbleFiles(files: m.files, mine: mine, width: min(420, lane * 0.8)) }
      if !m.text.isEmpty { Bubble(nav: nav, chat: chat, row: row, lane: lane - (group && !mine ? 40 : 0), isHit: isHit) }
      if m.failure != nil { FailureCard(message: m, chat: chat, nav: nav).frame(maxWidth: 520, alignment: .leading) }
      if m.delivery == .notSent { NotSent(nav: nav, chat: chat, message: m) }
    }.frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
  }

  /// in a room: whose words these are, once for a run of them
  private var inRoom: some View {
    let who = chat.members.first { $0.name == m.name }
    return HStack(alignment: .bottom, spacing: 8) {
      Group { if row.last, let who { FaceView(who.face, size: 32, corner: Face.soft) } else { Color.clear } }.frame(width: 32, height: 32)
      VStack(alignment: .leading, spacing: 2) {
        if row.first, let n = m.name { Txt(n, .small.weight(.semibold), who.map { nameInk($0.face) } ?? T.text3).lineLimit(1).padding(.leading, 12) }
        content
      }
    }
  }
}
/// an oracle's colour, moved until its name can be read on the page
@MainActor func nameInk(_ f: Face) -> Color { let c = RGB(f.color); return Color(light: c.readable(on: RGB("#F4F5F7")), dark: c.readable(on: RGB("#15161A"))) }

private struct Bubble: View {
  let nav: Nav, chat: Chat, row: LaneRow, lane: CGFloat, isHit: Bool
  var body: some View {
    let m = row.message, mine = m.author == .me, c = chat.tint
    // tables and code get the whole lane; the rest stays easy to read
    let wide = !mine && (m.text.contains("```") || m.text.contains("|--") || m.text.contains("| --"))
    let shape = BubbleShape(mine: mine, first: row.first || !m.steps.isEmpty, last: row.last)
    // a ring with a gap: it shows on an orange or gold bubble too
    let lit = nav.scroller.flash == m.id || isHit
    Hover(m.id) { over in
      MarkdownView(m.text, style: mine ? T.markdown(on: c) : T.markdown(), find: nav.find ?? "").equatable().id(mine ? chat.face.color : "")
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(mine ? c.color : T.bubble, in: shape)
        .overlay { if mine, faint(c) { shape.stroke(T.strongLine) } }
        .overlay { if lit { BubbleShape(mine: mine, first: true, last: true).stroke(T.needs, lineWidth: 2).padding(-4) } }
        .opacity(m.delivery == .sending ? 0.65 : 1)
        .contextMenu { BubbleMenu(nav: nav, message: m) }
        .overlay(alignment: mine ? .bottomLeading : .bottomTrailing) { if over { BubbleActions(nav: nav, message: m).offset(x: mine ? -66 : 66) } }
        .frame(maxWidth: wide ? lane - 66 : min(720, lane * 0.8), alignment: mine ? .trailing : .leading)
        .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading).contentShape(Rectangle())
    }
    .accessibilityElement(children: .contain).accessibilityLabel(mine ? L("คุณ", "You") : m.name ?? Say.name(chat))
  }
  /// a colour that would melt into the page gets a line around it
  private func faint(_ c: RGB) -> Bool { c.contrast(RGB("#F4F5F7")) < 1.3 || c.contrast(RGB("#15161A")) < 1.3 }
}

/// 20 round; where it touches the bubble of the same sender, on the sender's side, 6
struct BubbleShape: Shape {
  let mine: Bool, first: Bool, last: Bool
  func path(in r: CGRect) -> Path {
    let big = min(20, r.height / 2), top = first ? big : 6, foot = last ? big : 6
    return UnevenRoundedRectangle(topLeadingRadius: mine ? big : top, bottomLeadingRadius: mine ? big : foot, bottomTrailingRadius: mine ? foot : big, topTrailingRadius: mine ? top : big, style: .continuous).path(in: r)
  }
}

struct BubbleMenu: View {
  let nav: Nav, message: Message
  var body: some View {
    Button { Mac.copy(message.text) } label: { Label(L("คัดลอก", "Copy"), systemImage: "doc.on.doc") }
    Button { nav.reply(to: message) } label: { Label(L("ตอบข้อความนี้", "Reply"), systemImage: "arrowshape.turn.up.left") }
    if !message.steps.isEmpty { Button { nav.openSteps.formSymmetricDifference([message.id]) } label: { Label(nav.openSteps.contains(message.id) ? L("ซ่อนขั้นตอน", "Hide the steps") : L("ดูขั้นตอน", "Show the steps"), systemImage: "list.bullet") } }
  }
}
/// beside the bubble while the pointer is over it: when it was, copy, answer. It takes no room, so nothing jumps
private struct BubbleActions: View {
  let nav: Nav, message: Message
  @State private var copied = false
  var body: some View {
    VStack(spacing: 0) {
      if let at = message.at { Txt(at.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute()), .headerSub, T.text3).monospacedDigit().fixedSize() }
      HStack(spacing: 2) {
        IconButton(symbol: copied ? "checkmark" : "doc.on.doc", words: L("คัดลอก", "Copy"), size: 26) { Mac.copy(message.text); copied = true }
        IconButton(symbol: "arrowshape.turn.up.left", words: L("ตอบข้อความนี้", "Reply"), size: 26) { nav.reply(to: message) }
      }
    }.frame(width: 60)
  }
}

private struct NewLine: View {
  var body: some View {
    let c = Color(light: "#2459CC", dark: "#86ABFF")
    HStack(spacing: 10) { Rectangle().fill(c.opacity(0.5)).frame(height: 1); Txt(L("ข้อความใหม่", "New messages"), .small.weight(.bold), c).fixedSize(); Rectangle().fill(c.opacity(0.5)).frame(height: 1) }.frame(minHeight: 24)
  }
}
private struct NotSent: View {
  let nav: Nav, chat: Chat, message: Message
  var body: some View {
    HStack(spacing: 6) {
      Image(systemName: "exclamationmark.circle.fill").font(.system(size: 12)).foregroundStyle(T.dangerText)
      Txt(L("ยังไม่ได้ส่ง", "Not sent"), .small, T.dangerText)
      Button(L("ส่งอีกครั้ง", "Send again")) { nav.store.sendAgain(message, in: chat.id) }.buttonStyle(SoftButton(height: 24))
      Button(L("ลบ", "Remove")) { nav.store.forget(message, in: chat.id) }.buttonStyle(SoftButton(kind: .plain, height: 24))
    }.padding(.top, 2)
  }
}
