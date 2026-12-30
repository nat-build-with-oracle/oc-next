import OracleCore
import OracleKit
import OracleRun
import SwiftUI

/// All apps: on or off, and what each was allowed. A press brings its card. And one switch over all of them: whether oracles may put one in
struct PluginSettings: View {
  private var host: PluginHost { Plugins.host }
  private var isElsewhere: Bool { if case .none = Plugins.home { true } else { false } }
  var body: some View {
    let all = host.plugins.sorted { ($0.value.isOn ? 0 : 1, $0.key) < ($1.value.isOn ? 0 : 1, $1.key) }
    VStack(alignment: .leading, spacing: 14) {
      DetailsRows([0], ground: T.card) { _, _ in
        Toggle(isOn: Binding(get: { host.mayAdd }, set: { host.allowAdding($0) })) {
          VStack(alignment: .leading, spacing: 1) { Txt(L("ให้ oracle ใส่แอปได้", "Oracles may put apps in"), .body, T.text); Txt(L("ใส่แล้วยังไม่ได้ใช้ จนกว่าคุณจะกดเปิดใช้เอง", "One arrives switched off, until you switch it on yourself"), .small, T.text2) }.frame(maxWidth: .infinity, alignment: .leading)
        }.toggleStyle(.switch).tint(T.accent).hand().padding(.horizontal, 14).padding(.vertical, 9).disabled(host.isShut || !host.isStarted).accessibilityLabel(L("ให้ oracle ใส่แอปได้", "Oracles may put apps in"))
      }
      if host.isShut {
        HStack(spacing: 10) {
          Txt(L("อ่าน Keychain ไม่ได้ แอปทั้งหมดจึงหยุดอยู่", "The Keychain cannot be read, so all apps are off"), .body, T.danger).fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 8)
          Button(L("ลองอีกครั้ง", "Try again")) { Task { await host.start() } }.buttonStyle(Pill(height: 28))
        }.padding(.horizontal, 14)
      } else if !host.isStarted { Txt(isElsewhere ? L("Oracle One ถูกเปิดด้วยคำสั่งพิเศษ รอบนี้จึงไม่มีแอป ปิดแล้วเปิดใหม่ตามปกติ", "Oracle One was started in a special way, so there are no apps this time. Quit it and open it as usual")
        : L("Oracle One อีกตัวบน Mac นี้ดูแลแอปอยู่", "Another Oracle One on this Mac looks after the apps"), .body, T.text2).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 14) }
      else if all.isEmpty { DetailsEmpty("puzzlepiece.extension", L("ยังไม่มีแอป", "No apps yet"), L("แอปเป็นโปรแกรมเล็กๆ ที่ oracle เขียน ได้แผ่นหรือหน้าใน Oracle Desk และเครื่องมือให้ oracle ตัวอื่น บอก oracle ให้อ่าน desk plugin help", "A small program that an oracle writes: a tile or a page in Oracle Desk, and tools for the others. Tell one to read: desk plugin help")).frame(maxWidth: .infinity) }
      ForEach(all, id: \.key) { id, k in PluginRow(id: id, k: k) }
      if all.count(where: { $0.value.isOn && !host.isFree($0.key) }) > 1 { HStack { Spacer(); Button(L("หยุดใช้ทั้งหมด", "Switch all off")) { for (id, k) in all where k.isOn { host.off(id) } }.buttonStyle(Pill(height: 28)) } }
    }
  }
}

private struct PluginRow: View {
  let id: String, k: PluginHost.Kept
  private var host: PluginHost { Plugins.host }
  var body: some View {
    let a = host.plugin(id, k.now)?.about, name = a.map { Plugins.said($0.name) } ?? id, isWaiting = !k.hasYes && !host.isOurs(id)
    HStack(spacing: 11) {
      // (everything about it, and all that one can do with it, stands on its card)
      Button { PluginCards.shared.show(id) } label: {
        HStack(spacing: 12) {
          PackIcon(a?.icon ?? "puzzlepiece", a?.colour(of: id) ?? .of(id), size: 38, state: isWaiting ? .waits : k.next != nil ? .newer : k.isOn ? .on : .shelf, ground: T.card)
          VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 7) { Txt(name, .name, T.text).lineLimit(1); Txt(id, .small, T.text2).lineLimit(1) }
            Txt(state, .small, isWaiting || k.next != nil || k.mistake != nil && !k.isOn ? T.needs : T.text2).lineLimit(1)
          }
          Spacer(minLength: 8)
          Chevron(open: false)
        }.contentShape(Rectangle())
      }.buttonStyle(.plain).hand().accessibilityLabel("\(name), \(id), \(state)")
      // (the yes was for these bytes and these permissions, and it is the same yes)
      if k.hasYes, !host.isFree(id) { Toggle(L("เปิดใช้ \(id)", "Switch on \(id)"), isOn: Binding(get: { k.isOn }, set: { if $0 { host.resume(id, hash: k.now.hash) } else { host.off(id) } })).toggleStyle(.switch).labelsHidden().tint(T.accent).hand() }
    }.padding(.horizontal, 12).padding(.vertical, 9).background(T.card, in: .rect(cornerRadius: 12, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(T.ink(0.08), lineWidth: 0.5).allowsHitTesting(false))
  }
  private var state: String {
    if host.isFree(id) { return L("มากับแอป เปิดอยู่เสมอ", "It came with the app, and is always on") }
    if !k.hasYes, host.isOurs(id) { return L("มากับแอป ยังไม่ได้เปิดใช้", "It came with the app. Not in use") }
    if !k.hasYes { return L("รอคุณดู บอกว่ามาจาก \(Plugins.maker(k.now.by))", "Waits for you. It says it is from \(Plugins.maker(k.now.by))") }
    if k.next != nil { return L("มีรุ่นใหม่รอคุณดู", "A new version waits for you") }
    if !k.isOn { return k.mistake.map { L("หยุดอยู่: ", "Off: ") + Say.stopped($0.kind) } ?? L("ไม่ได้ใช้อยู่", "Off") }
    let n = k.granted.count
    return n == 0 ? L("เปิดอยู่ ไม่ได้อนุญาตอะไร", "On. It is allowed nothing") : L("เปิดอยู่ อนุญาตไว้ \(n) อย่าง", n == 1 ? "On. It is allowed one thing" : "On. It is allowed \(n) things")
  }
}
