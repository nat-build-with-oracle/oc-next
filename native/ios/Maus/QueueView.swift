import OracleCore
import OracleKit
import SwiftUI

/// messages that have not gone out: they wait here until the oracle is free. A tap takes one back into the text field.
struct QueueView: View {
  let nav: Nav, c: Conversation, offline: Bool
  @State private var all = false
  private let few = 2
  var body: some View {
    let n = c.queue.count, shown = all || n <= few + 1 ? c.queue[...] : c.queue.prefix(few)
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 10) {
        Image(systemName: "clock").font(.system(size: 14, weight: .medium)).frame(width: 20).accessibilityHidden(true)
        Txt(L("\(n) ข้อความรอส่ง \(offline ? "ส่งเองเมื่อต่อได้" : "ส่งเองเมื่อว่างและแอปเปิดอยู่")", "\(n) waiting, \(offline ? "sent once connected" : "sent when it is free and this app is open")"), .small, T.text2).whole()
        Spacer(minLength: 4)
        if n > few + 1 { Button { all.toggle() } label: { Txt(all ? L("ย่อ", "Show less") : L("ดูทั้ง \(n)", "Show all \(n)"), .small.weight(.semibold), T.accentText).frame(minHeight: 44).contentShape(Rectangle()) }.buttonStyle(.plain) }
      }.foregroundStyle(T.text2).padding(.horizontal, 16).frame(minHeight: 36)
      ScrollView { VStack(spacing: 0) { ForEach(shown) { line($0) } } }.scrollBounceBehavior(.basedOnSize).frame(maxHeight: 176).fixedSize(horizontal: false, vertical: true)
    }.padding(.bottom, 2)
  }
  private func line(_ q: Queued) -> some View {
    HStack(spacing: 0) {
      Button { edit(q) } label: {
        HStack(spacing: 8) {
          Txt(q.text.isEmpty ? q.files.map(\.name).joined(separator: ", ") : Transcript.oneLine(Transcript.plain(q.text)), .preview, T.text).lineLimit(1)
          if !q.files.isEmpty { Image(systemName: "paperclip").font(.system(size: 13)).foregroundStyle(T.text2) }
          Spacer(minLength: 4)
          // dressed like the x beside it: two things to do with a line
          Image(systemName: "pencil").font(.system(size: 13, weight: .semibold)).foregroundStyle(T.text).frame(width: 28, height: 28).background(T.ink(0.07), in: .circle)
        }.padding(.leading, 46).frame(minHeight: 44)
      }.buttonStyle(.row(T.inner)).accessibilityElement(children: .combine).accessibilityHint(L("เอากลับมาแก้ในช่องพิมพ์", "Takes it back into the text field"))
      RoundButton("xmark", L("ไม่ส่งข้อความนี้", "Do not send this"), size: 28) { withAnimation { nav.store.unqueue(q, in: c.id) } }
    }.padding(.trailing, 6)
  }
  /// back into the text field, before what is already there
  private func edit(_ q: Queued) {
    if q.id == c.queue.last?.id { nav.store.takeBack(c.id) } else {
      nav.store.unqueue(q, in: c.id)
      c.draft = q.text + (c.draft.isEmpty ? "" : "\n" + c.draft)
      c.files = q.files + c.files
    }
    nav.focus.call()
  }
}
