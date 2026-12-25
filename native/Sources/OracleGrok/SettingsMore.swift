import OracleCore
import OracleKit
import SwiftUI

/// the line to purrbot: is it there, what does it know, and try again
struct SettingsServer: View {
  let store: OracleStore
  var body: some View {
    let (words, about, dot): (String, String?, Color) = switch store.connection {
    case .online: (L("เชื่อมต่อแล้ว", "Connected"), nil, T.success)
    case .connecting: (L("กำลังเชื่อมต่อ", "Connecting"), nil, T.text3)
    case .offline(let why): (L("ต่อไม่ได้ กำลังลองใหม่ให้เอง", "No connection, trying again by itself"), why.isEmpty ? nil : why, T.danger)
    }
    VStack(alignment: .leading, spacing: 10) {
      SurfaceBox {
        HStack(spacing: 12) {
          Circle().fill(dot).frame(width: 9, height: 9)
          VStack(alignment: .leading, spacing: 1) { Txt("purrbot", .button, T.text); Txt(words, .small, T.text2); if let about { Txt(about, .small, T.text2).fixedSize(horizontal: false, vertical: true) } }
          Spacer(minLength: 8)
          if store.connection == .connecting { SpinArc(T.text2).frame(width: 14, height: 14) }
          Button(L("ต่อใหม่", "Reconnect")) { store.reconnect() }.buttonStyle(Capsuled(kind: .bordered)).disabled(store.connection == .connecting)
        }.padding(.horizontal, 14).padding(.vertical, 10)
        fact(L("Oracle", "Oracles"), store.oracles.count)
        fact(L("ทีม", "Teams"), store.teams.count)
        fact(L("กำลังทำงานตอนนี้", "Working now"), store.working.count)
      }
      Txt(L("purrbot คือตัวที่รัน oracle บนเครื่องนี้ แอปนี้เป็นหน้าต่างของมัน", "purrbot runs the oracles on this Mac. This app is its window."), .small, T.text2).padding(.horizontal, 4)
    }
  }
  private func fact(_ name: String, _ n: Int) -> some View { HStack { Txt(name, .row, T.text2); Spacer(); Txt("\(n)", .button, T.text).monospacedDigit() }.padding(.horizontal, 14).frame(minHeight: 38) }
}

/// the shortcuts worth knowing, in the order one meets them
struct SettingsKeys: View {
  var body: some View {
    let rows: [(String, String)] = [
      (L("ค้นหาและสั่งงาน", "Search and commands"), "⌘K"), (L("แชทใหม่", "New chat"), "⌘N"),
      (L("เรื่องใหม่", "New topic"), "⌘T"), (L("กลุ่มใหม่", "New group"), "⇧⌘N"),
      (L("มอบงาน", "New task"), "⇧⌘T"), (L("ดูงาน", "Tasks"), "⇧⌘K"),
      (L("อนุญาต", "Allow"), "⌘↩"), (L("อนุญาตตลอดแชท", "Allow for the chat"), "⇧⌘↩"),
      (L("ไม่อนุญาต", "Deny"), "⇧⌘D"), (L("แชทที่รอคุณ", "Next that waits"), "⌘J"),
      (L("หยุดคำตอบ", "Stop the answer"), "⌘."), (L("รอคุณตอบ", "Waiting for you"), "⇧⌘I"),
      (L("รายละเอียด", "Details"), "⌘I"), (L("ค้นในแชท", "Find in the chat"), "⌘F"),
      (L("แชทก่อนหน้า ถัดไป", "Previous, next chat"), "⌥⌘↑ ↓"), (L("แชทที่ 1 ถึง 9", "Chat 1 to 9"), "⌘1 – 9"),
      (L("ช่องพิมพ์", "Text field"), "⌘L"), (L("ข้อความล่าสุด", "Newest message"), "⌘↓"),
      (L("แยกหน้าต่าง", "Own window"), "⇧⌘O"), (L("ซ่อนรายชื่อ", "Hide the list"), "⌃⌘S"),
    ]
    SurfaceBox {
      ForEach(0..<rows.count / 2, id: \.self) { i in
        HStack(spacing: 28) { cell(rows[i * 2]); cell(rows[i * 2 + 1]) }.padding(.horizontal, 14).frame(minHeight: 38)
      }
    }
  }
  private func cell(_ r: (String, String)) -> some View { HStack(spacing: 8) { Txt(r.0, .row, T.text).lineLimit(1); Spacer(minLength: 4); Txt(r.1, .row, T.text2).fixedSize() }.frame(maxWidth: .infinity).accessibilityElement(children: .combine) }
}
