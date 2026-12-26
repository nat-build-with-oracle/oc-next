import OracleCore
import OracleKit
import SwiftUI

/// model, context, limits, folder, branch, and whether it stays awake. What the core does not know is not there
struct DetailsFacts: View {
  let nav: Nav, chat: Chat
  @State private var health: Health?
  /// where the switch goes while herdr still opens or closes the pane
  @State private var wanted: Bool?
  @State private var asking = false
  private var pane: String? { chat.place?.pane }

  var body: some View {
    SheetPart(L("ข้อมูล", "Facts")) {
      FactLine(name: L("โมเดล", "Model")) { model }
      if let c = health?.context { context(c) }
      if let l = health?.limit { note(L("โควตา", "Limit"), l) }
      if let l = health?.login { note(L("ล็อกอิน", "Login"), l) }
      if let p = chat.place, !p.cwd.isEmpty { copies(L("โฟลเดอร์", "Folder"), (p.cwd as NSString).lastPathComponent, p.cwd) }
      if let b = chat.place?.branch, !b.isEmpty { copies(L("สาขา git", "Branch"), b, b) }
      if let pane { copies("herdr", [chat.place?.hsession, pane].compactMap { $0 }.joined(separator: " · "), pane) }
      if chat.session != nil { awake }
    }
    .task(id: "\(chat.session ?? "") \(chat.last?.id ?? "") \(chat.state.isWorking)") { health = await nav.store.health(chat.id) }
    .onChange(of: pane) { wanted = nil; asking = false }
  }

  /// a pane keeps the model it was started with; elsewhere the choice counts from the next message on
  @ViewBuilder private var model: some View {
    if pane != nil || nav.store.models.isEmpty { value(Say.model(health?.model)) } else {
      let picked = nav.store.model(of: chat.id) != nil, name = chat.modelName(nav.store) + (picked ? "" : health?.model.map { " (\(Say.model($0)))" } ?? "")
      Menu { ModelChoices(nav: nav, id: chat.id) } label: { HStack(spacing: 6) { Txt(name, .row, T.text2).few(); Sign("chevron.up.chevron.down", 12, T.text2, weight: .medium) }.frame(minHeight: 44) }
        .buttonStyle(Dims()).mark(.model).accessibilityLabel(L("โมเดล \(name)", "Model \(name)"))
    }
  }
  private func value(_ s: String) -> some View { Txt(s, .row, T.text2).lineLimit(2).truncationMode(.middle).multilineTextAlignment(.trailing) }
  private func copies(_ name: String, _ shown: String, _ all: String) -> some View { CopyLine(name: name, shown: shown, all: all) }
  private func context(_ c: Double) -> some View {
    VStack(spacing: 10) {
      Pair(spacing: 8) {
        Txt(L("บริบทที่ใช้", "Context used"), .row, T.text).frame(maxWidth: .infinity, alignment: .leading)
        Txt([health?.used.map { u in "\(Say.thousands(u)) / \(Say.thousands(health?.window))" }, "\(Int((c * 100).rounded()))%"].compactMap { $0 }.joined(separator: " · "), .row, T.text2).monospacedDigit()
      }
      GeometryReader { g in Capsule().fill(T.ink(0.1)).overlay(alignment: .leading) { Capsule().fill(c > 0.85 ? T.text : T.text2).frame(width: g.size.width * min(1, c)) } }.frame(height: 4).accessibilityHidden(true)
    }.padding(.vertical, 14).accessibilityElement(children: .combine).accessibilityHint(L("เมื่อเต็ม บทสนทนาเก่าจะถูกย่อให้เอง", "When it is full, the older part is summarised by itself"))
  }
  private func note(_ name: String, _ words: String) -> some View {
    VStack(alignment: .leading, spacing: 2) { Txt(name, .row, T.text); Txt(words, .preview, T.text2).fixedSize(horizontal: false, vertical: true) }.padding(.vertical, 12).accessibilityElement(children: .combine)
  }

  private var awake: some View {
    let on = wanted ?? (pane != nil || chat.state == .awake)
    return VStack(alignment: .leading, spacing: 8) {
      Toggle(isOn: Binding(get: { on }, set: set)) {
        VStack(alignment: .leading, spacing: 0) { Txt(L("ตื่นไว้ตลอด", "Keep awake"), .row, T.text); Txt(on ? L("ตอบได้ทันที", "Answers at once") : L("จะตื่นเมื่อมีข้อความ", "A message wakes it"), .preview, T.text2) }
      }.tint(T.accent).disabled(wanted != nil)
      if asking {
        Txt(L("กำลังทำงานอยู่ ถ้าให้หลับ งานนี้จะหยุด", "It is working. Sleep stops this work."), .preview, T.text).fixedSize(horizontal: false, vertical: true)
        Keys {
          Button(L("ให้ทำต่อ", "Let it work")) { asking = false }.buttonStyle(Capsuled())
          Button(L("ให้หลับ", "Sleep now")) { asking = false; change(false) { try await nav.store.sleep(chat.id) } }.buttonStyle(Capsuled(kind: .danger))
        }
      }
    }.padding(.vertical, 10)
  }
  private func set(_ on: Bool) { if on { change(true) { try await nav.store.wake(chat.id) } } else if chat.state.isWorking { asking = true } else { change(false) { try await nav.store.sleep(chat.id) } } }
  private func change(_ to: Bool, _ work: @escaping () async throws -> Void) {
    wanted = to
    Task { do { try await work() } catch { nav.store.conversation(chat.id).problem = error.localizedDescription }; wanted = nil }
  }
}

/// a fact worth taking along: a tap copies all of it, and says so
private struct CopyLine: View {
  let name: String, shown: String, all: String
  @State private var copied = false
  var body: some View {
    Button { Clip.copy(all); copied = true; Task { try? await Task.sleep(for: .seconds(1.4)); copied = false } } label: {
      FactLine(name: name) { HStack(spacing: 8) { Txt(copied ? L("คัดลอกแล้ว", "Copied") : shown, .row, T.text2).few().truncationMode(.middle); Sign(copied ? "checkmark" : "doc.on.doc", 13, T.text3) } }
    }.buttonStyle(RowPress()).accessibilityElement(children: .combine).accessibilityHint(L("แตะเพื่อคัดลอก", "Tap to copy"))
  }
}
