import OracleCore
import OracleKit
import QuickLook
import SwiftUI

/// the words a message answers. A tap goes to where they were said.
struct SaidBefore: View {
  let nav: Nav, text: String
  var body: some View {
    Button { if let id = original { nav.scroller.show(id) } } label: {
      HStack(alignment: .top, spacing: 8) {
        Image(systemName: "arrowshape.turn.up.left.fill").font(.system(size: 11)).foregroundStyle(T.text2).padding(.top, 4)
        Txt(text, .preview, T.text2).lineLimit(2).multilineTextAlignment(.leading)
      }.padding(.horizontal, 10).padding(.vertical, 8).frame(minHeight: 44)
    }.buttonStyle(Press(shape: RoundedRectangle(cornerRadius: T.inner, style: .continuous), ground: T.ink(0.06), fades: false)).disabled(original == nil).accessibilityHint(L("ไปที่ข้อความนี้", "Goes to this message"))
  }
  private var original: String? {
    let key = String(text.prefix(60))
    return nav.conversation?.messages.last { Transcript.oneLine(Transcript.plain($0.text), 240).hasPrefix(key) }?.id
  }
  /// a reply goes out as a Markdown quote on top of the message
  static func split(_ s: String) -> (quote: String?, rest: String) {
    guard s.hasPrefix("> ") else { return (nil, s) }
    let lines = s.split(separator: "\n", omittingEmptySubsequences: false), n = lines.prefix { $0.hasPrefix(">") }.count
    return (lines.prefix(n).map { $0.dropFirst().trimmingCharacters(in: .whitespaces) }.joined(separator: " "), lines.dropFirst(n).joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines))
  }
}

/// pictures as pictures (a tap shows them large), everything else by its name
struct SentFiles: View {
  let files: [Attachment], mine: Bool, width: CGFloat
  var body: some View {
    let pictures = files.filter(\.isImage), rest = files.filter { !$0.isImage }
    VStack(alignment: mine ? .trailing : .leading, spacing: 6) {
      if pictures.count == 1 { Picture(pictures[0], width: min(300, width * 0.72), height: 260, radius: T.small, crop: false) }
      else if !pictures.isEmpty {
        // two or three in a row, as large as the row allows
        let n = min(3, pictures.count), side = min(132, (width * 0.84 - CGFloat(n - 1) * 6) / CGFloat(n))
        ForEach(Array(stride(from: 0, to: pictures.count, by: n)), id: \.self) { i in HStack(spacing: 6) { ForEach(pictures[i..<min(i + n, pictures.count)]) { Picture($0, width: side, height: side, radius: T.small) } } }
      }
      ForEach(rest) { FileChip(file: $0) }
    }
  }
}

/// a file that is no picture. One that was sent from here can be looked at; one that lies on the computer has only its name, and says so.
struct FileChip: View {
  let file: Attachment
  @State private var shown: URL?
  /// The address may be one on the computer. (In the simulator that is this very disk: there the file can always be opened.)
  private var isHere: Bool { file.local.map { !$0.isFileURL || FileManager.default.fileExists(atPath: $0.path) } ?? false }
  var body: some View {
    let isHere = isHere
    Button { shown = file.local } label: {
      HStack(spacing: 10) {
        Image(systemName: FileChip.symbol(file)).font(.system(size: 17)).foregroundStyle(T.text2)
        VStack(alignment: .leading, spacing: 0) {
          Txt(file.name, .label, T.text).lineLimit(1).truncationMode(.middle)
          if !isHere { Txt(L("อยู่ในคอมของคุณ", "On your computer"), .small, T.text2).lineLimit(1) }
        }
      }.padding(.horizontal, 14).padding(.vertical, 8).frame(maxWidth: 280, minHeight: 44, alignment: .leading).fixedSize(horizontal: true, vertical: false)
    }
    .buttonStyle(Press(shape: RoundedRectangle(cornerRadius: T.small, style: .continuous), ground: T.card, fades: false)).disabled(!isHere).quickLookPreview($shown)
    .contextMenu { if !file.path.isEmpty { Button(L("คัดลอกที่อยู่ไฟล์", "Copy file path"), systemImage: "doc.on.doc") { Clip.copy(file.path) }.tint(T.text) } }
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

/// it never left this phone: send it again, or let it go
struct NotSent: View {
  let nav: Nav, chat: ChatID, m: Message
  var body: some View {
    VStack(alignment: .trailing, spacing: 4) {
      HStack(spacing: 6) { Image(systemName: "exclamationmark.circle.fill").font(.system(size: 13)); Txt(L("ยังไม่ได้ส่ง", "Not sent"), .small.weight(.medium), T.danger) }.foregroundStyle(T.danger).accessibilityElement(children: .combine)
      HStack(spacing: 8) {
        Button(L("ลบ", "Remove")) { withAnimation { nav.store.forget(m, in: chat) } }.buttonStyle(Pill())
        Button(L("ส่งอีกครั้ง", "Send again")) { nav.store.sendAgain(m, in: chat); Touch.sent() }.buttonStyle(Pill(kind: .ink))
      }
    }
  }
}

/// all words of a message, to pick some of them
struct SelectSheet: View {
  let message: Message, close: () -> Void
  var body: some View {
    NavigationStack {
      SelectText(message.words).background(T.side)
        .navigationTitle(L("เลือกข้อความ", "Select text")).navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("ปิด", "Close"), systemImage: "xmark", action: close).tint(T.text).mark(.close) } }
    }.presentationDetents([.medium, .large]).presentationBackground(T.side)
  }
}
