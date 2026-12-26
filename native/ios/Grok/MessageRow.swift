import OracleCore
import OracleKit
import SwiftUI

/// one finished message with everything that belongs to it. An answer stands on the page as wide as the page; your own
/// words are a round bubble at the right.
struct MessageRow: View {
  let row: LaneRow, chat: Chat, nav: Nav, find: String, isHit: Bool, isLast: Bool
  @State private var selects = false
  /// on its way for longer than a moment. Most messages arrive at once, and a word that only flashes up is noise
  @State private var isSlow = false
  private var m: Message { row.message }
  private var lit: Bool { isHit || nav.scroller.flash == m.id }
  var body: some View {
    VStack(spacing: 0) {
      if row.isNew { NewLine().padding(.top, 32) }
      if let at = row.stamp { Txt(Say.day(at), .small, T.text2).monospacedDigit().frame(maxWidth: .infinity).padding(.top, row.isNew ? 12 : 32) }
      switch m.author {
      case .note: Txt(Say.note(m), .small, T.text2).multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.top, 24)
      case .me: mine.padding(.top, row.first ? 32 : 8)
      case .oracle: answer.padding(.top, row.first ? 24 : 16)
      }
    }.lane()
    .sheet(isPresented: $selects) { SelectSheet(text: Markdown.blocks(m.text).map(\.words).joined(separator: "\n\n")) { selects = false } }
  }

  private var mine: some View {
    VStack(alignment: .trailing, spacing: 8) {
      if !m.files.isEmpty { MessageFiles(files: m.files, right: true) }
      if !m.text.isEmpty {
        MarkdownView(m.text, style: T.markdown, find: find).equatable()
          .padding(.horizontal, 18).padding(.vertical, 12).background(T.bubble, in: .rect(cornerRadius: 22, style: .continuous))
          .overlay { if lit { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(T.strongLine, lineWidth: 2) } }
          .opacity(isSlow ? 0.6 : 1).contentShape(.contextMenuPreview, .rect(cornerRadius: 22)).contextMenu { menu }
      }
      if isSlow { Txt(L("กำลังส่ง", "Sending"), .small, T.text2) }
      if m.delivery == .notSent { NotSent(message: m, chat: chat, nav: nav) }
    }
    .frame(maxWidth: 560, alignment: .trailing).padding(.leading, 44).frame(maxWidth: .infinity, alignment: .trailing).modifier(ComesUp(m.delivery == .sending))
    .task(id: m.delivery) {
      isSlow = false
      if m.delivery == .sending { try? await Task.sleep(for: .seconds(0.7)); isSlow = !Task.isCancelled }
    }
    .accessibilityElement(children: .contain).accessibilityLabel(L("คุณ", "You"))
  }

  private var answer: some View {
    VStack(alignment: .leading, spacing: 0) {
      if chat.kind == .group, row.first, let n = m.name { Speaker(name: n, chat: chat).padding(.bottom, 8) }
      if !m.steps.isEmpty || !m.plan.isEmpty { StepsView(id: m.id, words: Say.folded(m), failed: Say.failedSteps(m), steps: m.steps, plan: m.plan, nav: nav) }
      VStack(alignment: .leading, spacing: 16) {
        if !m.files.isEmpty { MessageFiles(files: m.files, right: false) }
        if !m.text.isEmpty { MarkdownView(m.text, style: T.markdown, find: find).equatable().frame(maxWidth: .infinity, alignment: .leading) }
      }
      // lifted by a long press or found by a search it needs a margin; a tap beside it still belongs to its neighbours, and
      // its ground lies under them: with large words the line above reaches into it
      .padding(12).background(lit ? T.ink(0.06) : .clear, in: .rect(cornerRadius: 16, style: .continuous)).background(T.page, in: .rect(cornerRadius: 16, style: .continuous))
      .contentShape(.contextMenuPreview, .rect(cornerRadius: 16)).contentShape(.interaction, Rectangle().inset(by: 12)).contextMenu { if !m.text.isEmpty { menu } }.padding(-12).zIndex(-1)
      if m.failure != nil { FailureCard(message: m, chat: chat, nav: nav).padding(.top, 4) }
      if isLast, m.failure == nil, !m.text.isEmpty { AnswerKeys(message: m, chat: chat, nav: nav) }
    }.frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .contain).accessibilityLabel(m.name ?? chat.who(nav.store))
  }

  @ViewBuilder private var menu: some View {
    Button(L("คัดลอก", "Copy"), systemImage: "doc.on.doc") { Clip.copy(m.text) }
    Button(L("ตอบกลับข้อความนี้", "Reply to this"), systemImage: "arrowshape.turn.up.left") { nav.reply(to: m); nav.focus.call() }
    Button(L("เลือกข้อความ", "Select text"), systemImage: "selection.pin.in.out") { selects = true }
    if let q = question { Button(m.author == .me ? L("ส่งอีกครั้ง", "Send again") : L("ถามใหม่", "Ask again"), systemImage: "arrow.clockwise") { nav.store.say(q, to: chat.id); nav.scroller.jump() } }
    if m.author == .oracle { Button(L("ยังไม่ได้อ่าน", "Mark as unread"), systemImage: "envelope.badge") { nav.store.markUnread(chat.id) } }
  }
  /// what this answers: the last thing you said before it
  private var question: String? {
    if m.author == .me { return m.delivery == .sent ? m.text : nil }
    let all = nav.store.conversation(chat.id).messages
    return all.firstIndex { $0.id == m.id }.flatMap { i in all[..<i].last { $0.author == .me && !$0.text.isEmpty }?.text }
  }
}

