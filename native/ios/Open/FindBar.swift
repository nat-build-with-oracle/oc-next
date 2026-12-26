import OracleCore
import OracleKit
import SwiftUI

/// search in the open chat: the newest match first, the arrows go on
struct FindBar: View {
  let nav: Nav, c: Conversation
  var body: some View {
    let n = nav.hits.count, words = !(nav.find ?? "").trimmingCharacters(in: .whitespaces).isEmpty
    VStack(spacing: 0) {
      HStack(spacing: 0) {
        HStack(spacing: 8) {
          Icon("magnifyingglass", 15, T.text3)
          KeyField(L("ค้นในแชทนี้", "Find in this chat"), text: Binding(get: { nav.find ?? "" }, set: { nav.find = $0 }), size: 16, color: T.text, hint: T.text3) { k in
            switch k {
            case .take, .up: nav.findNext(1)
            case .down: nav.findNext(-1)
            case .escape: nav.escape()
            case .backspaceOnEmpty: return false
            }
            return true
          }
          if words { Txt(n == 0 ? L("ไม่พบ", "None") : "\(nav.hit + 1)/\(n)", .small, n == 0 ? T.dangerText : T.text3).monospacedDigit().fixedSize() }
        }.padding(.leading, 14).padding(.trailing, 12).frame(minHeight: 44).card(R.field)
        IconButton("chevron.up", L("เก่ากว่า", "Older")) { nav.findNext(1) }.disabled(n < 2)
        IconButton("chevron.down", L("ใหม่กว่า", "Newer")) { nav.findNext(-1) }.disabled(n < 2)
        IconButton("xmark", L("ปิดการค้น", "Close the search")) { nav.find = nil; nav.focus.take() }
      }
      // only what is loaded is searched
      if words, c.hasOlder { Button(L("ค้นในข้อความเก่ากว่านี้", "Search older messages")) { nav.findOlder() }.buttonStyle(SoftButton(kind: .plain, height: 36)) }
    }.padding(.leading, 12).padding(.trailing, 4).padding(.bottom, 4)
  }
}
