import OracleCore
import OracleKit
import SwiftUI

/// one page, everything applies at once: the computer it talks to, how it looks, when it calls
struct SettingsView: View {
  let nav: Nav
  var close: (() -> Void)?
  @Bindable private var prefs = Prefs.shared
  @Environment(\.scenePhase) private var phase
  var body: some View {
    NavigationStack {
      ScrollView {
        TwoSides {
          Part(L("คอมที่คุยอยู่", "Your computer")) { Computer(store: nav.store) }
          Part(L("หน้าตา", "Look")) {
            Fact(label: L("ภาษา", "Language"), symbol: "globe") { Choice(value: $prefs.lang, all: [(.th, "ไทย"), (.en, "English")]) }
            Fact(label: L("หน้าจอ", "Appearance"), symbol: "circle.lefthalf.filled") { Choice(value: $prefs.look, all: [(.auto, L("ตามเครื่อง", "Auto")), (.light, L("สว่าง", "Light")), (.dark, L("มืด", "Dark"))]) }
            Fact(label: L("ขนาดข้อความ", "Text size"), symbol: "textformat.size") { Choice(value: $prefs.textSize, all: [(.small, L("เล็ก", "Small")), (.normal, L("ปกติ", "Normal")), (.large, L("ใหญ่", "Large"))]) }
            sample
          }
        } second: {
          notifications
          if ComposerFocus.hasKeys { Part(L("คีย์ลัดที่ใช้บ่อย", "Keys worth knowing")) { ForEach(Self.keys, id: \.0) { k, th, en in Fact(label: L(th, en), symbol: "keyboard") { Txt(k, .preview.weight(.medium), T.text2) } } } }
          Txt("Oracle Open \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")", .small, T.text3).frame(maxWidth: .infinity)
        }
      }
      .background(T.page).navigationTitle(L("ตั้งค่า", "Settings")).navigationBarTitleDisplayMode(close == nil ? .large : .inline).closes(close)
      .task(id: phase) { await Notices.shared.look() }
    }
  }
  /// the return sign with the mark for "as a letter": iOS draws it as a blue emoji otherwise
  private static let keys = [
    ("⌘K", "ค้นหาและสั่งงาน", "Search and commands"), ("⌘J", "ไปแชทที่รอคุณ", "Next chat that waits"),
    ("⌘↩\u{FE0E}", "อนุญาต", "Allow"), ("⇧⌘D", "ไม่อนุญาต", "Deny"), ("⌘.", "หยุดคำตอบ", "Stop the answer"),
    ("⌘N", "แชทใหม่", "New chat"), ("⌘T", "เรื่องใหม่", "New topic"), ("⌘F", "ค้นในแชทนี้", "Find in this chat"),
    ("⌘I", "รายละเอียดของแชท", "Details of the chat"), ("⌘1…9", "ไปแชทที่ 1 ถึง 9", "Chat 1 to 9"),
  ]
  /// two bubbles in the size just chosen
  private var sample: some View {
    let own = RGB("#2F6F6A")
    return VStack(spacing: 4) {
      Txt(L("ค่าไฟเดือนนี้เท่าไหร่", "How much is this month’s bill?"), .chat, own.text.color).padding(.horizontal, 14).padding(.vertical, 8).background(own.color, in: BubbleShape(mine: true, first: true, last: true)).frame(maxWidth: .infinity, alignment: .trailing)
      Txt(L("ข้อความจะใหญ่เท่านี้", "Messages will be this big"), .chat, T.text).padding(.horizontal, 14).padding(.vertical, 8).background(T.bubble, in: BubbleShape(mine: false, first: true, last: true)).frame(maxWidth: .infinity, alignment: .leading)
    }.padding(14).background(T.page).accessibilityElement(children: .combine).accessibilityLabel(L("ตัวอย่างขนาดตัวหนังสือ", "Text size sample"))
  }
  private var notifications: some View {
    VStack(alignment: .leading, spacing: 8) {
      Part(L("การแจ้งเตือน", "Notifications")) {
        // without iOS's leave the switches below do nothing
        if let t = Notices.shared.trouble { TroubleRow(trouble: t) }
        SwitchRow(label: L("เมื่อมีอะไรรอคุณ", "When something waits for you"), symbol: "hand.raised", more: L("ขออนุญาต หรือให้เลือก ตอบจากการแจ้งเตือนได้เลย", "A request or a choice; answer it right in the notification"), isOn: $prefs.tellNeeds)
        SwitchRow(label: L("เมื่อตอบเสร็จ", "When an answer is ready"), symbol: "text.bubble", more: L("เฉพาะแชทที่ไม่ได้เปิดดูอยู่ และไม่ได้ปิดเสียง", "Only for chats you are not looking at and have not muted"), isOn: $prefs.tellAnswers)
        SwitchRow(label: L("มีเสียงด้วย", "Play a sound"), symbol: "speaker.wave.2", isOn: $prefs.sound)
      }
      // what it cannot do, said where one would look for it
      Txt(L("ปิดแอปไปแล้วราวครึ่งนาทีแรกยังเตือนได้ หลังจากนั้น purrbot ปลุกโทรศัพท์ไม่ได้ เปิดแอปอีกครั้งจะเห็นทุกอย่างที่พลาดไป",
            "For about half a minute after you leave the app you are still told. Later purrbot cannot wake your phone; open the app and everything you missed is there."),
          .small, T.text3).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 16)
    }
  }
}

