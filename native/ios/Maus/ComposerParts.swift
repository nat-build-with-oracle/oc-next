import OracleCore
import OracleKit
import SwiftUI

/// between two parts of the text field's shape
struct Hair: View {
  var body: some View { Rectangle().fill(T.ink(0.1)).frame(height: 0.5).padding(.horizontal, 16).accessibilityHidden(true) }
}

/// what could not be done, in one line, with the button that helps or an x
struct LineNote: View {
  let symbol: String, words: String, color: Color, button: String?, run: () -> Void
  var body: some View {
    HStack(spacing: 10) {
      Image(systemName: symbol).font(.system(size: 15, weight: .medium)).foregroundStyle(color).frame(width: 20).accessibilityHidden(true)
      Txt(words, .preview, T.text).whole().frame(maxWidth: .infinity, alignment: .leading)
      if let button { Button(action: run) { Txt(button, .label.weight(.semibold), color).frame(minHeight: 44).contentShape(Rectangle()) }.buttonStyle(.plain) }
      else { RoundButton("xmark", L("ปิด", "Close"), size: 28, action: run) }
    }.padding(.leading, 16).padding(.trailing, button == nil ? 6 : 16).padding(.vertical, 2).accessibilityElement(children: .contain)
  }
}

/// the message one answers
struct QuoteLine: View {
  let quote: Quote, close: () -> Void
  var body: some View {
    HStack(alignment: .top, spacing: 10) {
      Image(systemName: "arrowshape.turn.up.left.fill").font(.system(size: 13)).foregroundStyle(T.text2).frame(width: 20).padding(.top, 12).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 0) { Txt(L("ตอบ \(quote.name)", "Reply to \(quote.name)"), .small.weight(.semibold), T.text); Txt(quote.text, .preview, T.text2).lineLimit(2) }.padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
      RoundButton("xmark", L("ไม่ตอบข้อความนี้", "Do not reply to it"), size: 28, action: close)
    }.padding(.leading, 16).padding(.trailing, 6)
  }
}

/// what goes along: pictures as pictures, files by name
struct FilesLine: View {
  let c: Conversation
  /// a file waits for the line like a message does
  let offline: Bool
  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: 8) { ForEach(c.files) { item($0) } }.padding(.horizontal, 12).padding(.top, 12).padding(.bottom, 4)
    }
  }
  private func item(_ f: Attachment) -> some View {
    // a photo that is still on its way out of iCloud says so itself
    let loading = f.path.isEmpty && !(f.isImage && f.local == nil)
    return Group {
      if f.isImage { Picture(f, width: 72, height: 72, radius: T.inner).overlay { if loading { sign(.white, 24).frame(width: 72, height: 72).background(.black.opacity(0.35), in: .rect(cornerRadius: T.inner, style: .continuous)) } } }
      else {
        VStack(alignment: .leading, spacing: 4) {
          // (in the place of its picture: over the name neither could be read)
          if loading { sign(T.text, 18).frame(height: 22) } else { Image(systemName: FileChip.symbol(f)).font(.system(size: 18)).foregroundStyle(T.text2).frame(height: 22) }
          Txt(f.name, .small, T.text).lineLimit(2).truncationMode(.middle).multilineTextAlignment(.leading)
        }.padding(10).frame(width: 128, height: 72, alignment: .topLeading).background(T.ink(0.06), in: .rect(cornerRadius: T.inner, style: .continuous))
      }
    }
    .accessibilityElement(children: .ignore).accessibilityLabel(!loading ? f.name : offline ? L("\(f.name) รออัปโหลดเมื่อต่อได้", "\(f.name), goes up once connected") : L("กำลังอัปโหลด \(f.name)", "Uploading \(f.name)"))
    .overlay(alignment: .topTrailing) {
      Button { withAnimation { c.files.removeAll { $0.id == f.id } } } label: {
        Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(T.onInk).frame(width: 24, height: 24).background(T.text, in: .circle).padding(3).frame(width: 44, height: 44, alignment: .topTrailing).contentShape(Rectangle())
      }.buttonStyle(.plain).accessibilityLabel(L("เอาออก \(f.name)", "Remove \(f.name)"))
    }
  }
  /// on its way, or waiting for the line
  @ViewBuilder private func sign(_ ink: Color, _ side: CGFloat) -> some View {
    if offline { Image(systemName: "clock").font(.system(size: side * 0.9, weight: .medium)).foregroundStyle(ink) } else { SpinArc(ink, width: 2.2).frame(width: side, height: side) }
  }
}

struct DropHere: View {
  var body: some View {
    RoundedRectangle(cornerRadius: T.corner, style: .continuous).fill(T.page.opacity(0.9)).overlay { RoundedRectangle(cornerRadius: T.corner, style: .continuous).strokeBorder(T.accent, style: StrokeStyle(lineWidth: 2, dash: [8, 6])) }
      .overlay { VStack(spacing: 8) { Image(systemName: "paperclip").font(.system(size: 28, weight: .medium)).foregroundStyle(T.accentText); Txt(L("วางเพื่อแนบ", "Drop to attach"), .name, T.text) } }
      .padding(12).allowsHitTesting(false)
  }
}

/// names for "@". On a real keyboard ↑ ↓ choose and Return takes.
struct MentionList: View {
  let nav: Nav, names: [Member]
  var body: some View {
    let now = min(nav.mentionIndex, names.count - 1)
    ScrollView {
      VStack(spacing: 0) {
        ForEach(Array(names.enumerated()), id: \.element.id) { i, m in
          Button { nav.focus.complete(m.name) } label: {
            HStack(spacing: 12) { FaceView(m.face, size: 30); Txt(m.name, .body, T.text).lineLimit(1); Spacer(minLength: 0) }.padding(.horizontal, 10).frame(minHeight: 48)
          }.buttonStyle(Press(shape: RoundedRectangle(cornerRadius: T.small, style: .continuous), ground: i == now && ComposerFocus.hasKeys ? T.ink(0.07) : .clear))
        }
      }.padding(6)
    }.scrollBounceBehavior(.basedOnSize).frame(maxHeight: 204).fixedSize(horizontal: false, vertical: true)
  }
}
