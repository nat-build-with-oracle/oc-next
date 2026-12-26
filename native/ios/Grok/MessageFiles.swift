import OracleCore
import OracleKit
import QuickLook
import SwiftUI

/// pictures and files that came with a message. A tap shows a picture in full, and opens a file
struct MessageFiles: View {
  let files: [Attachment], right: Bool
  var body: some View {
    let pictures = files.filter(\.isImage), others = files.filter { !$0.isImage }
    VStack(alignment: right ? .trailing : .leading, spacing: 8) {
      if pictures.count == 1 { Picture(pictures[0], width: 300, height: 300, radius: 16, crop: false) }
      else if !pictures.isEmpty {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 104, maximum: 140), spacing: 8)], spacing: 8) { ForEach(pictures) { Picture($0, width: 104, height: 104, radius: 12) } }.frame(maxWidth: 344)
      }
      ForEach(others) { FileLine(file: $0).frame(maxWidth: 280, alignment: right ? .trailing : .leading) }
    }
  }
}

/// a file as one line: sign, name, kind. Purrbot hands out pictures only, so a file opens where it was sent from; elsewhere
/// it says where it is
struct FileLine: View {
  let file: Attachment
  var goesUp = false, waits = false
  @State private var shown: URL?
  @State private var isGone = false
  var body: some View {
    let isHere = file.local != nil && !isGone, kind = (file.name as NSString).pathExtension.uppercased()
    Button { Task { shown = await Boot.shared.store.shown(file); isGone = shown == nil } } label: {
      HStack(spacing: 10) {
        Group { if goesUp { GoesUp(waits: waits) } else { Sign("doc", 18, T.text2) } }.slot(20)
        VStack(alignment: .leading, spacing: 0) {
          Txt(file.name, .preview, T.text).few().truncationMode(.middle)
          Txt([kind, isHere ? "" : L("อยู่ในคอม", "on your computer")].filter { !$0.isEmpty }.joined(separator: " · "), .small, T.text2)
        }
      }.padding(.horizontal, 14).padding(.vertical, 8).frame(minHeight: 52).background(T.ink(0.07), in: .rect(cornerRadius: 12, style: .continuous))
    }.buttonStyle(Dims()).disabled(!isHere).quickLookPreview($shown)
  }
}

/// on its way to the computer, or waiting for the line to it
struct GoesUp: View {
  let waits: Bool
  var body: some View { if waits { Sign("clock", 18, T.text, weight: .medium) } else { SpinArc(T.text, width: 2).frame(width: 18, height: 18) } }
}