/// connected or not, to which computer, and the way to another one
private struct Computer: View {
  let store: OracleStore
  @State private var leaves = false
  var body: some View {
    let boot = Boot.shared, name = boot?.server?.name ?? "purrbot", demo = boot?.isDemo == true
    HStack(spacing: 12) {
      Sign(symbol: demo ? "theatermasks.fill" : "desktopcomputer", tint: tint, ink: ink, size: 44)
      VStack(alignment: .leading, spacing: 0) {
        Txt(demo ? L("แชทตัวอย่าง", "Made-up chats") : name, .name, T.text)
        HStack(alignment: .firstTextBaseline, spacing: 6) { if store.connection == .connecting { SpinArc(T.text3).frame(width: 12, height: 12) } else { Circle().fill(tint).frame(width: 8, height: 8) }; Txt(state(demo), .about, T.text2) }
        if let a = boot?.server?.address.host() { Txt(a, .small, T.text3).lineLimit(1).truncationMode(.middle) }
      }.fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
    }.padding(.horizontal, 14).padding(.vertical, 12).accessibilityElement(children: .combine)
    if let t = LineTrouble.now(store) { TroubleRow(trouble: t) }
    else if !demo { DoRow(label: L("ต่อใหม่", "Reconnect"), symbol: "arrow.clockwise") { store.reconnect() } }
    DoRow(label: demo ? L("เชื่อมกับคอมของคุณ", "Connect your computer") : L("ใช้คอมเครื่องอื่น", "Use another computer"), symbol: "qrcode.viewfinder", opens: true) { if demo { boot?.leave() } else { leaves = true } }
      .confirmationDialog(L("เลิกใช้ \(name) บนเครื่องนี้?", "Stop using \(name) here?"), isPresented: $leaves, titleVisibility: .visible) {
        Button(L("ไปต่อคอมเครื่องอื่น", "Connect another computer")) { boot?.leave() }
        Button(L("ยกเลิก", "Cancel"), role: .cancel) {}
      } message: { Text(L("แชททั้งหมดยังอยู่บน \(name) กลับมาจับคู่ใหม่ได้ทุกเมื่อ", "Every chat stays on \(name). You can pair again at any time.")) }
  }
  private var tint: Color { switch store.connection { case .online: T.success; case .connecting: T.text3; case .offline: T.danger } }
  private var ink: Color { switch store.connection { case .online: T.success; case .connecting: T.text2; case .offline: T.dangerText } }
  private func state(_ demo: Bool) -> String {
    switch store.connection {
    case .online: demo ? L("ลองเล่นได้ทุกอย่าง ไม่มีอะไรออกจากเครื่องนี้", "Try everything; nothing leaves this device") : L("เชื่อมต่ออยู่", "Connected")
    case .connecting: L("กำลังต่อ", "Connecting")
    case .offline: L("ต่อไม่ได้", "Not connected")
    }
  }
}

/// what keeps it from working, and the one button that helps
private struct TroubleRow: View {
  let trouble: LineTrouble
  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      Icon(trouble.symbol, 16, T.needsText).frame(minWidth: 24).padding(.top, 3)
      VStack(alignment: .leading, spacing: 6) { Txt(trouble.words, .body, T.text).fixedSize(horizontal: false, vertical: true); Button(trouble.button, action: trouble.run).buttonStyle(SoftButton(height: 36)) }
    }.padding(.horizontal, 16).padding(.vertical, 12)
  }
}
