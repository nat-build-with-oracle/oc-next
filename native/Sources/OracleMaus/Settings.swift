import OracleCore
import OracleKit
import SwiftUI

/// the settings window: a few groups on one page, everything works at once
struct SettingsView: View {
  @Bindable private var p = Prefs.shared
  private var store: OracleStore { Boot.shared.store }
  @State private var part = SettingsPart.general
  var body: some View {
    HStack(spacing: 0) {
      VStack(spacing: 2) {
        ForEach(SettingsPart.allCases, id: \.self) { s in
          Button { part = s } label: {
            HStack(spacing: 9) {
              Image(systemName: s.symbol).font(.system(size: 13, weight: .medium)).foregroundStyle(part == s ? T.text : T.text2).frame(width: 20)
              Txt(s.title, Role(13, .medium, line: 18, thai: 20), T.text).lineLimit(1)
              Spacer(minLength: 0)
              if s == .link, !store.connection.isOnline { Circle().fill(T.needs).frame(width: 8, height: 8) }
            }.padding(.horizontal, 10).frame(minHeight: 34).contentShape(Rectangle()).background(part == s ? T.raised : .clear, in: .rect(cornerRadius: 8, style: .continuous))
          }.buttonStyle(.plain).hand().accessibilityAddTraits(part == s ? .isSelected : [])
        }
        Spacer(minLength: 0)
      }.padding(10).padding(.top, 6).frame(width: 176).background(T.side)
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          Txt(part.title, .section, T.text)
          switch part {
          case .general: general
          case .tell: tell
          case .link: link
          case .keys: SettingsKeys()
          }
        }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
      }.scrollBounceBehavior(.basedOnSize)
    }.frame(width: 640, height: 480).background(T.page)
  }

  @ViewBuilder private var general: some View {
    box([
      AnyView(line(L("ภาษา", "Language")) { SettingsChoice(picked: p.lang, all: [(.th, "ไทย", nil), (.en, "English", nil)]) { p.lang = $0 } }),
      AnyView(line(L("หน้าจอ", "Appearance")) { SettingsChoice(picked: p.look, all: [(.auto, L("ตามเครื่อง", "Automatic"), nil), (.light, L("สว่าง", "Light"), nil), (.dark, L("มืด", "Dark"), nil)]) { p.look = $0 } }),
      AnyView(line(L("ขนาดตัวหนังสือ", "Text size")) { SettingsChoice(picked: p.textSize, all: [(.small, L("เล็ก", "Small"), nil), (.normal, L("ปกติ", "Normal"), nil), (.large, L("ใหญ่", "Large"), nil)]) { p.textSize = $0 }.help("⌘+ ⌘-") }),
    ])
    VStack(alignment: .leading, spacing: 4) {
      DetailsLabel(L("ตัวอย่าง", "Sample"))
      SettingsSample(face: store.oracles.first?.face)
    }
  }
  @ViewBuilder private var tell: some View {
    box([
      AnyView(toggle(L("เมื่อ oracle รอคำตอบ", "When an oracle waits for me"), L("ขออนุญาต หรือให้เลือก ตอบจากการแจ้งเตือนได้เลย", "To allow something or to pick. Answer it right there."), $p.tellNeeds)),
      AnyView(toggle(L("เมื่อตอบเสร็จ", "When an answer is ready"), L("เฉพาะตอนที่ไม่ได้เปิดแอปอยู่", "Only while you are in another app"), $p.tellAnswers)),
      AnyView(toggle(L("มีเสียง", "With a sound"), nil, $p.sound)),
    ])
    HStack {
      Txt(L("แชทที่ปิดเสียงไว้ไม่แจ้งเมื่อตอบเสร็จ แต่ยังแจ้งเมื่อรอคุณตอบ", "Muted chats say nothing when an answer is ready, but still tell you when they wait for you."), .small, T.text2).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 8)
      Button(L("ตั้งค่าของ Mac", "Mac settings")) { if let u = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") { Mac.open(u) } }.buttonStyle(Pill(height: 28)).help(L("ถ้าไม่มีอะไรเด้งขึ้นมา ดูว่า Mac อนุญาตไว้ไหม", "If nothing shows up, see whether the Mac allows it"))
    }.padding(.leading, 12)
  }
  @ViewBuilder private var link: some View {
    let (words, why, ink): (String, String, Color) = switch store.connection {
    case .online: (L("ต่ออยู่", "Connected"), L("ข้อความและสถานะมาถึงทันที", "Messages and states arrive at once"), T.success)
    case .connecting: (L("กำลังต่อ", "Connecting"), L("รอสักครู่", "One moment"), T.text3)
    case .offline(let e): (L("ต่อไม่ติด", "Not connected"), (e.isEmpty ? "" : e + "\n") + L("กำลังลองใหม่ให้เอง ข้อความที่พิมพ์ไว้ไม่หาย", "It keeps trying. What you typed is kept."), T.needs)
    }
    box([
      AnyView(HStack(spacing: 10) {
        Circle().fill(ink).frame(width: 10, height: 10)
        VStack(alignment: .leading, spacing: 1) { Txt("purrbot: " + words, Role(13, .medium, line: 18, thai: 20), T.text); Txt(why, .small, T.text2).fixedSize(horizontal: false, vertical: true) }
        Spacer(minLength: 8)
        Button(L("ต่อใหม่", "Reconnect")) { store.reconnect() }.buttonStyle(Pill(height: 28)).disabled(store.connection == .connecting).help(L("ลองต่อ purrbot ตอนนี้", "Try purrbot now"))
      }),
      AnyView(line(L("ที่อยู่", "Address")) { Txt(store.isDemo ? L("ข้อมูลตัวอย่าง", "Sample data") : ProcessInfo.processInfo.environment["PURRBOT_URL"] ?? "http://127.0.0.1:4747", .body, T.text).textSelection(.enabled) }),
    ])
  }

  private func box(_ rows: [AnyView]) -> some View { DetailsRows(rows, ground: T.card) { _, r in r.padding(.horizontal, 14).padding(.vertical, 9).frame(minHeight: 48) } }
  private func line<V: View>(_ name: String, @ViewBuilder _ v: () -> V) -> some View { HStack(spacing: 12) { Txt(name, .body, T.text).fixedSize(); Spacer(minLength: 0); v() } }
  private func toggle(_ name: String, _ why: String?, _ on: Binding<Bool>) -> some View {
    Toggle(isOn: on) {
      VStack(alignment: .leading, spacing: 1) { Txt(name, .body, T.text); if let why { Txt(why, .small, T.text2) } }.frame(maxWidth: .infinity, alignment: .leading)
    }.toggleStyle(.switch).tint(T.accent).hand()
  }
}

enum SettingsPart: CaseIterable {
  case general, tell, link, keys
  @MainActor var title: String {
    switch self { case .general: L("ทั่วไป", "General"); case .tell: L("การแจ้งเตือน", "Notifications"); case .link: L("การเชื่อมต่อ", "Connection"); case .keys: L("คีย์ลัด", "Shortcuts") }
  }
  var symbol: String { switch self { case .general: "textformat.size"; case .tell: "bell"; case .link: "network"; case .keys: "keyboard" } }
}
