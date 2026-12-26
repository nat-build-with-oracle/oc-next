import OracleCore
import OracleKit
import SwiftUI

/// the settings: which computer this is, then language, look and size, then what it may tell. Everything works at once.
struct SettingsView: View {
  @Bindable private var p = Prefs.shared
  private var store: OracleStore { Boot.shared.store }
  private var notices: Notices { .shared }
  @State private var leaves = false
  @Environment(\.openURL) private var openURL
  @Environment(\.scenePhase) private var phase
  var body: some View {
    PaperPage(L("ตั้งค่า", "Settings")) {
      computer
      PaperBlock {
        choice(L("ภาษา", "Language"), $p.lang, [(.th, "ไทย"), (.en, "English")])
        choice(L("หน้าจอ", "Appearance"), $p.look, [(.auto, L("ตามเครื่อง", "Automatic")), (.light, L("สว่าง", "Light")), (.dark, L("มืด", "Dark"))])
        choice(L("ขนาดตัวหนังสือในแชท", "Text size in chats"), $p.textSize, [(.small, L("เล็ก", "Small")), (.normal, L("ปกติ", "Normal")), (.large, L("ใหญ่", "Large"))])
        Sample(face: store.oracles.first?.face)
      }
      PaperBlock(L("การแจ้งเตือน", "Notifications"), note: L("แจ้งได้ขณะที่แอปเปิดอยู่ และราวครึ่งนาทีหลังออกจากแอป หลังจากนั้น iOS ให้แอปหลับ คำตอบที่มาทีหลังจะเห็นเมื่อเปิดแอปอีกครั้ง", "They come while the app is open and for about half a minute after you leave it. Then iOS puts the app to sleep, and you see later answers when you open it again.")) {
        if let t = notices.trouble { silent(t) }
        toggle(L("เมื่อ oracle รอคุณตอบ", "When an oracle waits for you"), L("อนุญาตหรือเลือกได้จากการแจ้งเตือนเลย", "Answer it right from the notification"), $p.tellNeeds)
        toggle(L("เมื่อตอบเสร็จ", "When an answer is ready"), L("ยกเว้นแชทที่ปิดเสียงไว้", "Not from chats you muted"), $p.tellAnswers)
        toggle(L("มีเสียง", "With a sound"), nil, $p.sound)
        if notices.trouble == nil { PaperButton("bell.badge", L("เปิดการตั้งค่าของ iOS", "Open the iOS settings"), goes: true) { if let u = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(u) } } }
      }
      if ComposerFocus.hasKeys { Shortcuts() }
    }
    // also when one comes back from the iOS settings
    .task(id: phase) { await notices.look() }
  }
  /// while iOS keeps the app quiet the switches change nothing: that is said first, with the one thing that helps
  private func silent(_ t: LineTrouble) -> some View {
    Button(action: t.run) {
      HStack(spacing: 12) {
        Image(systemName: t.symbol).sign(17).foregroundStyle(T.needs).frame(minWidth: 28).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 1) { Txt(t.words, .body, T.text).whole(); Txt(t.button, .label.weight(.semibold), T.accentText).whole() }.multilineTextAlignment(.leading)
        Spacer(minLength: 0)
        Chevron(open: false)
      }.padding(.horizontal, 16).padding(.vertical, 10).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
    }.buttonStyle(Press(shape: Rectangle()))
  }

  // ── the computer ──
  @ViewBuilder private var computer: some View {
    let (words, ink): (String, Color) = switch store.connection {
    case .online: (L("ต่ออยู่", "Connected"), T.success)
    case .connecting: (L("กำลังต่อ", "Connecting"), T.text2)
    case .offline: (L("ต่อไม่ติด กำลังลองใหม่ให้เอง", "Not connected. It keeps trying."), T.needs)
    }
    PaperBlock(L("คอมพิวเตอร์", "Computer")) {
      HStack(spacing: 14) {
        Image(systemName: store.isDemo ? "theatermasks" : "desktopcomputer").font(.system(size: 20, weight: .medium)).foregroundStyle(T.text).frame(width: 44, height: 44).background(T.ink(0.06), in: .circle).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 1) {
          Txt(store.isDemo ? L("แชทตัวอย่าง", "Sample chats") : Boot.shared.server?.name ?? "purrbot", .name, T.text).whole()
          if let a = Boot.shared.server?.address.absoluteString { Txt(a, .small, T.text2).lineLimit(2) }
          if store.isDemo { Txt(L("แต่งขึ้นเพื่อลองใช้ ไม่มีอะไรออกจากเครื่องนี้", "Made up, to try the app. Nothing leaves this device."), .small, T.text2).whole() }
          else { HStack(spacing: 6) { Circle().fill(ink).frame(width: 8, height: 8).accessibilityHidden(true); Txt(words, .small.weight(.medium), ink).whole() }.padding(.top, 2) }
        }
        Spacer(minLength: 0)
      }.padding(.horizontal, 16).padding(.vertical, 14).accessibilityElement(children: .combine)
      if case .offline = store.connection { PaperButton("arrow.clockwise", L("ลองต่อตอนนี้", "Try now")) { store.reconnect() } }
      PaperButton("arrow.left.arrow.right", store.isDemo ? L("ต่อกับคอมของคุณ", "Connect to your computer") : L("ใช้คอมเครื่องอื่น", "Use another computer")) { if store.isDemo { Boot.shared.leave() } else { leaves = true } }
        .confirmationDialog(L("ออกจาก \(Boot.shared.server?.name ?? "purrbot")?", "Leave \(Boot.shared.server?.name ?? "purrbot")?"), isPresented: $leaves, titleVisibility: .visible) { Button(L("ใช้คอมเครื่องอื่น", "Use another computer")) { Boot.shared.leave() } } message: { Text(L("แชทยังอยู่บนคอม ต่อกลับได้ทุกเมื่อ", "The chats stay on the computer. You can come back any time.")) }
    }
  }

  private func choice<V: Hashable>(_ name: String, _ value: Binding<V>, _ all: [(V, String)]) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      Txt(name, .body, T.text).whole()
      ChoiceRow(picked: value, all: all)
    }.padding(.horizontal, 16).padding(.vertical, 14).accessibilityElement(children: .contain).accessibilityLabel(name)
  }
  private func toggle(_ name: String, _ why: String?, _ on: Binding<Bool>) -> some View {
    Toggle(isOn: on) { VStack(alignment: .leading, spacing: 1) { Txt(name, .body, T.text).whole(); if let why { Txt(why, .small, T.text2).whole() } } }.tint(T.accent).padding(.horizontal, 16).padding(.vertical, 10).frame(minHeight: 52)
  }
}

