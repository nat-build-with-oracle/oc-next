import OracleCore
import OracleKit
import SwiftUI

/// language, look, text, notifications, the connection and the shortcuts. Everything applies at once.
struct SettingsView: View {
  enum Tab: CaseIterable { case general, tell, server, keys }
  @State private var tab = Tab.general
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 4) { ForEach(Tab.allCases, id: \.self) { item($0) } }.padding(.horizontal, 16).padding(.vertical, 10).frame(maxWidth: .infinity)
      T.line.frame(height: 1)
      Group {
        switch tab {
        case .general: SettingsGeneral()
        case .tell: SettingsTell()
        case .server: SettingsServer(store: Boot.shared.store)
        case .keys: SettingsKeys()
        }
      }.padding(20).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }.frame(width: 540, height: 500).background(T.page)
  }
  private func item(_ t: Tab) -> some View {
    let (symbol, words) = switch t {
    case .general: ("textformat.size", L("ทั่วไป", "General"))
    case .tell: ("bell", L("แจ้งเตือน", "Notifications"))
    case .server: ("point.3.connected.trianglepath.dotted", L("การเชื่อมต่อ", "Connection"))
    case .keys: ("keyboard", L("ปุ่มลัด", "Shortcuts"))
    }
    return Button { tab = t } label: {
      VStack(spacing: 4) { Image(systemName: symbol).font(.system(size: 16)).foregroundStyle(tab == t ? T.text : T.text2).frame(height: 20); Txt(words, .small.weight(.medium), tab == t ? T.text : T.text2) }.frame(width: 96).frame(minHeight: 52)
        .background { if tab == t { RoundedRectangle(cornerRadius: 10, style: .continuous).fill(T.selected) } }
    }.buttonStyle(SurfacePress(radius: 10)).accessibilityLabel(words).accessibilityAddTraits(tab == t ? .isSelected : [])
  }
}

/// one setting: what it is, a line about it, and the control
struct SettingsRow<Control: View>: View {
  let name: String
  var about: String?
  @ViewBuilder var control: Control
  var body: some View {
    HStack(spacing: 12) {
      VStack(alignment: .leading, spacing: 1) { Txt(name, .button, T.text); if let about { Txt(about, .small, T.text2).fixedSize(horizontal: false, vertical: true) } }
      Spacer(minLength: 8)
      control
    }.padding(.horizontal, 14).padding(.vertical, 8).frame(minHeight: 48)
  }
}

/// a few choices side by side, one is on
struct SettingsChoice<V: Hashable>: View {
  let options: [(V, String)]
  @Binding var value: V
  var body: some View {
    HStack(spacing: 2) {
      ForEach(options, id: \.0) { v, words in
        Button { value = v } label: { Txt(words, .button, v == value ? T.text : T.text2).padding(.horizontal, 13).frame(minHeight: 28).background { if v == value { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(T.selected) } } }
          .buttonStyle(SurfacePress(radius: 8)).accessibilityAddTraits(v == value ? .isSelected : [])
      }
    }.padding(2).background(T.ink(0.05), in: .rect(cornerRadius: 10, style: .continuous)).fixedSize()
  }
}

private struct SettingsGeneral: View {
  @Bindable private var p = Prefs.shared
  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      SurfaceBox {
        SettingsRow(name: L("ภาษา", "Language")) { SettingsChoice(options: [(.th, "ไทย"), (.en, "English")], value: $p.lang) }
        SettingsRow(name: L("หน้าจอ", "Appearance")) { SettingsChoice(options: [(.auto, L("ตามเครื่อง", "Automatic")), (.light, L("สว่าง", "Light")), (.dark, L("มืด", "Dark"))], value: $p.look) }
        SettingsRow(name: L("ขนาดตัวหนังสือ", "Text size"), about: L("ในข้อความและช่องพิมพ์  ⌘+ ⌘−", "In messages and the text field  ⌘+ ⌘−")) { SettingsChoice(options: [(.small, L("เล็ก", "Small")), (.normal, L("ปกติ", "Normal")), (.large, L("ใหญ่", "Large"))], value: $p.textSize) }
      }
      VStack(alignment: .leading, spacing: 6) {
        SurfaceTitle(L("ตัวอย่าง", "Sample"))
        VStack(spacing: 10) {
          bubble(L("พรุ่งนี้แดดดีไหม", "Will it be sunny tomorrow?"), T.ownBubble, T.ownText).frame(maxWidth: .infinity, alignment: .trailing)
          bubble(L("แดดดีทั้งวันครับ น่าจะผลิตไฟได้ราว 30 kWh มากกว่าวันนี้เล็กน้อย", "Sunny all day. It should make about 30 kWh, a little more than today."), T.bubble, T.text).frame(maxWidth: .infinity, alignment: .leading)
        }.padding(16).background(T.page, in: .rect(cornerRadius: 12, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(T.line, lineWidth: 1))
      }
    }
  }
  private func bubble(_ s: String, _ ground: Color, _ ink: Color) -> some View { Txt(s, .chat, ink).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 15).padding(.vertical, 10).background(ground, in: .rect(cornerRadius: 22, style: .continuous)).frame(maxWidth: 360, alignment: ground == T.bubble ? .leading : .trailing) }
}

private struct SettingsTell: View {
  @Bindable private var p = Prefs.shared
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      SurfaceBox {
        row(L("เมื่อมีเรื่องรอคุณ", "When something waits for you"), L("ขออนุญาต หรือให้เลือก ตอบได้จากการแจ้งเตือน", "A permission or a choice. You can answer in the notice."), $p.tellNeeds)
        row(L("เมื่อมีคำตอบใหม่", "When an answer is ready"), L("เฉพาะแชทที่ไม่ได้เปิดดูอยู่ และไม่ได้ปิดเสียง", "Only for chats you are not looking at and did not mute"), $p.tellAnswers)
        row(L("มีเสียง", "Play a sound"), nil, $p.sound)
      }
      Txt(L("ถ้าไม่เห็นการแจ้งเตือน ให้เปิดใน การตั้งค่าระบบ > การแจ้งเตือน", "No notices at all? Turn them on in System Settings > Notifications."), .small, T.text2).padding(.horizontal, 4)
    }
  }
  private func row(_ name: String, _ about: String?, _ on: Binding<Bool>) -> some View { SettingsRow(name: name, about: about) { Toggle("", isOn: on).toggleStyle(.switch).labelsHidden().tint(T.accent).hand().accessibilityLabel(name) } }
}
