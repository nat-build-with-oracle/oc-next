import OracleCore
import OracleKit
import QuickLook
import SwiftUI

/// pictures and files that go with a message. A tap shows a picture in full size; a file opens where it is
struct MessageFiles: View {
  let files: [Attachment], mine: Bool, width: CGFloat
  var body: some View {
    let seen = files.filter(\.isImage), rest = files.filter { !$0.isImage }, side = (width - 4) / 2
    VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
      if seen.count == 1 { Picture(seen[0], width: width, height: 320, radius: R.row, crop: false) }
      else if !seen.isEmpty { LazyVGrid(columns: [GridItem(.fixed(side), spacing: 4), GridItem(.fixed(side), spacing: 4)], spacing: 4) { ForEach(seen) { Picture($0, width: side, height: side * 0.75, radius: R.box) } }.frame(width: width) }
      ForEach(rest) { FileCard(file: $0) }
    }
  }
}

/// a file: what it is and how big. purrbot hands out pictures only, so any other file opens on the device it was sent from;
/// elsewhere the card says where it is
private struct FileCard: View {
  let file: Attachment
  @State private var shown: URL?
  var body: some View {
    if let here = file.local, FileManager.default.fileExists(atPath: here.path) {
      Button { shown = here } label: { card(FileWords.about(file)) }.buttonStyle(.plain).quickLookPreview($shown).accessibilityLabel(L("ไฟล์ ", "File ") + file.name)
    } else { card([FileWords.about(file), L("อยู่ในคอมของคุณ", "on your computer")].joined(separator: " · ")).accessibilityElement(children: .combine) }
  }
  private func card(_ about: String) -> some View {
    HStack(spacing: 12) {
      Icon(FileWords.symbol(file), 18, T.accentText).frame(width: 40, height: 40).background(T.accent.opacity(0.14), in: .rect(cornerRadius: 40 * Face.soft, style: .continuous))
      VStack(alignment: .leading, spacing: 0) {
        Txt(file.name, .preview.weight(.semibold), T.text).lines(2).truncationMode(.middle)
        Txt(about, .small, T.text3)
      }.multilineTextAlignment(.leading)
      Spacer(minLength: 0)
    }.padding(10).frame(maxWidth: 320).card(R.row).contentShape(Rectangle())
  }
}

enum FileWords {
  @MainActor static func about(_ f: Attachment) -> String {
    let kind = (f.name as NSString).pathExtension.uppercased()
    let size = f.local.flatMap { try? FileManager.default.attributesOfItem(atPath: $0.path)[.size] as? Int64 }.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) }
    return [kind.isEmpty ? L("ไฟล์", "File") : kind, size ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
  }
  static func symbol(_ f: Attachment) -> String {
    if f.isImage { return "photo" }
    switch (f.name as NSString).pathExtension.lowercased() {
    case "pdf": return "doc.richtext"
    case "csv", "xlsx": return "tablecells"
    case "swift", "ts", "tsx", "js", "py", "sh", "json", "toml", "yaml", "yml": return "chevron.left.forwardslash.chevron.right"
    case "zip", "gz", "tar": return "doc.zipper"
    case "mp3", "wav", "m4a": return "waveform"
    case "mp4", "mov": return "film"
    default: return "doc.text"
    }
  }
}