/// a few choices side by side, one of them on; under each other with very large words
struct ChoiceRow<V: Hashable>: View {
  @Binding var picked: V
  let all: [(V, String)]
  var body: some View {
    SideBySide(spacing: 4) {
      ForEach(all, id: \.0) { v, words in
        let on = v == picked
        Button { withAnimation(.snappy(duration: 0.2)) { picked = v } } label: { Txt(words, .label.weight(on ? .semibold : .medium), on ? T.text : T.text2).lineLimit(1).fixedSize().padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 40).background { if on { Capsule().fill(T.chosen).shadow(color: .black.opacity(0.12), radius: 2, y: 1) } } }
          .buttonStyle(Press(shape: Capsule())).accessibilityAddTraits(on ? .isSelected : [])
      }
    }.padding(3).background(T.ink(0.06), in: .rect(cornerRadius: 23, style: .continuous))
  }
}

/// how a chat looks at this text size
private struct Sample: View {
  let face: Face?
  var body: some View {
    VStack(spacing: 8) {
      Bubble(ground: face.map { Tint.of($0).bubble } ?? T.ink(0.09), mine: true, first: true, last: true) { Txt(L("ที่ปั๊มน้ำดับไหม", "Is the pump off?"), .chat, T.text).whole() }.frame(maxWidth: .infinity, alignment: .trailing).padding(.leading, 40)
      Bubble(ground: T.card, mine: false, first: true, last: true) { Txt(L("ดับแล้วครับ เปิดใหม่ให้ตอนหกโมงเย็น แล้วจะบอกอีกที", "It is off. I will start it again at six and tell you then."), .chat, T.text).whole() }.frame(maxWidth: .infinity, alignment: .leading).padding(.trailing, 40)
    }.padding(16).background(T.page).accessibilityElement(children: .combine).accessibilityLabel(L("ตัวอย่างขนาดตัวหนังสือ", "Sample of the text size"))
  }
}

/// with a real keyboard: the shortcuts worth knowing
private struct Shortcuts: View {
  var body: some View {
    // the sign for Return as a letter: beside Thai words iOS draws it as a blue emoji
    let enter = "↩\u{FE0E}"
    let all: [(String, String)] = [
      (L("ค้นหาและสั่งงาน", "Search and commands"), "⌘K"), (L("แชทถัดไปที่รอคุณ", "Next chat that waits for you"), "⌘J"), (L("อนุญาต", "Allow"), "⌘" + enter), (L("ไม่อนุญาต", "Deny"), "⇧⌘D"),
      (L("เลือกข้อในเมนู", "Pick from a menu"), "1 … 9"), (L("หยุดคำตอบ", "Stop the answer"), "⌘."), (L("แชทใหม่", "New chat"), "⌘N"), (L("เรื่องใหม่", "New topic"), "⌘T"), (L("ค้นในแชทนี้", "Find in this chat"), "⌘F"),
      (L("รายละเอียด", "Details"), "⌘I"), (L("รอคุณตอบ", "Waiting for you"), "⇧⌘I"), (L("งาน", "Tasks"), "⇧⌘K"), (L("แชทที่ 1 ถึง 9", "Chat 1 to 9"), "⌘1 … 9"), (L("ขึ้นบรรทัดใหม่", "New line"), "⇧" + enter),
    ]
    PaperBlock(L("คีย์ลัด", "Shortcuts")) { ForEach(all, id: \.1) { k in PaperLine(k.0) { Txt(k.1, .body, T.text2) } } }
  }
}
