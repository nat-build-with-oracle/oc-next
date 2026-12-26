import OracleCore
import OracleKit
import SwiftUI

/// the message one answers to
struct QuoteStrip: View {
  let quote: Quote, close: () -> Void
  var body: some View {
    HStack(spacing: 10) {
      Icon("arrowshape.turn.up.left", 15, T.text3)
      VStack(alignment: .leading, spacing: 0) { Txt(L("ตอบ \(quote.name)", "Reply to \(quote.name)"), .small.weight(.semibold), T.text); Txt(Transcript.oneLine(quote.text), .small, T.text3) }.lines(1)
      Spacer(minLength: 0)
      IconButton("xmark", L("ไม่ตอบข้อความนี้แล้ว", "Do not reply to it"), size: 14, action: close)
    }.padding(.leading, 12).background(T.ink(0.05), in: .rect(cornerRadius: R.row, style: .continuous))
  }
}

/// pictures and files that go with the next message. The ring says it is on its way to the computer, the clock that it waits
/// for a connection
struct FileStrip: View {
  @Bindable var c: Conversation
  let isOffline: Bool
  var body: some View {
    ScrollView(.horizontal) { HStack(spacing: 10) { ForEach(c.files) { item($0) } }.padding(.horizontal, 12).padding(.top, 8) }.scrollIndicators(.never).scrollBounceBehavior(.basedOnSize, axes: .horizontal).fixedSize(horizontal: false, vertical: true)
  }
  private func item(_ f: Attachment) -> some View {
    Group {
      if f.isImage { Picture(f, width: 64, height: 64, radius: R.box) }
      else {
        HStack(spacing: 10) { Icon(FileWords.symbol(f), 18, T.accentText); VStack(alignment: .leading, spacing: 0) { Txt(f.name, .small.weight(.medium), T.text).truncationMode(.middle); Txt(FileWords.about(f), .small, T.text3) }.lineLimit(1) }
          .padding(.leading, 12).padding(.trailing, 28).frame(maxWidth: 220, minHeight: 64).fixedSize(horizontal: true, vertical: false).background(T.ink(0.05), in: .rect(cornerRadius: R.box, style: .continuous))
      }
    }
    .overlay { if f.path.isEmpty { onItsWay } }
    .overlay(alignment: .topTrailing) {
      Button { c.files.removeAll { $0.id == f.id } } label: { Image(systemName: "xmark").font(.system(size: 10, weight: .heavy)).foregroundStyle(T.onPrimary).frame(width: 22, height: 22).background(T.primary, in: .circle).touchable() }
        .buttonStyle(.plain).offset(x: 18, y: -18).accessibilityLabel(L("เอา \(f.name) ออก", "Remove \(f.name)"))
    }
  }
  /// purrbot does not have it yet
  private var onItsWay: some View {
    RoundedRectangle(cornerRadius: R.box, style: .continuous).fill(T.raised.opacity(0.6))
      .overlay { if isOffline { Icon("clock", 20, T.text) } else { SpinArc(T.text, width: 2).frame(width: 22, height: 22) } }
      .accessibilityElement().accessibilityLabel(isOffline ? L("รอต่อ purrbot ติด", "Waits for the connection") : L("กำลังอัปโหลด", "Uploading"))
  }
}

/// what could not be done, in one line
struct ProblemLine: View {
  let words: String
  var close: (() -> Void)?
  var body: some View {
    HStack(spacing: 10) {
      Icon("exclamationmark.triangle.fill", 15, T.dangerText)
      Txt(words, .preview, T.dangerText).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
      if let close { IconButton("xmark", L("ปิด", "Close"), size: 14, action: close) }
    }.padding(.leading, 14).frame(minHeight: 44).background { RoundedRectangle(cornerRadius: R.row, style: .continuous).fill(T.page); RoundedRectangle(cornerRadius: R.row, style: .continuous).fill(T.danger.opacity(0.12)) }
  }
}

struct OfflineLine: View {
  let store: OracleStore
  var body: some View {
    HStack(spacing: 10) {
      Icon("wifi.slash", 15, T.text2)
      Txt(L("ออฟไลน์ ส่งไว้ก่อนได้ จะไปเองเมื่อต่อติด", "Offline. Send anyway, it goes out once connected"), .preview, T.text2).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
      if let t = LineTrouble.now(store) { Button(t.button, action: t.run).buttonStyle(SoftButton(height: 36)).fixedSize() }
    }.padding(.leading, 14).padding(.trailing, 6).padding(.vertical, 2).background { RoundedRectangle(cornerRadius: R.row, style: .continuous).fill(T.page); RoundedRectangle(cornerRadius: R.row, style: .continuous).fill(T.ink(0.06)) }
  }
}

/// "@" in a group: whom to ask
struct MentionList: View {
  let nav: Nav
  var body: some View {
    let all = nav.mentions, at = min(nav.mentionIndex, all.count - 1)
    ScrollView {
      VStack(spacing: 0) {
        ForEach(Array(all.enumerated()), id: \.element.id) { i, m in
          Button { nav.focus.complete(m.name) } label: {
            HStack(spacing: 12) { FaceView(m.face, size: 30, corner: Face.soft); Txt(m.name, .body.weight(.medium), T.text).lineLimit(1); Spacer(minLength: 0) }.padding(.horizontal, 8).frame(minHeight: 46)
          }.buttonStyle(PressStyle(radius: R.box, ground: ComposerFocus.hasKeys && i == at ? T.selected : .clear))
        }
      }.padding(6)
    }.scrollBounceBehavior(.basedOnSize).frame(maxHeight: min(210, CGFloat(all.count) * 46 + 12)).card()
  }
}