/// what you sent just now rises from the text field. It has its place at once; only the eye is led there
private struct ComesUp: ViewModifier {
  @State private var isHere: Bool
  init(_ isNew: Bool) { _isHere = State(initialValue: !isNew || Motion.isLess) }
  func body(content: Content) -> some View { content.opacity(isHere ? 1 : 0.25).offset(y: isHere ? 0 : 24).onAppear { withAnimation(.easeOut(duration: 0.22)) { isHere = true } } }
}

/// under the newest answer, quiet: copy, reply, ask once more. Older answers have the same on a long press
private struct AnswerKeys: View {
  let message: Message, chat: Chat, nav: Nav
  @State private var copied = false
  var body: some View {
    HStack(spacing: 4) {
      IconKey(copied ? "checkmark" : "doc.on.doc", copied ? L("คัดลอกแล้ว", "Copied") : L("คัดลอกคำตอบ", "Copy the answer"), size: 16) {
        Clip.copy(message.text)
        copied = true
        Task { try? await Task.sleep(for: .seconds(1.4)); copied = false }
      }
      IconKey("arrowshape.turn.up.left", L("ตอบกลับข้อความนี้", "Reply to this"), size: 16) { nav.reply(to: message); nav.focus.call() }
      IconKey("arrow.clockwise", L("ถามใหม่", "Ask again"), size: 16) { nav.store.retry(chat.id); nav.scroller.jump() }
    }
    // the first sign stands in line with the words, its target reaches to the left of them
    .padding(.leading, -13).padding(.top, 8)
  }
}

/// a message that did not arrive. Nothing is sent a second time by itself
private struct NotSent: View {
  let message: Message, chat: Chat, nav: Nav
  var body: some View {
    Keys(alignment: .trailing) {
      HStack(spacing: 6) { Sign("exclamationmark.circle.fill", 14, T.danger); Txt(L("ยังไม่ได้ส่ง", "Not sent"), .preview, T.danger) }.accessibilityElement(children: .combine)
      Button(L("ส่งอีกครั้ง", "Send again")) { nav.store.sendAgain(message, in: chat.id) }.buttonStyle(Capsuled())
      Button(L("ลบ", "Remove")) { nav.store.forget(message, in: chat.id) }.buttonStyle(Capsuled(kind: .bare)).padding(.trailing, -16)
    }
  }
}

/// in a group: whose words follow
struct Speaker: View {
  let name: String, chat: Chat
  static func face(_ name: String, _ chat: Chat) -> Face { chat.members.first { $0.name == name }?.face ?? Face(emoji: String(name.prefix(1)), color: "#777777") }
  var body: some View {
    let f = Self.face(name, chat)
    HStack(spacing: 10) { FaceView(f, size: 28); Txt(name, .preview.weight(.semibold), T.ink(of: f)) }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
  }
}

private struct NewLine: View {
  var body: some View { HStack(spacing: 12) { line; Txt(L("ใหม่", "New"), .section, T.text).fixedSize(); line }.accessibilityElement(children: .combine) }
  private var line: some View { Rectangle().fill(T.text2).frame(height: 1) }
}

extension Block {
  /// as one would write it down: the words without their marks, and the code and tables too
  @MainActor fileprivate var words: String {
    func said(_ s: String) -> String { String(Markdown.inline(s).characters) }
    switch self {
    case .heading(_, let s), .text(let s): return said(s)
    case .code(let s, _): return s
    case .list(let items): return items.map { i in "\(i.marker) " + i.blocks.map(\.words).joined(separator: "\n") }.joined(separator: "\n")
    case .table(let head, _, let rows): return ([head] + rows).map { $0.map(said).joined(separator: "\t") }.joined(separator: "\n")
    case .quote(let inner): return inner.map(\.words).joined(separator: "\n\n")
    case .rule: return ""
    }
  }
}

/// the words of a message, to pick some of them
private struct SelectSheet: View {
  let text: String, close: () -> Void
  var body: some View { Sheeted(L("เลือกข้อความ", "Select text"), close: close) { SelectText(text, size: 18) }.environment(\.ground, T.sheet).presentationDetents([.medium, .large]) }
}
