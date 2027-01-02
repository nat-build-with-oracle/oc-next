import OracleCore
import OracleKit
import SwiftUI

/// language and appearance, and which computers are looked at. Those are chosen in herdr and in Oracle One
struct SettingsView: View {
  let desk: Desk
  @Bindable private var p = Prefs.shared
  @Bindable private var allow = Allow.shared
  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 12) {
        GridRow { Txt(L("ภาษา", "Language"), .body, T.text); Picker("", selection: $p.lang) { Text("ไทย").tag(Lang.th); Text("English").tag(Lang.en) }.pickerStyle(.segmented).labelsHidden().fixedSize() }
        GridRow { Txt(L("หน้าจอ", "Appearance"), .body, T.text); Picker("", selection: $p.look) { Text(L("ตามเครื่อง", "Automatic")).tag(Look.auto); Text(L("สว่าง", "Light")).tag(Look.light); Text(L("มืด", "Dark")).tag(Look.dark) }.pickerStyle(.segmented).labelsHidden().fixedSize() }
      }
      if Signs.shared.canChange {
        VStack(alignment: .leading, spacing: 8) {
          Txt(L("ไอคอนใน Dock", "Icon in the Dock"), .body, T.text2)
          SignPicker()
          Txt(L("อยู่ใน Dock ตอนที่แอปเปิดอยู่", "It stands in the Dock while the app is open."), .small, T.text2)
        }
      }
      VStack(alignment: .leading, spacing: 8) {
        Txt(L("เครื่องที่ดูอยู่", "Computers it looks at"), .body, T.text2)
        VStack(spacing: 0) {
          ForEach(Array(desk.reach.board.accounts.enumerated()), id: \.element.id) { i, a in
            HStack(spacing: 10) {
              Circle().fill(ink(a)).frame(width: 8, height: 8)
              Txt("\(a.user)@\(a.host)", .row, T.text).lineLimit(1).truncationMode(.middle)
              Spacer(minLength: 10)
              Txt(words(a), .small, T.text2).lineLimit(1)
            }.padding(.horizontal, 14).frame(height: 38).overlay(alignment: .top) { if i > 0 { Rectangle().fill(T.line).frame(height: 1) } }
          }
        }.background(T.card, in: .rect(cornerRadius: 12, style: .continuous))
        Txt(L("มาจาก herdr machine list และจากเครื่องที่เพิ่มไว้ใน Oracle One", "They come from herdr machine list, and from what was added in Oracle One."), .small, T.text2).fixedSize(horizontal: false, vertical: true)
      }
      // (what follows is about Oracle Desk: an app for one oracle has neither notes nor the command)
      if !Solo.isOn {
      VStack(alignment: .leading, spacing: 8) {
        Txt(L("โน้ต", "Notes"), .body, T.text2)
        HStack(spacing: 12) { Txt(L("ใครอ่านโน้ตที่จดไว้", "Who reads what you write down"), .body, T.text); ReaderPicker(desk: desk, words: L("คนอ่าน", "Reader")).labelsHidden().fixedSize() }
        Txt(L("คนอ่านแยกว่าอันไหนเป็น issue อันไหนเป็นสิ่งที่ต้องทำ ใน repo ที่คนอื่นเห็นได้จะถามคุณก่อน", "It makes each an issue or a task. Where others can see it, it asks you first."), .small, T.text2).fixedSize(horizontal: false, vertical: true)
      }
      VStack(alignment: .leading, spacing: 8) {
        Txt("AI", .body, T.text2)
        Toggle(isOn: Binding(get: { desk.docks }, set: { desk.docks = $0 })) { Txt(L("Dock ในหน้าอื่น: 4 ตัวที่คุยบ่อยสุด", "Dock on the other pages: the four you talk to most"), .body, T.text) }.toggleStyle(.switch).controlSize(.small)
        Toggle(isOn: Binding(get: { Speed.shared.isOn }, set: { Speed.shared.isOn = $0 })) { Txt(L("แสดงความเร็วบนหน้าจอ: fps, CPU, หน่วยความจำ, เน็ต", "Show the speed on the screen: fps, CPU, memory, network"), .body, T.text) }.toggleStyle(.switch).controlSize(.small)
        Toggle(isOn: $allow.commands) { Txt(L("ให้ AI บน Mac นี้สั่งแอปนี้ได้", "Let an AI on this Mac work this app"), .body, T.text) }.toggleStyle(.switch).controlSize(.small)
        Toggle(isOn: $allow.canvas) { Txt(L("ให้ oracle วางของบนกระดานของตัวเองได้", "Let the oracles lay things on their canvases"), .body, T.text) }.toggleStyle(.switch).controlSize(.small).disabled(!allow.commands)
        Toggle(isOn: $allow.opens) { Txt(L("ให้เปิด session ได้โดยไม่ต้องกด", "Let it open sessions without a press of the button"), .body, T.text) }.toggleStyle(.switch).controlSize(.small).disabled(!allow.commands)
        Txt(L("สั่งด้วยคำสั่ง desk ในเทอร์มินัล หรือเพิ่มเป็นเครื่องมือของ Claude Code", "With the command desk in a terminal, or as a tool of Claude Code"), .small, T.text2).fixedSize(horizontal: false, vertical: true)
      }
      }
      if let v = Bundle.main.object(forInfoDictionaryKey: "CalVer") as? String { Txt("\(Solo.name ?? "Oracle Desk") \(v)", .small, T.text2).textSelection(.enabled) }
    }.padding(24).frame(width: 460, alignment: .leading).background(T.page)
  }
  private func ink(_ a: AccountState) -> Color { switch a.answer { case .ok: a.quiet == nil ? T.done : T.danger; case .asking: T.free; case .failed: T.danger } }
  private func words(_ a: AccountState) -> String { switch a.answer { case .ok where a.quiet != nil: Say.quiet(a) ?? ""; case .ok: L("\(a.bodies) session", a.bodies == 1 ? "1 session" : "\(a.bodies) sessions"); case .asking: L("กำลังถาม", "asking"); case .failed(let why): Say.silence(why) } }
}
