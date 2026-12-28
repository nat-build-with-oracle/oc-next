import OracleCore
import OracleKit
import SwiftUI

/// the settings: which Mac this is and what it reaches, then language, look and size, then what it may tell. Everything works at once
struct SettingsView: View {
  @Bindable var nav: Nav
  @Bindable private var p = Prefs.shared
  private var store: OracleStore { Boot.shared.store }
  private var notices: Notices { .shared }
  @State private var leaves = false
  @Environment(\.openURL) private var openURL
  @Environment(\.scenePhase) private var phase
  init(nav: Nav) { self.nav = nav }
  var body: some View {
    PaperPage(L("ตั้งค่า", "Settings")) {
      mac
      if !Here.board.accounts.isEmpty { PaperBlock(L("เครื่องที่ Mac นี้ต่อถึง", "What this Mac reaches"), note: L("เพิ่มหรือเอาออกได้ใน Oracle One บน Mac", "Add or remove them in Oracle One on the Mac")) { ForEach(Here.board.accounts) { account($0) } } }
      PaperBlock {
        choice(L("รายชื่อ", "The list"), $nav.asTree, [(true, L("ต้นไม้ แยกตามเครื่อง", "Tree, by computer")), (false, L("คุยล่าสุดก่อน", "Latest talk first"))])
        Toggle(isOn: $nav.showsJobs) { VStack(alignment: .leading, spacing: 1) { Txt(L("แสดงงานแยก", "Show side jobs"), .body, T.text).whole(); Txt(L("oracle ที่ทำงานใน worktree", "Oracles that work in a worktree"), .small, T.text2).whole() } }.tint(T.accent).padding(.horizontal, 16).padding(.vertical, 10).frame(minHeight: 52)
      }
      PaperBlock {
        choice(L("ภาษา", "Language"), $p.lang, [(.th, "ไทย"), (.en, "English")])
        choice(L("หน้าจอ", "Appearance"), $p.look, [(.auto, L("ตามเครื่อง", "Automatic")), (.light, L("สว่าง", "Light")), (.dark, L("มืด", "Dark"))])
        choice(L("ขนาดตัวหนังสือในแชท", "Text size in chats"), $p.textSize, [(.small, L("เล็ก", "Small")), (.normal, L("ปกติ", "Normal")), (.large, L("ใหญ่", "Large"))])
      }
      PaperBlock(L("การแจ้งเตือน", "Notifications"), note: L("แจ้งได้ขณะที่แอปเปิดอยู่ และราวครึ่งนาทีหลังออกจากแอป หลังจากนั้น iOS ให้แอปหลับ", "They come while the app is open and for about half a minute after you leave it. Then iOS puts the app to sleep.")) {
        if let t = notices.trouble { PaperButton(t.symbol, t.button, ink: T.needs, goes: true, run: t.run) }
        toggle(L("เมื่อ oracle รอคุณตอบ", "When an oracle waits for you"), $p.tellNeeds)
        toggle(L("เมื่อตอบเสร็จ", "When an answer is ready"), $p.tellAnswers)
        toggle(L("มีเสียง", "With a sound"), $p.sound)
      }
      if ComposerFocus.hasKeys { Shortcuts() }
      if let v = AppVersion.text { Txt("Oracle One \(v)", .small, T.text2).frame(maxWidth: .infinity) }
    }
    // also when one comes back from the iOS settings
    .task(id: phase) { await notices.look() }
  }

