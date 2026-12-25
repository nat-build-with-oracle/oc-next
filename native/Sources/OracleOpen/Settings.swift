import OracleCore
import OracleKit
import SwiftUI

/// ⌘, : one page, everything applies at once
struct SettingsView: View {
  @Bindable private var prefs = Prefs.shared
  private var store: OracleStore { Boot.shared.store }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        part(L("หน้าตา", "Look")) {
          Fact(label: L("ภาษา", "Language"), symbol: "globe") { Choice(value: $prefs.lang, all: [(.th, "ไทย"), (.en, "English")]) }
          Fact(label: L("ความสว่าง", "Appearance"), symbol: "circle.lefthalf.filled") { Choice(value: $prefs.look, all: [(.auto, L("ตามเครื่อง", "Automatic")), (.light, L("สว่าง", "Light")), (.dark, L("มืด", "Dark"))]) }
          Fact(label: L("ขนาดตัวหนังสือ", "Text size"), symbol: "textformat.size") { Choice(value: $prefs.textSize, all: [(.small, L("เล็ก", "Small")), (.normal, L("ปกติ", "Normal")), (.large, L("ใหญ่", "Large"))]) }
          sample
        }
        part(L("การแจ้งเตือน", "Notifications")) {
          toggle(L("เมื่อมีอะไรรอคุณ", "When something waits for you"), L("ขออนุญาต หรือให้เลือก ตอบจากการแจ้งเตือนได้เลย", "A request or a choice; you can answer in the notification"), "hand.raised", $prefs.tellNeeds)
          toggle(L("เมื่อตอบเสร็จ", "When an answer is ready"), L("เฉพาะแชทที่ไม่ได้เปิดดูอยู่ และไม่ได้ปิดเสียง", "Only for chats you are not looking at and have not muted"), "text.bubble", $prefs.tellAnswers)
          toggle(L("มีเสียงด้วย", "Play a sound"), nil, "speaker.wave.2", $prefs.sound)
          FactButton(label: L("สิทธิ์แจ้งเตือนของ Mac", "Notification permission on this Mac"), symbol: "gearshape", hint: L("เปิดการตั้งค่าระบบ", "Open System Settings")) { if let u = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") { Mac.open(u) } }
        }
        part(L("การเชื่อมต่อ", "Connection")) { connection }
        part(L("คีย์ลัดที่ใช้บ่อย", "Shortcuts worth knowing")) { ForEach(Self.keys, id: \.0) { k, th, en in Fact(label: L(th, en)) { KeyCap(k) } } }
      }.padding(20)
    }
    .scrollIndicators(.never)
    .frame(minWidth: 340, idealWidth: 560, maxWidth: 560, minHeight: 360, idealHeight: 680, maxHeight: 900).background(T.page)
    .navigationTitle(L("ตั้งค่า", "Settings"))
  }

  static let keys = [("⌘K", "ค้นหาและสั่งงานทุกอย่าง", "Search and do anything"), ("⌘J", "ไปแชทที่รอคุณ", "Go to the next chat that waits"), ("⌘↩", "อนุญาต", "Allow"), ("⇧⌘D", "ไม่อนุญาต", "Deny"), ("⌘.", "หยุดคำตอบ", "Stop the answer"), ("⌘N", "แชทใหม่", "New chat"), ("⌘T", "เรื่องใหม่กับ oracle นี้", "New topic with this oracle"), ("⇧⌘T", "มอบงานใหม่", "New task"), ("⇧⌘I", "ทุกอย่างที่รอคุณ", "Everything that waits for you"), ("⌘I", "รายละเอียดของแชท", "Details of the chat"), ("⌘1…9", "ไปแชทที่ 1 ถึง 9", "Go to chat 1 to 9")]

  private func part<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View { VStack(alignment: .leading, spacing: 6) { FactsHead(title: title); Facts { content() } } }
  private func toggle(_ label: String, _ more: String?, _ symbol: String, _ on: Binding<Bool>) -> some View {
    HStack(spacing: 8) {
      Image(systemName: symbol).font(.system(size: 13)).foregroundStyle(T.text3).frame(width: 18).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 0) { Txt(label, .preview, T.text2); if let more { Txt(more, .small, T.text3).fixedSize(horizontal: false, vertical: true) } }
      Spacer(minLength: 8)
      Toggle("", isOn: on).labelsHidden().toggleStyle(GreenSwitch()).accessibilityLabel(label).hand()
    }.padding(.horizontal, 12).padding(.vertical, 8)
  }
  /// two bubbles in the size just chosen
  private var sample: some View {
    let own = RGB("#2F6F6A")
    return VStack(spacing: 6) {
      Txt(L("ค่าไฟเดือนนี้เท่าไหร่", "How much is this month’s bill?"), .chat, own.text.color).padding(.horizontal, 12).padding(.vertical, 7).background(own.color, in: .rect(cornerRadius: 18, style: .continuous)).frame(maxWidth: .infinity, alignment: .trailing)
      Txt(L("ตัวหนังสือในแชทจะใหญ่เท่านี้", "Messages will be this big"), .chat, T.text).padding(.horizontal, 12).padding(.vertical, 7).background(T.bubble, in: .rect(cornerRadius: 18, style: .continuous)).frame(maxWidth: .infinity, alignment: .leading)
    }.padding(12).accessibilityElement(children: .combine).accessibilityLabel(L("ตัวอย่างขนาดตัวหนังสือ", "Text size sample"))
  }
  @ViewBuilder private var connection: some View {
    let (colour, title, more): (Color, String, String) = switch store.connection {
    case .online: (T.success, L("ต่อกับ purrbot อยู่", "Connected to purrbot"), L("ข้อความและสถานะเข้ามาทันที", "Messages and states arrive at once"))
    case .connecting: (T.needs, L("กำลังต่อกับ purrbot", "Connecting to purrbot"), "")
    case .offline(let why): (T.danger, L("ต่อกับ purrbot ไม่ได้", "No connection to purrbot"), [L("ดูว่า purrbot เปิดอยู่ แอปจะต่อให้เองเรื่อย ๆ", "Check that purrbot is running. The app keeps trying."), why].filter { !$0.isEmpty }.joined(separator: "\n"))
    }
    HStack(spacing: 10) {
      if store.connection == .connecting { SpinArc(T.needsText).frame(width: 12, height: 12).frame(width: 18) } else { Circle().fill(colour).frame(width: 9, height: 9).frame(width: 18) }
      VStack(alignment: .leading, spacing: 0) { Txt(title, Role.preview.weight(.medium), T.text); if !more.isEmpty { Txt(more, .small, T.text3).fixedSize(horizontal: false, vertical: true) } }
      Spacer(minLength: 8)
      if store.connection != .connecting { Button(L("ต่อใหม่", "Reconnect")) { store.reconnect() }.buttonStyle(SoftButton(kind: store.connection.isOnline ? .soft : .primary, height: 28)) }
    }.padding(.horizontal, 12).padding(.vertical, 10)
  }
}

/// one of a few: the chosen one is filled
struct Choice<V: Hashable>: View {
  @Binding var value: V
  let all: [(V, String)]
  var body: some View {
    HStack(spacing: 0) {
      ForEach(all, id: \.0) { v, words in Button(words) { value = v }.buttonStyle(SoftButton(kind: v == value ? .soft : .plain, height: 28)).accessibilityAddTraits(v == value ? .isSelected : []) }
    }.background(T.ink(0.05), in: .capsule)
  }
}
