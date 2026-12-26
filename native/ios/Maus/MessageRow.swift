import OracleCore
import OracleKit
import SwiftUI

/// what a message needs to know of its chat. Small, so a busy chat does not draw every bubble again.
struct LaneChat: Equatable {
  var id: ChatID, face: Face, isGroup: Bool, members: [Member]
  init(_ c: Chat) { id = c.id; face = c.face; isGroup = c.kind == .group; members = c.members }
}

/// one message with everything that belongs to it: its time, what was done for it, its files, and what one can do with it
struct MessageRow: View, @MainActor Equatable {
  let nav: Nav, row: LaneRow, chat: LaneChat, width: CGFloat, find: String, isHit: Bool, select: (Message) -> Void
  static func == (a: Self, b: Self) -> Bool { a.row == b.row && a.chat == b.chat && a.width == b.width && a.find == b.find && a.isHit == b.isHit }
  private var m: Message { row.message }
  private var lit: Bool { nav.scroller.flash == m.id }
  var body: some View {
    VStack(spacing: 0) {
      if let s = row.stamp { Txt(Say.day(s), .small, T.text2).padding(.top, 20).padding(.bottom, 4).accessibilityAddTraits(.isHeader) }
      if row.isNew { NewLine().padding(.top, 16) }
      Group {
        switch m.author {
        case .note: Txt(Say.note(m), .small, T.text2).multilineTextAlignment(.center).whole().padding(.horizontal, 14).padding(.vertical, 6).background(T.ink(0.05), in: .rect(cornerRadius: T.small, style: .continuous)).frame(maxWidth: .infinity)
        case .me: mine
        case .oracle: theirs
        }
      }.padding(.top, row.first ? 16 : 4)
    }
  }

  private var mine: some View {
    let (quote, rest) = SaidBefore.split(m.text)
    return VStack(alignment: .trailing, spacing: 6) {
      if !m.files.isEmpty { SentFiles(files: m.files, mine: true, width: width) }
      if !m.text.isEmpty {
        HStack(alignment: .bottom, spacing: 8) {
          if m.delivery == .sending { Image(systemName: "clock").font(.system(size: 12)).foregroundStyle(T.text2).padding(.bottom, 12).accessibilityLabel(L("กำลังส่ง", "Sending")) }
          Bubble(ground: chat.isGroup ? T.ink(0.09) : Tint.of(chat.face).bubble, mine: true, first: row.first, last: row.last, lit: lit, ring: isHit) {
            VStack(alignment: .leading, spacing: 8) {
              if let quote { SaidBefore(nav: nav, text: quote) }
              if !rest.isEmpty { MarkdownView(rest, style: T.markdown, find: find).equatable() }
            }
          }.messageMenu(nav, m, chat.id, select)
        }.frame(maxWidth: min(560, width * 0.84), alignment: .trailing)
      }
      if m.delivery == .notSent { NotSent(nav: nav, chat: chat.id, m: m) }
    }.frame(maxWidth: .infinity, alignment: .trailing).accessibilityElement(children: .contain).accessibilityLabel(L("คุณ", "You"))
  }

  private var theirs: some View {
    let who = chat.isGroup ? chat.members.first { $0.name == m.name } : nil, face = who?.face ?? chat.face
    return VStack(alignment: .leading, spacing: 8) {
      if chat.isGroup, row.first {
        HStack(spacing: 8) { FaceView(face, size: 26); Txt(m.name ?? "", .label.weight(.semibold), Tint.of(face).name).lineLimit(1) }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
      }
      if !m.steps.isEmpty || !m.plan.isEmpty { WorkFold(nav: nav, id: m.id, steps: m.steps, plan: m.plan, words: Say.folded(m), failed: Say.failedSteps(m)) }
      if !m.files.isEmpty { SentFiles(files: m.files, mine: false, width: width) }
      if !m.text.isEmpty {
        Bubble(ground: T.card, mine: false, first: row.first && m.steps.isEmpty, last: row.last, lit: lit, ring: isHit) { MarkdownView(m.text, style: T.markdown, find: find).equatable() }
          .messageMenu(nav, m, chat.id, select).frame(maxWidth: min(width, 640), alignment: .leading)
      }
      // a failure with talk after it is history: one line, nothing to press
      if let f = m.failure.map({ Say.failure($0, "") }), !row.last || m.id != nav.conversation?.messages.last?.id {
        HStack(spacing: 6) { Image(systemName: f.symbol).font(.system(size: 12)).foregroundStyle(T.danger); Txt(f.title, .small, T.text2) }.accessibilityElement(children: .combine)
      }
    }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .contain).accessibilityLabel(m.name ?? nav.current.map(nav.speaker) ?? "")
  }
}

/// the soft shape around words. Inside a run the corners on the sender's side get tight, so a run reads as one.
struct Bubble<Content: View>: View {
  let ground: Color, mine: Bool, first: Bool, last: Bool
  var lit = false, ring = false
  @ViewBuilder let content: Content
  var body: some View {
    let r = T.corner, t: CGFloat = 7
    let shape = UnevenRoundedRectangle(topLeadingRadius: mine || first ? r : t, bottomLeadingRadius: mine || last ? r : t, bottomTrailingRadius: !mine || last ? r : t, topTrailingRadius: !mine || first ? r : t, style: .continuous)
    content.padding(.horizontal, 14).padding(.vertical, 9).frame(minWidth: 40)
      .background { shape.fill(ground); if lit { shape.fill(T.accent.opacity(0.16)) } }
      .overlay { if ring { shape.strokeBorder(T.accentText, lineWidth: 2).allowsHitTesting(false) } }
      .contentShape(shape).contentShape(.contextMenuPreview, shape)
  }
}

private struct NewLine: View {
  var body: some View {
    HStack(spacing: 12) { line; Txt(L("ข้อความใหม่", "New messages"), .small.weight(.medium), T.accentText).fixedSize(); line }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
  }
  private var line: some View { Capsule().fill(T.accentText.opacity(0.35)).frame(height: 1) }
}

extension View {
  /// what a message does when it is held down
  fileprivate func messageMenu(_ nav: Nav, _ m: Message, _ chat: ChatID, _ select: @escaping (Message) -> Void) -> some View {
    contextMenu {
      Group {
        Section(m.at.map(Say.day) ?? "") {
          Button(L("ตอบข้อความนี้", "Reply"), systemImage: "arrowshape.turn.up.left") { nav.reply(to: m); nav.focus.call() }
          Button(L("คัดลอก", "Copy"), systemImage: "doc.on.doc") { Clip.copy(m.words) }
          if m.author == .oracle { Button(L("คัดลอกเป็น Markdown", "Copy as Markdown"), systemImage: "text.quote") { Clip.copy(m.text) } }
          Button(L("เลือกข้อความ", "Select text"), systemImage: "selection.pin.in.out") { select(m) }
        }
        if let q = question(nav, m) {
          Button(L("ถามอีกครั้ง", "Ask again"), systemImage: "arrow.clockwise") { nav.store.say(q, to: chat); nav.scroller.jump(); Touch.sent() }
        }
      }.tint(T.text)
    }
  }
  /// the words this message asked, or was the answer to
  private func question(_ nav: Nav, _ m: Message) -> String? {
    if m.author == .me { return m.text.isEmpty || m.delivery != .sent ? nil : m.text }
    guard let all = nav.conversation?.messages, let i = all.firstIndex(where: { $0.id == m.id }) else { return nil }
    return all[..<i].last { $0.author == .me && !$0.text.isEmpty }?.text
  }
}
