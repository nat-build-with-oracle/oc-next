import AppKit
import OracleCore
import OracleKit
import SwiftUI

/// pictures and files that go with a message
struct BubbleFiles: View {
  let files: [Attachment], mine: Bool, width: CGFloat
  var body: some View {
    let seen = files.filter { $0.isImage && $0.local != nil }, rest = files.filter { !($0.isImage && $0.local != nil) }
    VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
      if seen.count == 1 { Picture(seen[0], width: width, height: 320, radius: 14, crop: false) }
      else if !seen.isEmpty {
        let side = (width - 4) / 2
        LazyVGrid(columns: [GridItem(.fixed(side), spacing: 4), GridItem(.fixed(side), spacing: 4)], spacing: 4) { ForEach(seen) { Picture($0, width: side, height: side * 0.75, radius: 12) } }.frame(width: width)
      }
      ForEach(rest) { FileCard(file: $0) }
    }
  }
}

/// a file: what it is and how big. A click opens it, when it is on this Mac
struct FileCard: View {
  let file: Attachment
  @State private var over = false
  private var url: URL? {
    let u = file.local ?? (file.path.isEmpty ? nil : URL(fileURLWithPath: file.path))
    return u.flatMap { $0.isFileURL && FileManager.default.fileExists(atPath: $0.path) ? $0 : nil }
  }
  var body: some View {
    let url = url
    Button { if let url { Mac.open(url) } } label: {
      HStack(spacing: 10) {
        Image(systemName: FileWords.symbol(file)).font(.system(size: 17)).foregroundStyle(T.accentText).frame(width: 40, height: 40).background(T.accent.opacity(0.14), in: .rect(cornerRadius: 10, style: .continuous))
        VStack(alignment: .leading, spacing: 1) { Txt(file.name, .preview.weight(.semibold), T.text).lineLimit(1).truncationMode(.middle); Txt(FileWords.about(file, url), .small, T.text3).lineLimit(1) }
        Spacer(minLength: 0)
      }.padding(10).frame(maxWidth: 300).raisedCard().overlay { if over { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(T.ink(0.04)) } }.contentShape(Rectangle())
    }
    .buttonStyle(.plain).disabled(url == nil).hand().onHover { over = $0 && url != nil }.help(url == nil ? file.name : L("เปิด \(file.name)", "Open \(file.name)"))
    .contextMenu { if let url { Button(L("เปิด", "Open")) { Mac.open(url) }; Button(L("เปิดใน Finder", "Show in Finder")) { Mac.reveal(url.path) } } }
  }
}
enum FileWords {
  @MainActor static func about(_ f: Attachment, _ url: URL?) -> String {
    let kind = (f.name as NSString).pathExtension.uppercased()
    let size = url.flatMap { try? FileManager.default.attributesOfItem(atPath: $0.path)[.size] as? Int64 }.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) }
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
