import OracleCore
import OracleKit
import SwiftUI

/// find in this chat, in the text field's place: the thumb is there already. The first hit is the newest one.
struct FindBar: View {
  let nav: Nav, c: Conversation
  var body: some View {
    let n = nav.hits.count, typed = nav.find?.isEmpty == false
    VStack(spacing: 0) {
      if typed, c.hasOlder {
        HStack(spacing: 8) {
          Txt(L("ค้นเฉพาะข้อความที่เปิดแล้ว", "Only what is loaded was searched"), .small, T.text2).whole()
          Spacer(minLength: 4)
          Button { nav.findOlder() } label: { Txt(L("ค้นย้อนไปอีก", "Look further back"), .label.weight(.semibold), T.accentText).frame(minHeight: 44).contentShape(Rectangle()) }.buttonStyle(.plain)
        }.padding(.horizontal, 16)
        Hair()
      }
      HStack(spacing: 0) {
        Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .medium)).foregroundStyle(T.text2).padding(.leading, 14).padding(.trailing, 8).accessibilityHidden(true)
        KeyField(L("ค้นในแชทนี้", "Find in this chat"), text: Binding { nav.find ?? "" } set: { nav.find = $0 }, color: T.text, hint: T.text2, keys: key).frame(minHeight: 44)
        if typed { Text(n == 0 ? L("ไม่พบ", "None") : "\(nav.hit + 1) / \(n)").role(.small).monospacedDigit().foregroundStyle(T.text2).fixedSize().padding(.horizontal, 6).accessibilityLabel(n == 0 ? L("ไม่พบ", "Nothing found") : L("ที่ \(nav.hit + 1) จาก \(n)", "\(nav.hit + 1) of \(n)")) }
        tool("chevron.up", L("ขึ้นไปอีก", "Further up"), n > 1) { nav.findNext(1) }
        tool("chevron.down", L("ลงมา", "Further down"), n > 1) { nav.findNext(-1) }
        RoundButton("xmark", L("ปิดการค้น", "Close search"), size: 32) { nav.find = nil }
      }.padding(4)
    }
    .fieldShape()
  }
  private func tool(_ symbol: String, _ words: String, _ on: Bool, _ run: @escaping () -> Void) -> some View {
    Button(action: run) { Image(systemName: symbol).font(.system(size: 17, weight: .medium)).foregroundStyle(T.text).opacity(on ? 1 : 0.35).frame(width: 40, height: 44).contentShape(Rectangle()) }.buttonStyle(Press(shape: Circle())).disabled(!on).accessibilityLabel(words)
  }
  private func key(_ k: KeyField.Key) -> Bool {
    switch k {
    case .take, .up: nav.findNext(1)
    case .down: nav.findNext(-1)
    case .escape: nav.find = nil
    case .backspaceOnEmpty: return false
    }
    return true
  }
}
