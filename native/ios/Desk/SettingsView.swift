import OracleCore
import OracleKit
import SwiftUI

/// which Mac this iPad asks and what that one reaches, then language and appearance
struct SettingsView: View {
  let desk: Desk
  @Bindable private var p = Prefs.shared
  @Environment(\.dismiss) private var dismiss
  @State private var leaves = false
  @State private var turning = Calm.shared.turning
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
        if !Solo.isOn {
        Section {
          ReaderPicker(desk: desk, words: L("ใครอ่านโน้ตที่จดไว้", "Who reads what you write down"))
        } header: { Text(L("โน้ต", "Notes")) } footer: { Text(L("คนอ่านแยกว่าอันไหนเป็น issue อันไหนเป็นสิ่งที่ต้องทำ ใน repo ที่คนอื่นเห็นได้จะถามคุณก่อน", "It makes each an issue or a task. Where others can see it, it asks you first.")) }
        }
        Section {
          Picker(L("วงหมุน", "Rings"), selection: $turning) { Text(L("ลื่น", "Smooth")).tag(Turning.smooth); Text(L("ประหยัด", "Save")).tag(Turning.saver); Text(L("นิ่ง", "Still")).tag(Turning.still) }.pickerStyle(.segmented)
            .onChange(of: turning) { Calm.shared.turning = turning }
        } header: { Text(L("วงหมุนของคนที่กำลังทำงาน", "The rings of those at work")) } footer: {
          Text(turns)
        }
        Section {
          Picker(L("ปัดในแชท", "Swipe in a chat"), selection: Binding(get: { desk.swipe }, set: { desk.swipe = $0 })) { Text(L("ไป worktree ถัดไป", "Next worktree")).tag(Desk.Swipe.places); Text(L("เปลี่ยนแท็บ", "Next tab")).tag(Desk.Swipe.tabs); Text(L("ปิด", "Off")).tag(Desk.Swipe.off) }.pickerStyle(.segmented)
        } header: { Text(L("ปัดซ้ายขวาในแชท", "A sideways swipe in a chat")) } footer: { Text(L("ไป worktree ถัดไป: เลื่อนตามแถวที่อยู่เหนือแชท ถ้ามีที่เดียวจะเปลี่ยนแท็บแทน เปลี่ยนแท็บ: แชท ภารกิจ กระดาน เทอร์มินัล สุดแถวแล้วปัดต่อคือปิด และปัดที่ช่องพิมพ์คือปิดเสมอ", "Next worktree: along the row above the chat, or from tab to tab where there is only one. Next tab: chat, mission, canvas, terminal. Past the last one the chat closes, and from the field to write in it always does")) }
        Section {
          Toggle(L("แสดงความเร็วบนหน้าจอ", "Show the speed on the screen"), isOn: Binding(get: { Speed.shared.isOn }, set: { Speed.shared.isOn = $0 }))
        } header: { Text(L("ตรวจความเร็ว", "Speed")) } footer: { Text(L("fps, CPU, หน่วยความจำ และเน็ตที่แอปนี้ใช้ ปิดเมื่อไม่ได้ดู เพราะตัววัดก็ใช้แบต แอปดูงานของการ์ดจอและของ iPadOS เองไม่ได้", "Pictures a second, CPU, memory and network of this app. Switch it off when you do not look: measuring takes some of the battery, too. No app can see the graphics chip, or what iPadOS does for the screen")) }
        Section {
          MeterRows(desk: desk)
          if !PageMeter.shared.all.isEmpty { Button(L("เริ่มนับใหม่", "Count anew")) { PageMeter.shared.clear() } }
        } header: { Text(L("หน้าไหนใช้ CPU มากสุด (7 วัน)", "Which page takes the most CPU (7 days)")) } footer: { Text(L("นับเฉพาะงานของแอปเอง ไม่รวมงานวาดจอของ iPadOS ตัวเลขอยู่ในเครื่องนี้เท่านั้น", "Only the app's own work, without what iPadOS does to draw the screen. The numbers stay on this device")) }
        Section { DiaryRows() } header: { Text(L("สุขภาพของแอป", "How the app is doing")) } footer: {
          Text(L("iPadOS เป็นคนจด ไม่มีเนื้อหาแชท เก็บในเครื่องนี้และส่งสำเนาไป Mac ของคุณเท่านั้น", "iPadOS writes this down. Nothing of a chat is in it. It stays here, and a copy goes to your Mac, nowhere else"))
        }
        if Signs.shared.canChange, !Solo.isOn {
          Section { SignPicker().padding(.vertical, 6) } header: { Text(L("ไอคอนแอป", "App icon")) } footer: { Text(L("บนหน้าจอโฮมแบบมืดหรือย้อมสี iOS จะปรับสีให้เอง", "On a dark or tinted home screen iOS changes its colours by itself.")) }
        }
        Section {
          if !Solo.isOn { Toggle(L("Dock ในหน้าอื่น: 4 ตัวที่คุยบ่อยสุด", "Dock on the other pages: the four you talk to most"), isOn: Binding(get: { desk.docks }, set: { desk.docks = $0 })) }
          Picker(L("ภาษา", "Language"), selection: $p.lang) { Text("ไทย").tag(Lang.th); Text("English").tag(Lang.en) }
          Picker(L("หน้าจอ", "Appearance"), selection: $p.look) { Text(L("ตามเครื่อง", "Automatic")).tag(Look.auto); Text(L("สว่าง", "Light")).tag(Look.light); Text(L("มืด", "Dark")).tag(Look.dark) }
        } footer: { if let v = Bundle.main.object(forInfoDictionaryKey: "CalVer") as? String, !v.isEmpty { Text("\(Solo.name ?? StoreEdition.desk) \(v)") } }
      }
      .navigationTitle(L("ตั้งค่า", "Settings")).navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("เสร็จ", "Done")) { dismiss() }.mark(.close) } }
    }
  }
  /// what the chosen way of turning means
  private var turns: String {
    let own = switch turning {
    case .smooth: L("หมุนตลอดเวลาที่มันทำงาน ใช้แบตมากกว่า", "They turn for as long as somebody works. This takes more of the battery")
    case .saver: L("หมุนช้าลงนิด และพักเมื่อไม่ได้แตะจอ 30 วินาที หรือเครื่องอุ่น", "A little less smooth, and they rest 30 seconds after the last touch, or when the iPad is warm")
    case .still: L("บอกด้วยสีอย่างเดียว ประหยัดที่สุด", "The colour alone says it. This saves the most")
    }
    return own + L(" ในโหมดประหยัดพลังงานของ iPad จะหยุดเสมอ", ". In Low Power Mode they always stand still")
  }
  private var state: String {
    if boot.isDemo { return L("แต่งขึ้นเพื่อลองใช้", "made up, to try the app") }
    return switch boot.store.connection { case .online: L("ต่ออยู่", "connected"); case .connecting: L("กำลังต่อ", "connecting"); case .offline: L("ต่อไม่ติด กำลังลองใหม่", "not connected, trying again") }
  }
  private func ink(_ a: AccountState) -> Color { switch a.answer { case .ok: T.done; case .asking: T.free; case .failed: T.danger } }
  private func words(_ a: AccountState) -> String { switch a.answer { case .ok: a.bodies == 1 ? "1 session" : L("\(a.bodies) session", "\(a.bodies) sessions"); case .asking: L("กำลังถาม", "asking"); case .failed(let why): Say.silence(why) } }
}
