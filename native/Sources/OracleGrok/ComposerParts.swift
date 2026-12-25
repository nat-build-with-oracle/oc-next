import OracleCore
import OracleKit
import SwiftUI

/// tells a screen reader what the text field is for: the kit's name stays on the SwiftUI side and does not reach the
/// AppKit text view. Put it behind the field.
struct FieldName: NSViewRepresentable {
  let name: String
  func makeNSView(context: Context) -> NSView { NSView() }
  func updateNSView(_ v: NSView, context: Context) {
    Task { @MainActor [name, weak v] in
      guard let v, let root = v.window?.contentView else { return }
      let here = v.convert(v.bounds, to: nil)
      @MainActor func find(_ x: NSView) -> NSTextView? {
        if let t = x as? NSTextView, !t.isFieldEditor, t.convert(t.bounds, to: nil).intersects(here) { return t }
        for s in x.subviews { if let t = find(s) { return t } }
        return nil
      }
      find(root)?.setAccessibilityLabel(name)
    }
  }
}

/// one line above the text field, with one thing to do about it
struct ComposerNote<A: View>: View {
  let symbol: String, color: Color, words: String
  @ViewBuilder let action: () -> A
  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: symbol).font(.system(size: 13)).foregroundStyle(color)
      Txt(words, .row, T.text).lineLimit(2).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
      Spacer(minLength: 4)
      action()
    }.padding(.leading, 12).padding(.trailing, 6).padding(.vertical, 4).frame(minHeight: 34).background(T.ink(0.06), in: .rect(cornerRadius: 10, style: .continuous))
  }
}

/// messages that wait until the oracle is free. Not sent yet: they can still be changed or taken out.
struct ComposerQueue: View {
  let nav: Nav, c: Conversation, chat: Chat
  @State private var all = false
  var body: some View {
    let shown = all || c.queue.count <= 4 ? c.queue : Array(c.queue.prefix(3))
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 6) {
        Image(systemName: "clock").font(.system(size: 11)).foregroundStyle(T.text2)
        Txt(why, .small, T.text2).lineLimit(1)
        Spacer(minLength: 4)
        if c.queue.count > 4 { Button(all ? L("ย่อ", "Show less") : L("ดูทั้ง \(c.queue.count)", "Show all \(c.queue.count)")) { all.toggle() }.buttonStyle(Capsuled(kind: .plain, height: 24)) }
      }.padding(.leading, 12).padding(.trailing, 6).frame(minHeight: 28)
      ForEach(Array(shown.enumerated()), id: \.element.id) { i, q in
        HStack(spacing: 8) {
          Txt("\(i + 1)", .small, T.text2).monospacedDigit().frame(width: 14)
          if !q.files.isEmpty { Image(systemName: "paperclip").font(.system(size: 11)).foregroundStyle(T.text2) }
          Txt(q.text.isEmpty ? q.files.map(\.name).joined(separator: ", ") : Transcript.oneLine(Transcript.plain(q.text)), .row, T.text).lineLimit(1)
          Spacer(minLength: 4)
          IconButton(symbol: "pencil", words: i == c.queue.count - 1 ? L("เอากลับมาแก้ ↑", "Take back and edit ↑") : L("เอากลับมาแก้", "Take back and edit"), size: 24) { edit(q) }
          IconButton(symbol: "xmark", words: L("ไม่ส่งแล้ว", "Do not send"), size: 24) { nav.store.unqueue(q, in: c.id) }
        }.padding(.leading, 11).padding(.trailing, 6).frame(minHeight: 32).background(i % 2 == 0 ? T.ink(0.035) : .clear, in: .rect(cornerRadius: 6))
      }
    }.padding(4).raisedCard(12)
  }
  private var why: String {
    if case .offline = nav.store.connection { return L("ยังไม่ได้ส่ง จะส่งเมื่อต่อติด", "Not sent yet. Goes out when connected") }
    return L("ยังไม่ได้ส่ง จะส่งเมื่อ \(chat.kind == .group ? "กลุ่ม" : chat.name) ว่าง", "Not sent yet. Goes out when \(chat.kind == .group ? "the group" : chat.name) is free")
  }
  /// back into the text field, before what already stands there
  private func edit(_ q: Queued) {
    if q.id == c.queue.last?.id { nav.store.takeBack(c.id) } else {
      nav.store.unqueue(q, in: c.id)
      c.draft = q.text + (c.draft.isEmpty ? "" : "\n" + c.draft)
      c.files = q.files + c.files
    }
    nav.focus.take()
  }
}

