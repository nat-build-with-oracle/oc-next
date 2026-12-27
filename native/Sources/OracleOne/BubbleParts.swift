import OracleCore
import OracleKit
import SwiftUI

/// copy and answer, beside the bubble: they cover nothing and move nothing when they come
struct BubbleActions: View {
  let nav: Nav, m: Message, at: Date?
  @State private var copied = false
  var body: some View {
    HStack(spacing: 0) {
      if let at { Text(Say.time(at)).font(Role.small.font).monospacedDigit().foregroundStyle(T.text3).fixedSize().padding(.horizontal, 4) }
      RoundButton(symbol: copied ? "checkmark" : "doc.on.doc", words: copied ? L("คัดลอกแล้ว", "Copied") : L("คัดลอก", "Copy"), size: 28) {
        Mac.copy(m.text)
        copied = true
        Task { try? await Task.sleep(for: .seconds(1.4)); copied = false }
      }
      if m.delivery == .sent { RoundButton(symbol: "arrowshape.turn.up.left", words: L("ตอบข้อความนี้", "Reply to this"), size: 28) { nav.reply(to: m) } }
    }.padding(.bottom, 4).accessibilityElement(children: .contain)
  }
}

struct BubbleMenu: View {
  let nav: Nav, m: Message
  var body: some View {
    Button { nav.reply(to: m) } label: { Label(L("ตอบข้อความนี้", "Reply to this"), systemImage: "arrowshape.turn.up.left") }
    Divider()
    Button { Mac.copy(m.words) } label: { Label(L("คัดลอก", "Copy"), systemImage: "doc.on.doc") }
    Button { Mac.copy(m.text) } label: { Label(L("คัดลอกเป็น Markdown", "Copy as Markdown"), systemImage: "text.quote") }
    if !m.steps.isEmpty { Divider(); Button { nav.openSteps.formSymmetricDifference([m.id]) } label: { Label(nav.openSteps.contains(m.id) ? L("ปิดขั้นตอน", "Hide steps") : L("ดูขั้นตอน", "Show steps"), systemImage: "list.bullet") } }
  }
}

/// the words one answers. A click goes to where they were said.
struct BubbleQuote: View {
  let nav: Nav, text: String
  var body: some View {
    Button { if let id = original { nav.scroller.show(id) } } label: {
      HStack(alignment: .top, spacing: 7) {
        Image(systemName: "arrowshape.turn.up.left.fill").font(.system(size: 10)).foregroundStyle(T.text2).padding(.top, 5)
        Txt(text, .preview, T.text2).lineLimit(2).multilineTextAlignment(.leading)
      }.padding(.horizontal, 10).padding(.vertical, 6).background(T.ink(0.06), in: .rect(cornerRadius: 10, style: .continuous)).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().disabled(original == nil).help(L("ไปที่ข้อความนี้", "Go to this message"))
  }
  private var original: String? {
    let key = String(text.prefix(60))
    return nav.conversation?.messages.last { Transcript.oneLine(Transcript.plain($0.text), 240).hasPrefix(key) }?.id
  }
  /// a reply goes out as a Markdown quote on top of the message
  static func split(_ s: String) -> (String?, String) {
    guard s.hasPrefix("> ") else { return (nil, s) }
    let lines = s.split(separator: "\n", omittingEmptySubsequences: false), n = lines.prefix { $0.hasPrefix(">") }.count
    return (lines.prefix(n).map { $0.dropFirst().trimmingCharacters(in: .whitespaces) }.joined(separator: " "), lines.dropFirst(n).joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines))
  }
}

/// pictures as pictures, everything else as a small card that opens the file
struct BubbleFiles: View {
  let files: [Attachment], mine: Bool
  var body: some View {
    // (one that stands in a transcript is fetched when it is looked at)
    let shows: (Attachment) -> Bool = { $0.isImage && ($0.local != nil || $0.path.hasPrefix("shot:")) }, pictures = files.filter(shows), rest = files.filter { !shows($0) }
    VStack(alignment: mine ? .trailing : .leading, spacing: 6) {
      if pictures.count == 1 { Picture(pictures[0], width: 260, height: 220, radius: 14, crop: false) }
      else if !pictures.isEmpty {
        ForEach(Array(stride(from: 0, to: pictures.count, by: 3)), id: \.self) { i in HStack(spacing: 6) { ForEach(pictures[i..<min(i + 3, pictures.count)]) { Picture($0, width: 120, height: 120) } } }
      }
      ForEach(rest) { FileChip(file: $0) }
    }
  }
}

struct FileChip: View {
  let file: Attachment
  var body: some View {
    Button { if let u = file.local ?? (file.path.isEmpty ? nil : URL(fileURLWithPath: file.path)) { Mac.open(u) } } label: {
      HStack(spacing: 8) {
        Image(systemName: FileChip.symbol(file)).font(.system(size: 15)).foregroundStyle(T.text2)
        Txt(file.name, .body, T.text).lineLimit(1).truncationMode(.middle)
      }.padding(.horizontal, 12).frame(maxWidth: 260, minHeight: 40, alignment: .leading).fixedSize(horizontal: true, vertical: false).background(T.card, in: .rect(cornerRadius: 12, style: .continuous)).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().help(L("เปิด \(file.name)", "Open \(file.name)"))
      .contextMenu { if let p = file.local?.path ?? (file.path.isEmpty ? nil : file.path) { Button(L("แสดงใน Finder", "Show in Finder")) { Mac.reveal(p) }; Button(L("คัดลอกที่อยู่ไฟล์", "Copy file path")) { Mac.copy(p) } } }
  }
  static func symbol(_ f: Attachment) -> String {
    if f.isImage { return "photo" }
    switch (f.name as NSString).pathExtension.lowercased() {
    case "pdf": return "doc.richtext"
    case "csv", "xls", "xlsx", "numbers": return "tablecells"
    case "zip", "gz", "tar": return "doc.zipper"
    case "mp3", "wav", "m4a": return "waveform"
    case "mp4", "mov": return "film"
    default: return "doc"
    }
  }
}

/// it never left this Mac: send it again, or let it go
struct BubbleNotSent: View {
  let nav: Nav, chat: ChatID, m: Message
  var body: some View {
    HStack(spacing: 6) {
      Image(systemName: "exclamationmark.circle.fill").font(.system(size: 12)).foregroundStyle(T.danger).accessibilityHidden(true)
      Txt(L("ยังไม่ได้ส่ง", "Not sent"), .time, T.danger).padding(.trailing, 4)
      Button(L("ส่งอีกครั้ง", "Send again")) { nav.store.sendAgain(m, in: chat) }.buttonStyle(Pill(kind: .quiet, height: 24))
      Button(L("ลบ", "Remove")) { nav.store.forget(m, in: chat) }.buttonStyle(Pill(kind: .quiet, height: 24))
    }
  }
}
