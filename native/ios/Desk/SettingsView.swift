import OracleCore
import OracleKit
import SwiftUI

/// which Mac this iPad asks and what that one reaches, then language and appearance
struct SettingsView: View {
  let desk: Desk
  @Bindable private var p = Prefs.shared
  @Environment(\.dismiss) private var dismiss
  @State private var leaves = false
  private var boot: Boot { .shared }
  var body: some View {
    NavigationStack {
      Form {
        Section {
          LabeledContent(boot.isDemo ? L("เครื่องตัวอย่าง", "Sample computers") : boot.server?.name ?? "Mac") { Text(state) }
          if case .offline = boot.store.connection, !boot.isDemo { Button(L("ลองต่อตอนนี้", "Try now")) { boot.store.reconnect() } }
          Button(boot.isDemo ? L("ต่อกับ Mac ของคุณ", "Connect to your Mac") : L("ใช้ Mac เครื่องอื่น", "Use another Mac")) { if boot.isDemo { boot.leave() } else { leaves = true } }
            .confirmationDialog(L("ออกจาก \(boot.server?.name ?? "Mac")?", "Leave \(boot.server?.name ?? "the Mac")?"), isPresented: $leaves, titleVisibility: .visible) { Button(L("ใช้ Mac เครื่องอื่น", "Use another Mac")) { boot.leave() } } message: { Text(L("จะต่อกลับต้องสแกน QR อีกครั้ง", "To come back, scan the code once more.")) }
        } header: { Text(L("Mac ที่ต่ออยู่", "Your Mac")) }
        Section {
          ForEach(desk.reach.board.accounts) { a in
            LabeledContent { Text(words(a)).lineLimit(2) } label: { HStack(spacing: 10) { Circle().fill(ink(a)).frame(width: 8, height: 8); Text("\(a.user)@\(a.host)").lineLimit(1) } }
          }
        } header: { Text(L("เครื่องที่ Mac นี้ต่อถึง", "What this Mac reaches")) } footer: { Text(L("เพิ่มหรือเอาออกได้ใน Oracle One บน Mac", "Add or remove them in Oracle One on the Mac")) }
        Section {
          ReaderPicker(desk: desk, words: L("ใครอ่านโน้ตที่จดไว้", "Who reads what you write down"))
        } header: { Text(L("โน้ต", "Notes")) } footer: { Text(L("คนอ่านแยกว่าอันไหนเป็น issue อันไหนเป็นสิ่งที่ต้องทำ ใน repo ที่คนอื่นเห็นได้จะถามคุณก่อน", "It makes each an issue or a task. Where others can see it, it asks you first.")) }
        if Signs.shared.canChange {
          Section { SignPicker().padding(.vertical, 6) } header: { Text(L("ไอคอนแอป", "App icon")) } footer: { Text(L("บนหน้าจอโฮมแบบมืดหรือย้อมสี iOS จะปรับสีให้เอง", "On a dark or tinted home screen iOS changes its colours by itself.")) }
        }
        Section {
          Picker(L("ภาษา", "Language"), selection: $p.lang) { Text("ไทย").tag(Lang.th); Text("English").tag(Lang.en) }
          Picker(L("หน้าจอ", "Appearance"), selection: $p.look) { Text(L("ตามเครื่อง", "Automatic")).tag(Look.auto); Text(L("สว่าง", "Light")).tag(Look.light); Text(L("มืด", "Dark")).tag(Look.dark) }
        } footer: { if let v = Bundle.main.object(forInfoDictionaryKey: "CalVer") as? String, !v.isEmpty { Text("Oracle Desk \(v)") } }
      }
      .navigationTitle(L("ตั้งค่า", "Settings")).navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("เสร็จ", "Done")) { dismiss() }.mark(.close) } }
    }
  }
  private var state: String {
    if boot.isDemo { return L("แต่งขึ้นเพื่อลองใช้", "made up, to try the app") }
    return switch boot.store.connection { case .online: L("ต่ออยู่", "connected"); case .connecting: L("กำลังต่อ", "connecting"); case .offline: L("ต่อไม่ติด กำลังลองใหม่", "not connected, trying again") }
  }
  private func ink(_ a: AccountState) -> Color { switch a.answer { case .ok: T.done; case .asking: T.free; case .failed: T.danger } }
  private func words(_ a: AccountState) -> String { switch a.answer { case .ok: a.bodies == 1 ? "1 session" : L("\(a.bodies) session", "\(a.bodies) sessions"); case .asking: L("กำลังถาม", "asking"); case .failed(let why): Say.silence(why) } }
}
