import OracleCore
import OracleKit
import SwiftUI

/// search in the open chat: the newest match first, Return goes further up
struct FindBar: View {
  @Bindable var nav: Nav
  let c: Conversation
  var body: some View {
    let n = nav.hits.count, words = !(nav.find ?? "").trimmingCharacters(in: .whitespaces).isEmpty
    HStack(spacing: 4) {
      Image(systemName: "magnifyingglass").font(.system(size: 13)).foregroundStyle(T.text3)
      KeyField(L("ค้นในแชทนี้", "Find in this chat"), text: Binding(get: { nav.find ?? "" }, set: { nav.find = $0 }), size: 13, color: T.text, hint: T.text3) { k in
        switch k {
        case .take, .up: nav.findNext(1)
        case .down: nav.findNext(-1)
        case .escape: nav.escape()
        case .backspaceOnEmpty: return false
        }
        return true
      }.padding(.leading, 2)
      if words {
        Txt(n == 0 ? L("ไม่พบ", "None") : "\(nav.hit + 1)/\(n)", .small, n == 0 ? T.dangerText : T.text3).monospacedDigit().fixedSize()
        // only what is loaded is searched
        if c.hasOlder { Button(L("ค้นเก่ากว่านี้", "Search older")) { nav.store.loadOlder(c.id) }.buttonStyle(SoftButton(height: 24)) }
      }
      IconButton(symbol: "chevron.up", words: L("เก่ากว่า  ⌘G", "Older  ⌘G"), size: 26) { nav.findNext(1) }.disabled(n < 2)
      IconButton(symbol: "chevron.down", words: L("ใหม่กว่า  ⇧⌘G", "Newer  ⇧⌘G"), size: 26) { nav.findNext(-1) }.disabled(n < 2)
      IconButton(symbol: "xmark", words: L("ปิด  Esc", "Close  Esc"), size: 26) { nav.find = nil; nav.focus.take() }
    }.padding(.leading, 12).padding(.trailing, 6).frame(height: 36).raisedCard(18)
  }
}
