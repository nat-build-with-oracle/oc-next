import OracleCore
import OracleKit
import SwiftUI

/// ⌘F: a bar under the header. It looks through the messages that are loaded, and says so.
struct FindBar: View {
  @Bindable var nav: Nav
  var body: some View {
    let n = nav.hits.count, words = nav.find ?? ""
    HStack(spacing: 8) {
      Image(systemName: "magnifyingglass").font(.system(size: 13)).foregroundStyle(T.text2)
      KeyField(L("ค้นในข้อความที่โหลดแล้ว", "Search the loaded messages"), text: Binding { nav.find ?? "" } set: { if nav.find != nil { nav.find = $0 } }, size: 14, color: T.text, hint: T.text2) { k in
        switch k { case .take, .up: nav.findNext(1); return true; case .down: nav.findNext(-1); return true; case .escape: return nav.escape(); default: return false }
      }
      if !words.trimmingCharacters(in: .whitespaces).isEmpty { Txt(n == 0 ? L("ไม่พบ", "No match") : "\(min(nav.hit, n - 1) + 1) / \(n)", .small, T.text2).monospacedDigit().fixedSize() }
      IconButton(symbol: "chevron.up", words: L("ก่อนหน้านี้ ⌘G", "Earlier ⌘G"), size: 26) { nav.findNext(1) }.disabled(n == 0)
      IconButton(symbol: "chevron.down", words: L("ถัดลงมา ⇧⌘G", "Later ⇧⌘G"), size: 26) { nav.findNext(-1) }.disabled(n == 0)
      IconButton(symbol: "xmark", words: L("ปิด Esc", "Close Esc"), size: 26) { nav.find = nil; nav.focus.take() }
    }.padding(.leading, 18).padding(.trailing, 12).frame(height: 42).background(T.ink(0.04)).overlay(alignment: .bottom) { Rectangle().fill(T.line).frame(height: 1) }
  }
}
