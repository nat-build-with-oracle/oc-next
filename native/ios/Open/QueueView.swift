import OracleCore
import OracleKit
import SwiftUI

/// messages in line. Not sent yet: dashed all around, and it says when they go
struct QueueView: View {
  let nav: Nav, c: Conversation, chat: Chat
  @State private var all = false
  var body: some View {
    let q = c.queue, shown = all || q.count <= 3 ? q : Array(q.prefix(2))
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Icon("clock", 13, T.text3)
        Txt(when, .small.weight(.medium), T.text3).fixedSize(horizontal: false, vertical: true)
      }.padding(.horizontal, 14).padding(.top, 9)
      ForEach(shown) { row($0) }
      if q.count > 3 { Button(all ? L("ย่อ", "Show less") : L("แสดงทั้งหมด \(q.count) ข้อความ", "Show all \(q.count)")) { all.toggle() }.buttonStyle(SoftButton(kind: .plain, height: 36)) }
    }
    .padding(.bottom, 2).background(T.page, in: .rect(cornerRadius: R.card, style: .continuous)).overlay(RoundedRectangle(cornerRadius: R.card, style: .continuous).strokeBorder(T.ink(0.3), style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
  }
  /// they go by themselves
  private var when: String {
    if nav.store.isOffline { return L("รอส่ง ไปเองเมื่อต่อได้", "In line, goes when online") }
    if !chat.asks.isEmpty { return L("รอส่ง ไปเองเมื่อคุณตอบด้านบน", "In line, goes when you have answered above") }
    return L("รอส่ง ไปเองเมื่อว่างและแอปเปิดอยู่", "In line, goes when it is free and this app is open")
  }
  private func row(_ item: Queued) -> some View {
    HStack(spacing: 0) {
      Button { back(item) } label: {
        HStack(spacing: 8) {
          if !item.files.isEmpty { Icon("paperclip", 14, T.text3) }
          Txt(item.text.isEmpty ? item.files.map(\.name).joined(separator: ", ") : Transcript.oneLine(item.text), .preview, T.text).lines(1).multilineTextAlignment(.leading)
          Spacer(minLength: 0)
        }.frame(minHeight: 44).contentShape(Rectangle())
      }.buttonStyle(.plain).accessibilityHint(L("แตะเพื่อแก้", "Tap to change it"))
      IconButton("pencil", L("แก้ เอากลับไปที่ช่องพิมพ์", "Edit: back into the text field"), size: 15) { back(item) }
      IconButton("xmark", L("ไม่ส่งแล้ว", "Do not send it"), size: 14) { nav.store.unqueue(item, in: c.id) }
    }.padding(.leading, 14).padding(.trailing, 4)
  }
  /// this one, not only the newest: its words go before what is typed already
  private func back(_ q: Queued) {
    nav.store.unqueue(q, in: c.id)
    c.draft = q.text + (c.draft.isEmpty ? "" : "\n" + c.draft)
    c.files = q.files + c.files
    nav.focus.call()
  }
}
