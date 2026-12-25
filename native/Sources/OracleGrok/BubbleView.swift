import OracleCore
import OracleKit
import SwiftUI

/// words and files in one soft shape. Own: right, bluish or lighter. Oracle: left, neutral. Colour never says who.
struct Bubble: View {
  let text: String, files: [Attachment], own: Bool
  var find = ""
  /// the answer still grows: a block stands at its end
  var live = false
  var body: some View {
    Upto(width: own ? 520 : isWide ? 720 : 600) {
      VStack(alignment: .leading, spacing: 8) {
        if !files.isEmpty { BubbleFiles(files: files) }
        if !text.isEmpty { MarkdownView(live ? text + "\u{2009}\u{258D}" : text, style: T.markdown(own: own), find: find).equatable() }
      }.padding(.horizontal, 15).padding(.vertical, 11).background(own ? T.ownBubble : T.bubble, in: .rect(cornerRadius: 22, style: .continuous))
    }
  }
  /// code and tables may take the whole lane
  private var isWide: Bool { text.contains("```") || text.contains("|---") || text.contains("| ---") || text.contains("|:--") }
}

struct BubbleFiles: View {
  let files: [Attachment]
  var body: some View {
    let pictures = files.filter { $0.isImage && $0.local != nil }, others = files.filter { !$0.isImage || $0.local == nil }
    VStack(alignment: .leading, spacing: 6) {
      if pictures.count == 1 { Picture(pictures[0], width: 300, height: 240, radius: 12, crop: false) }
      else if !pictures.isEmpty { LazyVGrid(columns: Array(repeating: GridItem(.fixed(96), spacing: 6), count: min(4, pictures.count)), alignment: .leading, spacing: 6) { ForEach(pictures) { Picture($0, width: 96, height: 96, radius: 10) } }.fixedSize() }
      ForEach(others) { f in
        Button { if let u = f.local { Mac.open(u) } else { Mac.reveal(f.path) } } label: { FileChip(file: f).background(T.ink(0.07), in: .rect(cornerRadius: 10, style: .continuous)).contentShape(Rectangle()) }
          .buttonStyle(.plain).hand().help(L("เปิด \(f.name)", "Open \(f.name)"))
      }
    }
  }
}

/// a file as a small line: sign, name, kind
struct FileChip: View {
  let file: Attachment
  var body: some View {
    HStack(spacing: 9) {
      Image(systemName: file.isImage ? "photo" : "doc").font(.system(size: 16)).foregroundStyle(T.text2)
      VStack(alignment: .leading, spacing: 0) {
        Txt(file.name, .small.weight(.medium), T.text).lineLimit(1).truncationMode(.middle)
        Txt((file.name as NSString).pathExtension.uppercased(), .section.weight(.regular), T.text2)
      }
    }.padding(.horizontal, 12).frame(minHeight: 48).frame(maxWidth: 240, alignment: .leading).fixedSize(horizontal: true, vertical: false)
  }
}

/// over the bubble's corner while the pointer is on it. The same is in the right click.
struct BubbleTools: View {
  let message: Message, nav: Nav
  @State private var copied = false
  var body: some View {
    HStack(spacing: 0) {
      IconButton(symbol: "arrowshape.turn.up.left", words: L("ตอบกลับ", "Reply"), size: 26) { nav.reply(to: message) }
      IconButton(symbol: copied ? "checkmark" : "doc.on.doc", words: copied ? L("คัดลอกแล้ว", "Copied") : L("คัดลอก", "Copy"), size: 26) {
        Mac.copy(message.text)
        copied = true
        Task { try? await Task.sleep(for: .seconds(1.4)); copied = false }
      }
    }.padding(.horizontal, 3).frame(height: 28).background(T.raised, in: .capsule).overlay(Capsule().strokeBorder(T.strongLine, lineWidth: 1))
  }
}

/// under an own message that is on its way, or did not arrive
struct BubbleTrouble: View {
  let message: Message, chat: Chat, nav: Nav
  var body: some View {
    if message.delivery == .sending { Txt(L("กำลังส่ง", "Sending"), .small, T.text2) } else {
      HStack(spacing: 6) {
        Image(systemName: "exclamationmark.circle.fill").font(.system(size: 13)).foregroundStyle(T.danger)
        Txt(L("ยังไม่ได้ส่ง", "Not sent"), .small, T.danger)
        Button(L("ส่งอีกครั้ง", "Send again")) { nav.store.sendAgain(message, in: chat.id) }.buttonStyle(Capsuled(kind: .bordered, height: 26))
        Button(L("ลบ", "Remove")) { nav.store.forget(message, in: chat.id) }.buttonStyle(Capsuled(kind: .plain, height: 26))
      }
    }
  }
}