/// the message one answers
struct ComposerQuote: View {
  let quote: Quote, close: () -> Void
  var body: some View {
    HStack(alignment: .top, spacing: 10) {
      Image(systemName: "arrowshape.turn.up.left").font(.system(size: 13)).foregroundStyle(T.text2).padding(.top, 3)
      VStack(alignment: .leading, spacing: 1) {
        Txt(L("ตอบ \(quote.name)", "Reply to \(quote.name)"), .section, T.text)
        Txt(quote.text, .small, T.text2).lineLimit(2).fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: 4)
      IconButton(symbol: "xmark", words: L("ไม่ตอบข้อความนี้ Esc", "Do not quote Esc"), size: 24, action: close)
    }.padding(.leading, 12).padding(.trailing, 6).padding(.vertical, 7).background(T.ink(0.06), in: .rect(cornerRadius: 12, style: .continuous))
  }
}

/// pictures and files that go with the next message
struct ComposerFiles: View {
  let c: Conversation
  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: 8) {
        ForEach(c.files) { f in
          let loads = f.path.isEmpty
          Group {
            if f.isImage, f.local != nil { Picture(f, width: 64, height: 64, radius: 10) }
            else { FileChip(file: f).frame(height: 64).background(T.ink(0.07), in: .rect(cornerRadius: 10, style: .continuous)) }
          }
          .opacity(loads ? 0.45 : 1).overlay { if loads { SpinArc(T.text).frame(width: 18, height: 18) } }
          .padding(.top, 7).padding(.trailing, 7)
          .overlay(alignment: .topTrailing) {
            Button { c.files.removeAll { $0.id == f.id } } label: {
              Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(T.onBadge).frame(width: 18, height: 18).background(T.badge, in: .circle).overlay(Circle().strokeBorder(T.composer, lineWidth: 2).padding(-2)).frame(width: 24, height: 24).contentShape(Circle())
            }.buttonStyle(.plain).hand().help(L("เอา \(f.name) ออก", "Remove \(f.name)")).accessibilityLabel(L("เอา \(f.name) ออก", "Remove \(f.name)")).offset(x: 3, y: -3)
          }
          .help(loads ? L("กำลังอัปโหลด \(f.name)", "Uploading \(f.name)") : f.name)
        }
      }.padding(.top, 3).padding(.trailing, 4)
    }.scrollBounceBehavior(.basedOnSize, axes: .horizontal).fixedSize(horizontal: false, vertical: true)
  }
}

/// "@" in a group: whom to ask
struct MentionList: View {
  let nav: Nav
  var body: some View {
    let all = nav.mentions
    VStack(spacing: 2) {
      ForEach(Array(all.prefix(8).enumerated()), id: \.element.id) { i, m in
        MentionRow(member: m, on: i == min(nav.mentionIndex, all.count - 1)) { nav.focus.complete(m.name) }
      }
    }.padding(6).frame(width: 240).raisedCard(17).floating()
  }
}
private struct MentionRow: View {
  let member: Member, on: Bool, take: () -> Void
  @State private var over = false
  var body: some View {
    Button(action: take) {
      HStack(spacing: 9) { FaceView(member.face, size: 24); Txt(member.name, .preview, T.text).lineLimit(1); Spacer(minLength: 0) }
        .padding(.horizontal, 8).frame(minHeight: 36).background(on ? T.selected : over ? T.hover : .clear, in: .rect(cornerRadius: 11, style: .continuous)).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().onHover { over = $0 }
  }
}
