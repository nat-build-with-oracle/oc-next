import OracleCore
import OracleKit
import SwiftUI

/// language, look, text, notifications, and which computer this device talks to. Everything applies at once.
struct SettingsView: View {
  let nav: Nav
  @Bindable private var p = Prefs.shared
  @Environment(\.scenePhase) private var phase
  var body: some View {
    Sheeted(L("ตั้งค่า", "Settings"), close: { nav.closeLayers() }) {
      SheetPage {
        SettingsServer(store: nav.store)
        SheetPart(L("หน้าจอ", "Display")) {
          choice(L("ภาษา", "Language")) { Choice(options: [(Lang.th, "ไทย"), (.en, "English")], value: $p.lang) }
          choice(L("สว่างหรือมืด", "Appearance")) { Choice(options: [(Look.auto, L("ตามเครื่อง", "Automatic")), (.light, L("สว่าง", "Light")), (.dark, L("มืด", "Dark"))], value: $p.look) }
          VStack(alignment: .leading, spacing: 4) {
            choice(L("ขนาดตัวหนังสือในแชท", "Text size in chats")) { Choice(options: [(TextSize.small, L("เล็ก", "Small")), (.normal, L("ปกติ", "Normal")), (.large, L("ใหญ่", "Large"))], value: $p.textSize) }
            Txt(L("แดดดีทั้งวันครับ น่าจะผลิตไฟได้ราว 30 kWh", "Sunny all day. It should make about 30 kWh."), .chat, T.text2).moves(.easeOut(duration: 0.15), p.textSize)
          }
        }
        VStack(alignment: .leading, spacing: 8) {
          SheetPart(L("แจ้งเตือน", "Notifications")) {
            if let t = Notices.shared.trouble { TroubleRow(trouble: t).padding(.vertical, 12) }
            toggle(L("เมื่อมีเรื่องรอคุณ", "When something waits for you"), L("ขออนุญาต หรือให้เลือก ตอบได้จากการแจ้งเตือน", "A permission or a choice. You can answer in the notice."), $p.tellNeeds)
            toggle(L("เมื่อมีคำตอบใหม่", "When an answer is ready"), L("เฉพาะแชทที่ไม่ได้เปิดดูอยู่ และไม่ได้ปิดเสียง", "Only for chats you are not looking at and did not mute"), $p.tellAnswers)
            toggle(L("มีเสียง", "Play a sound"), nil, $p.sound)
          }
          Txt(L("แจ้งได้ตอนที่แอปเปิดอยู่ และราวครึ่งนาทีหลังออกจากแอป หลังจากนั้น purrbot ปลุกเครื่องนี้ไม่ได้ เรื่องที่พลาดไปจะรออยู่เมื่อเปิดแอปอีกครั้ง", "They arrive while the app is open and for about half a minute after you leave it. Later purrbot cannot wake this device; what you missed waits here when you come back."), .small, T.text2).fixedSize(horizontal: false, vertical: true)
        }
      }
    }.task(id: phase) { await Notices.shared.look() }
  }
  /// the name over its choices, and beside them where a sheet is wide: there the next part of the page still shows at its lower edge
  private func choice<C: View>(_ name: String, @ViewBuilder _ control: () -> C) -> some View {
    let control = control(), name = Txt(name, .row, T.text)
    return ViewThatFits(in: .horizontal) {
      HStack(spacing: 24) { name.fixedSize(); Spacer(minLength: 0); control.frame(width: 340) }
      VStack(alignment: .leading, spacing: 10) { name; control }
    }.padding(.vertical, 14)
  }
  private func toggle(_ name: String, _ about: String?, _ on: Binding<Bool>) -> some View {
    Toggle(isOn: on) { VStack(alignment: .leading, spacing: 0) { Txt(name, .row, T.text); if let about { Txt(about, .preview, T.text2).fixedSize(horizontal: false, vertical: true) } } }.tint(T.accent).padding(.vertical, 10).frame(minHeight: 52)
  }
}

/// the computer this device talks to: is it there, try again, or go to another one
private struct SettingsServer: View {
  let store: OracleStore
  @State private var leaving = false
  var body: some View {
    let boot: Boot = Boot.shared, name = boot.server?.name ?? L("ตัวอย่างในเครื่องนี้", "Sample chats on this device"), trouble = LineTrouble.now(store)
    let (words, symbol): (String, String) = switch store.connection {
    case .online: (boot.isDemo ? L("ข้อมูลสมมติ ไม่มีอะไรออกจากเครื่อง", "Made up. Nothing leaves this device") : L("เชื่อมต่อแล้ว", "Connected"), "checkmark.circle")
    case .connecting: (L("กำลังเชื่อมต่อ", "Connecting"), "ellipsis.circle")
    case .offline: (trouble?.words ?? "", trouble?.symbol ?? "wifi.slash")
    }
    SheetPart(L("คอมพิวเตอร์", "Computer")) {
      Pair(spacing: 12) {
        HStack(alignment: .top, spacing: 12) {
          Group { if store.connection == .connecting { SpinArc(T.text2, width: 2).frame(width: 16, height: 16) } else { Sign(symbol, 18, trouble == nil ? T.text2 : T.danger) } }.slot(28, 24)
          VStack(alignment: .leading, spacing: 0) {
            Txt(name, .row.weight(.medium), T.text)
            Txt(words, .preview, T.text2).fixedSize(horizontal: false, vertical: true)
            if let a = boot.server?.address { Txt(a.absoluteString, .small, T.text2).lineLimit(2).truncationMode(.middle) }
          }
        }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
        if let trouble { Button(trouble.button, action: trouble.run).buttonStyle(Capsuled()) }
      }.padding(.vertical, 12)
      if leaving {
        VStack(alignment: .leading, spacing: 10) {
          Txt(L("แชททั้งหมดยังอยู่บนคอมเครื่องนั้น จะกลับมาต้องจับคู่ใหม่", "All chats stay on that computer. To come back you pair again."), .preview, T.text).fixedSize(horizontal: false, vertical: true)
          Keys { Button(L("อยู่ต่อ", "Stay")) { leaving = false }.buttonStyle(Capsuled()); Button(L("เปลี่ยนเครื่อง", "Change")) { boot.leave() }.buttonStyle(Capsuled(kind: .main)) }
        }.padding(.vertical, 14)
      } else { ActLine(boot.isDemo ? L("ต่อกับคอมของคุณ", "Connect to your computer") : L("ใช้คอมเครื่องอื่น", "Another computer"), "qrcode.viewfinder") { if boot.isDemo { boot.leave() } else { leaving = true } } }
    }
  }
}
