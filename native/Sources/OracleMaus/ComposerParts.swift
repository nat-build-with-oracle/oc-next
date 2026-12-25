import OracleCore
import OracleKit
import SwiftUI

/// messages that have not gone out: they wait behind the text field until the oracle is free
struct WaitingTray: View {
  let nav: Nav, c: Conversation
  @State private var all = false
  var body: some View {
    let n = c.queue.count, shown = all || n <= 3 ? c.queue[...] : c.queue.prefix(3)
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 6) {
        Image(systemName: "clock").font(.system(size: 11, weight: .medium)).foregroundStyle(T.text2).accessibilityHidden(true)
        Txt(L("ยังไม่ได้ส่ง \(n) ข้อความ ส่งเองเมื่อว่าง", n == 1 ? "1 message not sent yet, goes out by itself" : "\(n) messages not sent yet, they go out by themselves"), .small, T.text2).lineLimit(1)
        Spacer(minLength: 4)
        if n > 3 { DetailsMore(all ? L("ย่อ", "Show less") : L("ดูทั้ง \(n)", "Show all \(n)")) { all.toggle() } }
      }.padding(.horizontal, 14).frame(minHeight: 30)
      ForEach(Array(shown.enumerated()), id: \.element.id) { i, q in line(q).background(T.ink(i % 2 == 0 ? 0.03 : 0)) }
    }
    .padding(.bottom, 14)
    .background(T.card).clipShape(UnevenRoundedRectangle(topLeadingRadius: 16, topTrailingRadius: 16, style: .continuous))
    .overlay(UnevenRoundedRectangle(topLeadingRadius: 16, topTrailingRadius: 16, style: .continuous).strokeBorder(T.ink(0.1), lineWidth: 0.5))
  }
  private func line(_ q: Queued) -> some View {
    HStack(spacing: 2) {
      Txt(q.text.isEmpty ? q.files.map(\.name).joined(separator: ", ") : Transcript.oneLine(Transcript.plain(q.text)), .body, T.text).lineLimit(1)
      if !q.files.isEmpty { Image(systemName: "paperclip").font(.system(size: 11)).foregroundStyle(T.text2).padding(.leading, 4) }
      Spacer(minLength: 6)
      RoundButton(symbol: "pencil", words: L("แก้ เอากลับมาในช่องพิมพ์", "Edit: back into the text field"), size: 28) { edit(q) }
      RoundButton(symbol: "xmark", words: L("ไม่ส่งข้อความนี้", "Do not send this"), size: 28) { nav.store.unqueue(q, in: c.id) }
    }.padding(.leading, 14).padding(.trailing, 6).frame(minHeight: 34)
  }
  /// back into the text field, before what is already there
  private func edit(_ q: Queued) {
    if q.id == c.queue.last?.id { nav.store.takeBack(c.id) } else {
      nav.store.unqueue(q, in: c.id)
      c.draft = q.text + (c.draft.isEmpty ? "" : "\n" + c.draft)
      c.files = q.files + c.files
    }
    nav.focus.take()
  }
}

struct ComposerQuote: View {
  let q: Quote, close: () -> Void
  var body: some View {
    HStack(alignment: .top, spacing: 8) {
      Image(systemName: "arrowshape.turn.up.left.fill").font(.system(size: 11)).foregroundStyle(T.text2).padding(.top, 5)
      VStack(alignment: .leading, spacing: 0) { Txt(L("ตอบ \(q.name)", "Reply to \(q.name)"), .time, T.text); Txt(q.text, .preview, T.text2).lineLimit(2) }
      Spacer(minLength: 4)
      RoundButton(symbol: "xmark", words: L("ไม่ตอบข้อความนี้ Esc", "Do not quote this Esc"), size: 24, action: close)
    }.padding(.leading, 12).padding(.trailing, 6).padding(.vertical, 7).background(T.ink(0.05), in: .rect(cornerRadius: 12, style: .continuous))
  }
}

struct ComposerFiles: View {
  let c: Conversation
  var body: some View {
    // at most ten, so they wrap instead of scrolling
    FlowRow(spacing: 8) { ForEach(c.files) { item($0) } }.padding(.top, 2).padding(.horizontal, 2)
  }
  private func item(_ f: Attachment) -> some View {
    let loading = f.path.isEmpty
    return HStack(spacing: 8) {
      if f.isImage, f.local != nil { Picture(f, width: 40, height: 40, radius: 8) } else { Image(systemName: FileChip.symbol(f)).font(.system(size: 15)).foregroundStyle(T.text2).frame(width: 26, height: 40) }
      VStack(alignment: .leading, spacing: 0) {
        Txt(f.name, .small.weight(.medium), T.text).lineLimit(1).truncationMode(.middle)
        Txt(loading ? L("กำลังอัปโหลด", "Uploading") : L("พร้อมส่ง", "Ready"), .tiny, T.text2)
      }.frame(maxWidth: 130, alignment: .leading)
      if loading { SpinArc(T.text2, width: 1.5).frame(width: 12, height: 12) }
      RoundButton(symbol: "xmark", words: L("เอาออก \(f.name)", "Remove \(f.name)"), size: 24) { c.files.removeAll { $0.id == f.id } }
    }.padding(.leading, 6).padding(.trailing, 4).padding(.vertical, 5).background(T.ink(0.05), in: .rect(cornerRadius: 12, style: .continuous)).fixedSize()
  }
}

/// one after another, and onto the next line when there is no room
struct FlowRow: Layout {
  var spacing: CGFloat = 8
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let w = proposal.width ?? .infinity, p = places(w, subviews)
    return CGSize(width: w.isFinite ? w : p.map(\.maxX).max() ?? 0, height: p.map(\.maxY).max() ?? 0)
  }
  func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) { for (s, r) in zip(subviews, places(b.width, subviews)) { s.place(at: CGPoint(x: b.minX + r.minX, y: b.minY + r.minY), proposal: .unspecified) } }
  private func places(_ w: CGFloat, _ subviews: Subviews) -> [CGRect] {
    var at = CGPoint.zero, row: CGFloat = 0
    return subviews.map { s in
      let z = s.sizeThatFits(.unspecified)
      if at.x > 0, at.x + z.width > w { at = CGPoint(x: 0, y: at.y + row + spacing); row = 0 }
      defer { at.x += z.width + spacing; row = max(row, z.height) }
      return CGRect(origin: at, size: z)
    }
  }
}

/// names for "@": ↑ ↓ choose, Return takes
struct MentionList: View {
  let nav: Nav
  var body: some View {
    let names = nav.mentions, now = min(nav.mentionIndex, names.count - 1), first = max(0, min(now - 3, names.count - 7))
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(names.enumerated().dropFirst(first).prefix(7)), id: \.element.id) { i, m in
        Hover { over in
          Button { nav.focus.complete(m.name) } label: {
            HStack(spacing: 9) { FaceView(m.face, size: 22); Txt(m.name, .name, T.text).lineLimit(1); Spacer(minLength: 8); if i == now { Keycap("↩") } }.padding(.horizontal, 8).frame(minHeight: 34)
          }.buttonStyle(RowStyle(on: i == now, over: over, radius: 8))
        }
      }
    }.padding(5).frame(width: 260).sheetCard(14).shadow(color: Floating.shadow, radius: 10, y: 4).padding(.leading, 12)
  }
}