  // ── the Mac this device talks to ──
  private var mac: some View {
    let (words, ink): (String, Color) = switch store.connection {
    case .online: (L("ต่ออยู่", "Connected"), T.success)
    case .connecting: (L("กำลังต่อ", "Connecting"), T.text2)
    case .offline: (L("ต่อไม่ติด กำลังลองใหม่ให้เอง", "Not connected. It keeps trying."), T.needs)
    }
    return PaperBlock(L("Mac ที่ต่ออยู่", "Your Mac")) {
      HStack(spacing: 14) {
        Image(systemName: store.isDemo ? "theatermasks" : "desktopcomputer").font(.system(size: 20, weight: .medium)).foregroundStyle(T.text).frame(width: 44, height: 44).background(T.ink(0.06), in: .circle).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 1) {
          Txt(store.isDemo ? L("เครื่องตัวอย่าง", "Sample computers") : Boot.shared.server?.name ?? "Mac", .name, T.text).whole()
          if let a = Boot.shared.server?.address.absoluteString { Txt(a, .small, T.text2).lineLimit(2) }
          if store.isDemo { Txt(L("แต่งขึ้นเพื่อลองใช้ ไม่มีอะไรออกจากเครื่องนี้", "Made up, to try the app. Nothing leaves this device."), .small, T.text2).whole() }
          else { HStack(spacing: 6) { Circle().fill(ink).frame(width: 8, height: 8).accessibilityHidden(true); Txt(words, .small.weight(.medium), ink).whole() }.padding(.top, 2) }
        }
        Spacer(minLength: 0)
      }.padding(.horizontal, 16).padding(.vertical, 14).accessibilityElement(children: .combine)
      if case .offline = store.connection { PaperButton("arrow.clockwise", L("ลองต่อตอนนี้", "Try now")) { store.reconnect() } }
      PaperButton("arrow.left.arrow.right", store.isDemo ? L("ต่อกับ Mac ของคุณ", "Connect to your Mac") : L("ใช้ Mac เครื่องอื่น", "Use another Mac")) { if store.isDemo { Boot.shared.leave() } else { leaves = true } }
        .confirmationDialog(L("ออกจาก \(Boot.shared.server?.name ?? "Mac")?", "Leave \(Boot.shared.server?.name ?? "the Mac")?"), isPresented: $leaves, titleVisibility: .visible) { Button(L("ใช้ Mac เครื่องอื่น", "Use another Mac")) { Boot.shared.leave() } } message: { Text(L("แชทยังอยู่ครบ จะต่อกลับต้องสแกน QR อีกครั้ง", "The chats stay. To come back, scan the code once more.")) }
    }
  }
  private func account(_ a: AccountState) -> some View {
    let (words, ink): (String, Color) = switch a.answer {
    case .ok where a.quiet != nil: (Say.quiet(a) ?? "", T.danger)
    case .ok: (L("\(a.bodies) แชท", a.bodies == 1 ? "1 chat" : "\(a.bodies) chats"), T.success)
    case .asking: (L("กำลังถาม…", "Asking…"), T.text2)
    case .failed(let why): (Say.silence(why), T.danger)
    }
    return HStack(spacing: 12) {
      Circle().fill(ink).frame(width: 9, height: 9).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 1) { Txt("\(a.user)@\(a.host)", .body, T.text).lineLimit(1); Txt(words, .small, T.text2).lineLimit(3) }
      Spacer(minLength: 0)
    }.padding(.horizontal, 16).padding(.vertical, 9).frame(minHeight: 52).accessibilityElement(children: .combine)
  }
  private func choice<V: Hashable>(_ name: String, _ value: Binding<V>, _ all: [(V, String)]) -> some View {
    VStack(alignment: .leading, spacing: 10) { Txt(name, .body, T.text).whole(); ChoiceRow(picked: value, all: all) }.padding(.horizontal, 16).padding(.vertical, 14).accessibilityElement(children: .contain).accessibilityLabel(name)
  }
  private func toggle(_ name: String, _ on: Binding<Bool>) -> some View { Toggle(isOn: on) { Txt(name, .body, T.text).whole() }.tint(T.accent).padding(.horizontal, 16).padding(.vertical, 10).frame(minHeight: 52) }
}

/// with a real keyboard: the shortcuts worth knowing
private struct Shortcuts: View {
  var body: some View {
    // the sign for Return as a letter: beside Thai words iOS draws it as a blue emoji
    let enter = "↩\u{FE0E}"
    let all: [(String, String)] = [
      (L("ค้นหา", "Search"), "⌘K"), (L("เลือกว่าจะส่งถึงใคร กดซ้ำเพื่อส่งกว้างขึ้น", "Send to several, again for more"), "⌘J"), (L("ตัวหลักกับงานแยก แล้วบวกเครื่องอื่น", "With side jobs, then other computers"), "⌘L"), (L("แชทถัดไปที่รอคุณ", "Next chat that waits for you"), "⇧⌘J"),
      (L("แชท หรือหน้าจอเทอร์มินัล", "Chat or terminal screen"), "⇧⌘I"), (L("รายละเอียด", "Details"), "⌘I"), (L("ค้นในแชทนี้", "Find in this chat"), "⌘F"), (L("อนุญาต", "Allow"), "⌘" + enter), (L("ไม่อนุญาต", "Deny"), "⇧⌘D"), (L("เลือกข้อในเมนู", "Pick from a menu"), "1 … 9"),
      (L("แชทที่ 1 ถึง 9", "Chat 1 to 9"), "⌘1 … 9"), (L("ขึ้นบรรทัดใหม่", "New line"), "⇧" + enter),
    ]
    PaperBlock(L("คีย์ลัด", "Shortcuts")) { ForEach(all, id: \.1) { k in PaperLine(k.0) { Txt(k.1, .body, T.text2) } } }
  }
}
