import OracleCore
import OracleKit
import SwiftUI

/// find in this chat: Return goes to the next one further up, ⇧⌘G back down
struct FindBar: View {
  let nav: Nav, c: Conversation
  var body: some View {
    let n = nav.hits.count, typed = nav.find?.isEmpty == false
    HStack(spacing: 4) {
      Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .medium)).foregroundStyle(T.text2).accessibilityHidden(true)
      KeyField(L("ค้นในแชทนี้", "Find in this chat"), text: Binding(get: { nav.find ?? "" }, set: { nav.find = $0 }), size: 13, color: T.text, hint: T.text2, keys: key).frame(width: 150, height: 22).padding(.leading, 3)
      if typed { Text(n == 0 ? L("ไม่พบ", "None") : "\(nav.hit + 1) / \(n)").font(Role.small.font).monospacedDigit().foregroundStyle(T.text2).fixedSize() }
      if typed, c.hasOlder { Button(L("ค้นย้อนไปอีก", "Look further back")) { nav.store.loadOlder(c.id) }.buttonStyle(Pill(kind: .quiet, height: 24)).help(L("เปิดข้อความเก่ากว่านี้แล้วค้นต่อ", "Open older messages and search them too")) }
      RoundButton(symbol: "chevron.up", words: L("ผลก่อนขึ้นไป ⌘G", "Further up ⌘G"), size: 26) { nav.findNext(1) }.disabled(n < 2)
      RoundButton(symbol: "chevron.down", words: L("ผลถัดลงมา ⇧⌘G", "Further down ⇧⌘G"), size: 26) { nav.findNext(-1) }.disabled(n < 2)
      RoundButton(symbol: "xmark", words: L("ปิด Esc", "Close Esc"), size: 26) { nav.find = nil; nav.focus.take() }
    }
    .padding(.leading, 12).padding(.trailing, 5).frame(height: 38).background(T.sheet, in: .capsule).overlay(Capsule().strokeBorder(T.ink(0.12), lineWidth: 0.5)).shadow(color: Floating.shadow, radius: 8, y: 3)
  }
  private func key(_ k: KeyField.Key) -> Bool {
    switch k {
    case .take, .up: nav.findNext(1); return true
    case .down: nav.findNext(-1); return true
    case .escape: nav.find = nil; nav.focus.take(); return true
    case .backspaceOnEmpty: return false
    }
  }
}
