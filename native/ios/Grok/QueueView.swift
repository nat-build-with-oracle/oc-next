import OracleCore
import OracleKit
import SwiftUI

/// messages that wait until the oracle is free. Not sent yet: each can still be changed or taken out
struct QueueView: View {
  let nav: Nav, c: Conversation, chat: Chat
  @State private var all = false
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let long = c.queue.count > 3, shown = all || !long ? c.queue : Array(c.queue.prefix(2))
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 8) {
        Sign("clock", 13, T.text2)
        Txt(why, .small, T.text2).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 4)
        if long { Button(all ? L("ย่อ", "Show less") : L("ดูทั้ง \(c.queue.count)", "Show all \(c.queue.count)")) { all.toggle() }.buttonStyle(Capsuled(kind: .bare)) }
      }.padding(.leading, 12).padding(.vertical, 6).frame(minHeight: 32)
      ForEach(shown) { q in
        Hair().padding(.leading, 12)
        HStack(spacing: 0) {
          if !q.files.isEmpty { Sign("paperclip", 13, T.text2).padding(.trailing, 6) }
          Txt(q.text.isEmpty ? q.files.map(\.name).joined(separator: ", ") : Transcript.oneLine(Transcript.plain(q.text)), .preview, T.text).lineLimit(reader.isAccessibilitySize ? 2 : 1).fixedSize(horizontal: false, vertical: true).padding(.vertical, 6)
          Spacer(minLength: 8)
          IconKey("pencil", L("เอากลับมาแก้", "Take back and edit"), size: 16) { edit(q) }
          IconKey("xmark", L("ไม่ส่งแล้ว", "Do not send"), size: 14) { nav.store.unqueue(q, in: c.id) }
        }.padding(.leading, 12)
      }
    }
  }
  private var why: String {
    if !nav.store.connection.isOnline { return L("ยังไม่ได้ส่ง จะส่งเมื่อต่อติด", "Not sent yet. Goes out when connected") }
    let who = chat.kind == .group ? L("กลุ่ม", "the group") : chat.who(nav.store)
    return L("ยังไม่ได้ส่ง จะส่งเมื่อ \(who) ว่างและแอปเปิดอยู่", "Not sent yet. Goes out when \(who) is free and this app is open")
  }
  /// back into the text field, before what already stands there
  private func edit(_ q: Queued) {
    if q.id == c.queue.last?.id { nav.store.takeBack(c.id) } else {
      nav.store.unqueue(q, in: c.id)
      c.draft = q.text + (c.draft.isEmpty ? "" : "\n" + c.draft)
      c.files = q.files + c.files
    }
    nav.focus.call()
  }
}
