import OracleCore
import OracleKit
import SwiftUI

/// a few choices side by side, one of them on
struct SettingsChoice<Value: Hashable>: View {
  let picked: Value, all: [(Value, String, Int?)], pick: (Value) -> Void
  var body: some View {
    HStack(spacing: 2) {
      ForEach(all, id: \.0) { v, words, n in
        let on = v == picked
        Button { pick(v) } label: {
          HStack(spacing: 5) {
            Text(words)
            if let n { Text("\(n)").monospacedDigit().foregroundStyle(on ? T.text2 : T.text3) }
          }.font(.system(size: 13, weight: .medium)).foregroundStyle(on ? T.text : T.text2).lineLimit(1).fixedSize().padding(.horizontal, 12).frame(height: 26).contentShape(Capsule())
            .background { if on { Capsule().fill(Color(light: "#FFFFFF", dark: "#3B3B3B")).overlay(Capsule().strokeBorder(T.ink(0.12), lineWidth: 0.5)) } }
        }.buttonStyle(.plain).hand().accessibilityLabel(n.map { "\(words) \($0)" } ?? words).accessibilityAddTraits(on ? .isSelected : [])
      }
    }.padding(2).background(T.ink(0.07), in: .capsule)
  }
}

/// how a chat looks at this text size
struct SettingsSample: View {
  let face: Face?
  var body: some View {
    let role = Role.chat
    VStack(spacing: 8) {
      bubble(L("ที่ปั๊มน้ำดับไหม", "Is the pump off?"), role, face.map { Tint.of($0).bubble } ?? T.inset, mine: true)
      bubble(L("ดับแล้วครับ เปิดใหม่ให้ตอนหกโมงเย็น แล้วจะบอกอีกที", "It is off. I will start it again at six and tell you then."), role, T.card, mine: false)
    }.padding(14).background(T.page, in: .rect(cornerRadius: 12, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(T.ink(0.1), lineWidth: 0.5)).accessibilityElement(children: .combine)
  }
  private func bubble(_ s: String, _ r: Role, _ ground: Color, mine: Bool) -> some View {
    HStack(spacing: 0) {
      if mine { Spacer(minLength: 70) }
      Txt(s, r, T.text).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 14).padding(.vertical, 9).background(ground, in: .rect(cornerRadius: 18, style: .continuous))
      if !mine { Spacer(minLength: 70) }
    }
  }
}

/// the shortcuts worth knowing; the menu bar has them all
struct SettingsKeys: View {
  var body: some View {
    let groups: [(String, [(String, String)])] = [
      (L("ไปไหนมาไหน", "Getting around"), [
        (L("ค้นหา", "Search"), "⌘K"), (L("แชทถัดไปที่รอคุณ", "Next chat that waits for you"), "⇧⌘J"), (L("แชทก่อนหน้า ถัดไป", "Previous, next chat"), "⌥⌘↑ ↓"),
        (L("แชทที่ 1 ถึง 9", "Chat 1 to 9"), "⌘1 … 9"), (L("รายละเอียด", "Details"), "⌘I"), (L("สลับแชทกับหน้าจอเทอร์มินัล", "Chat or terminal screen"), "⇧⌘I"), (L("เปิดแชทในหน้าต่างใหม่", "Chat in its own window"), "⇧⌘O"), (L("ซ่อนหรือแสดงรายชื่อ", "Show or hide the list"), "⌃⌘S"),
      ]),
      (L("ส่งถึงหลายแชท เหมือนในเทอร์มินัล", "Send to several, as in the terminal"), [(L("เลือกว่าจะส่งถึงใคร", "Choose to whom"), "⌘J"), (L("ตัวเดียวกันทุกเครื่อง", "The same oracle on every computer"), "⌘J ⌘J"), (L("ทั้ง session ทุกเครื่อง", "The whole session, everywhere"), "⌘J ⌘J ⌘J"), (L("ตัวหลักกับงานแยก", "With its side jobs"), "⌘L"), (L("บวกเครื่องอื่นด้วย", "And on other computers"), "⌘L ⌘L")]),
      (L("ตอบ oracle", "Answer an oracle"), [(L("อนุญาต", "Allow"), "⌘↩"), (L("อนุญาตเครื่องมือนี้ทั้งแชท", "Allow this tool in this chat"), "⇧⌘↩"), (L("ไม่อนุญาต", "Deny"), "⇧⌘D"), (L("เลือกข้อในเมนู", "Pick from a menu"), "1 … 9"), (L("หยุดคำตอบ", "Stop the answer"), "⌘.")]),
      (L("ในแชท", "In a chat"), [(L("ส่ง", "Send"), "↩"), (L("ขึ้นบรรทัดใหม่", "New line"), "⇧↩"), (L("ค้นในแชทนี้", "Find in this chat"), "⌘F"), (L("ไปที่ช่องพิมพ์", "Go to the text field"), "⌥⌘L"), (L("ไปข้อความล่าสุด", "Newest message"), "⌘↓")]),
    ]
    ForEach(groups, id: \.0) { g in
      VStack(alignment: .leading, spacing: 4) {
        DetailsLabel(g.0)
        DetailsRows(g.1, ground: T.card) { _, k in HStack { Txt(k.0, .body, T.text); Spacer(minLength: 8); Keycap(k.1) }.padding(.horizontal, 14).padding(.vertical, 5).frame(minHeight: 34) }
      }
    }
  }
}
