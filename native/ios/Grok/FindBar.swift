import OracleCore
import OracleKit
import SwiftUI

/// find in the open chat. It takes the text field's place, so the words and the arrows lie under the thumb
struct FindBar: View {
  let nav: Nav
  var body: some View {
    let n = nav.hits.count, words = (nav.find ?? "").trimmingCharacters(in: .whitespaces)
    VStack(spacing: 8) {
      // at the first match of what is on the page, or without one: how far one looked, and the way on
      if !words.isEmpty, nav.hit >= n - 1, let c = nav.conversation, c.hasOlder {
        Told(symbol: "clock.arrow.circlepath", words: L("ค้น \(c.messages.count) ข้อความล่าสุดแล้ว", "Searched the last \(c.messages.count) messages"), color: T.text2) { Button(L("ค้นต่อ", "Further")) { nav.findOlder() }.buttonStyle(Capsuled()) }.padding(.leading, 12)
      }
      field(n, words)
    }.padding(.horizontal, 12).readingWidth(720 + 24).padding(.vertical, 8)
  }
  private func field(_ n: Int, _ words: String) -> some View {
    HStack(spacing: 0) {
      HStack(spacing: 8) {
        Sign("magnifyingglass", 16, T.text2)
        KeyField(L("ค้นในแชทนี้", "Find in this chat"), text: Binding { nav.find ?? "" } set: { if nav.find != nil { nav.find = $0 } }, color: T.text, hint: T.text2) { k in
          switch k { case .take, .up: nav.findNext(1); return true; case .down: nav.findNext(-1); return true; case .escape: return nav.escape(); default: return false }
        }
        if !words.isEmpty { Txt(n == 0 ? L("ไม่พบ", "None") : "\(min(nav.hit, n - 1) + 1)/\(n)", .small, T.text2).monospacedDigit().fixedSize().accessibilityLabel(n == 0 ? L("ไม่พบ", "No match") : L("ที่ \(min(nav.hit, n - 1) + 1) จาก \(n)", "\(min(nav.hit, n - 1) + 1) of \(n)")) }
      }.padding(.leading, 18)
      IconKey("chevron.up", L("ก่อนหน้านี้", "Earlier"), color: T.text) { nav.findNext(1) }.disabled(n < 2)
      IconKey("chevron.down", L("หลังจากนี้", "Later"), color: T.text) { nav.findNext(-1) }.disabled(n < 2)
      IconKey("xmark", L("ปิดการค้น", "Close the search"), size: 15, color: T.text) { nav.find = nil }.mark(.close)
    }
    .padding(5).background(T.field, in: .rect(cornerRadius: 27, style: .continuous))
  }
}
