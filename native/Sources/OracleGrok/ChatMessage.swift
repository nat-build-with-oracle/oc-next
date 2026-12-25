import OracleCore
import OracleKit
import SwiftUI

/// gives its child at most this width, and is itself only as wide as the child needs
struct Upto: Layout {
  let width: CGFloat
  func sizeThatFits(proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { subviews.first?.sizeThatFits(ProposedViewSize(width: min(p.width ?? width, width), height: p.height)) ?? .zero }
  func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) { subviews.first?.place(at: b.origin, proposal: ProposedViewSize(width: b.width, height: b.height)) }
}

/// one finished message with everything that belongs to it: time and "new" lines, who, steps, words, files, trouble
struct ChatMessage: View {
  let row: LaneRow, chat: Chat, nav: Nav, find: String, isHit: Bool
  private var m: Message { row.message }
  private var mine: Bool { m.author == .me }
  var body: some View {
    VStack(spacing: 0) {
      if row.isNew { NewLine().padding(.top, 18).padding(.bottom, row.stamp == nil ? 0 : -6) }
      if let at = row.stamp { Txt(Say.day(at), .small, T.text2).monospacedDigit().padding(.top, 18).padding(.bottom, row.first ? 0 : 12) }
      Hover(m.id) { over in
        content(over).frame(maxWidth: .infinity, alignment: mine ? .trailing : m.author == .note ? .center : .leading).padding(.top, row.first ? 16 : 4).contentShape(Rectangle())
          .accessibilityElement(children: .contain).accessibilityLabel(mine ? L("คุณ", "You") : m.name ?? Say.name(chat))
      }
    }.lane()
  }

  @ViewBuilder private func content(_ over: Bool) -> some View {
    switch m.author {
    case .note: Txt(Say.note(m), .small, T.text2).multilineTextAlignment(.center).padding(.horizontal, 12).padding(.vertical, 4).background(T.ink(0.06), in: .rect(cornerRadius: 12, style: .continuous))
    case .me: VStack(alignment: .trailing, spacing: 6) { bubble(over); if m.delivery != .sent { BubbleTrouble(message: m, chat: chat, nav: nav) } }.padding(.leading, 48)
    case .oracle:
      HStack(alignment: .top, spacing: 8) {
        if chat.kind == .group { Speaker(name: m.name, chat: chat, shows: row.first) }
        VStack(alignment: .leading, spacing: 6) {
          if row.first, chat.kind == .group, let n = m.name { Txt(n, .section, T.ink(of: Speaker.face(n, chat))).padding(.leading, 4) }
          if !m.steps.isEmpty || !m.plan.isEmpty { StepsFold(id: m.id, title: Say.folded(m), failed: Say.failedSteps(m), steps: m.steps, plan: m.plan, nav: nav) }
          bubble(over)
          if m.failure != nil { FailureCard(message: m, chat: chat, nav: nav).frame(maxWidth: 560, alignment: .leading) }
        }
      }
    }
  }

  @ViewBuilder private func bubble(_ over: Bool) -> some View {
    if !m.text.isEmpty || !m.files.isEmpty {
      Bubble(text: m.text, files: m.files, own: mine, find: find)
        .overlay { if isHit || nav.scroller.flash == m.id { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(T.accent, lineWidth: 2) } }
        .overlay(alignment: .topTrailing) { if over { BubbleTools(message: m, nav: nav).offset(x: mine ? -8 : 8, y: -14) } }
        .opacity(m.delivery == .sending ? 0.7 : 1)
        .contextMenu {
          Button { nav.reply(to: m) } label: { Label(L("ตอบกลับ", "Reply"), systemImage: "arrowshape.turn.up.left") }
          Button { Mac.copy(m.text) } label: { Label(L("คัดลอก", "Copy"), systemImage: "doc.on.doc") }
          Button { nav.store.markUnread(chat.id) } label: { Label(L("ยังไม่ได้อ่าน", "Mark as unread"), systemImage: "envelope.badge") }
        }
    }
  }
}

/// in a group: whose words follow
struct Speaker: View {
  let name: String?, chat: Chat, shows: Bool
  static func face(_ name: String?, _ chat: Chat) -> Face { chat.members.first { $0.name == name }?.face ?? Face(emoji: String((name ?? "?").prefix(1)), color: "#777777") }
  var body: some View { if shows { FaceView(Self.face(name, chat), size: 26).padding(.top, 1) } else { Color.clear.frame(width: 26, height: 1) } }
}

struct NewLine: View {
  var body: some View {
    HStack(spacing: 10) { line; Txt(L("ข้อความใหม่", "New"), .section, T.accent).fixedSize(); line }.accessibilityElement(children: .combine)
  }
  private var line: some View { Rectangle().fill(T.accent).frame(height: 1) }
}
