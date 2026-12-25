import OracleCore
import OracleKit
import SwiftUI

/// one fact: its name on the left, what it is on the right
struct SurfaceFact<Value: View>: View {
  let name: String
  @ViewBuilder var value: Value
  var body: some View {
    HStack(spacing: 10) { Txt(name, .row, T.text2).fixedSize(); Spacer(minLength: 0); value }.padding(.horizontal, 12).padding(.vertical, 5).frame(minHeight: 38)
  }
}

/// model, context, limits, folder, branch, and whether it stays awake. What the core does not know is not there.
struct DetailsFacts: View {
  let nav: Nav, chat: Chat
  @State private var health: Health?
  /// where the switch goes while herdr still opens or closes the pane
  @State private var wanted: Bool?
  @State private var asking = false
  private var pane: String? { chat.place?.pane }

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      SurfaceTitle(L("ข้อมูล", "Facts"))
      SurfaceBox {
        SurfaceFact(name: L("โมเดล", "Model")) { model }
        if let h = health {
          if let c = h.context { context(c, h) }
          if let l = h.limit { note(L("โควตา", "Limit"), l) }
          if let l = h.login { note(L("ล็อกอิน", "Login"), l) }
        }
        if let p = chat.place, !p.cwd.isEmpty {
          SurfaceFact(name: L("โฟลเดอร์", "Folder")) {
            HStack(spacing: 2) {
              Button { Mac.reveal(p.cwd) } label: { Txt((p.cwd as NSString).lastPathComponent, .row, T.text).lineLimit(1).truncationMode(.middle).padding(.horizontal, 6).frame(minHeight: 24) }.buttonStyle(SurfacePress(radius: 7)).help(L("เปิดใน Finder: \(p.cwd)", "Show in Finder: \(p.cwd)"))
              SurfaceCopy(text: p.cwd, words: L("คัดลอกที่อยู่โฟลเดอร์", "Copy the path"))
            }.padding(.trailing, -6)
          }
          if let b = p.branch, !b.isEmpty { SurfaceFact(name: L("สาขา git", "Branch")) { Txt(b, .row, T.text).lineLimit(1).truncationMode(.middle).textSelection(.enabled).help(b) } }
          if let pane { SurfaceFact(name: "herdr") { HStack(spacing: 2) { Txt([p.hsession, pane].compactMap { $0 }.joined(separator: " · "), .row, T.text).lineLimit(1); SurfaceCopy(text: pane, words: L("คัดลอกชื่อ pane", "Copy the pane")) }.padding(.trailing, -6) } }
        }
        if chat.session != nil { awake }
      }
    }
    .task(id: "\(chat.session ?? "") \(chat.last?.id ?? "") \(chat.state.isWorking)") { health = await nav.store.health(chat.id) }
    .onChange(of: pane) { wanted = nil; asking = false }
  }

  /// a pane keeps the model it was started with; elsewhere the choice counts from the next message on
  @ViewBuilder private var model: some View {
    let picked = nav.store.model(of: chat.id).map { id in nav.store.models.first { $0.id == id }?.name ?? Say.model(id) }
    if pane != nil || nav.store.models.isEmpty { Txt(Say.model(health?.model), .row, T.text).lineLimit(1) } else {
      CardsModels(nav: nav, id: chat.id) { HStack(spacing: 6) { Txt(picked ?? L("ค่าเริ่มต้น", "Default") + (health?.model.map { " (\(Say.model($0)))" } ?? ""), .row, T.text).lineLimit(1); Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(T.text2) }.padding(.horizontal, 6).frame(minHeight: 26).accessibilityElement(children: .ignore).accessibilityLabel(L("โมเดล", "Model") + " " + (picked ?? L("ค่าเริ่มต้น", "Default"))) }
        .buttonStyle(SurfacePress(radius: 7)).padding(.trailing, -6).help(L("ใช้ตั้งแต่ข้อความถัดไป", "From your next message on"))
    }
  }
  private func context(_ c: Double, _ h: Health) -> some View {
    VStack(spacing: 6) {
      HStack(spacing: 6) {
        Txt(L("บริบทที่ใช้", "Context used"), .row, T.text2)
        Spacer(minLength: 4)
        if let u = h.used, let w = h.window { Txt("\(Say.thousands(u)) / \(Say.thousands(w))", .small, T.text2).monospacedDigit() }
        Txt("\(Int((c * 100).rounded()))%", .button, T.text).monospacedDigit()
      }
      GeometryReader { g in Capsule().fill(T.ink(0.1)).overlay(alignment: .leading) { Capsule().fill(c > 0.85 ? T.text : T.text2).frame(width: g.size.width * min(1, c)) } }.frame(height: 4)
    }.padding(.horizontal, 12).padding(.vertical, 9).help(L("เมื่อเต็ม บทสนทนาเก่าจะถูกย่อให้เอง", "When it is full, the older part is summarised by itself"))
  }
  private func note(_ name: String, _ words: String) -> some View {
    VStack(alignment: .leading, spacing: 2) { Txt(name, .row, T.text2); Txt(words, .row, T.text).fixedSize(horizontal: false, vertical: true) }.padding(.horizontal, 12).padding(.vertical, 8)
  }

  private var awake: some View {
    let on = wanted ?? (pane != nil || chat.state == .awake)
    return VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 10) {
        VStack(alignment: .leading, spacing: 1) {
          Txt(L("ตื่นไว้ตลอด", "Keep awake"), .row, T.text)
          Txt(on ? L("ตอบได้ทันที", "Answers at once") : L("จะตื่นเมื่อมีข้อความ", "A message wakes it"), .small, T.text2)
        }
        Spacer(minLength: 0)
        if wanted != nil { SpinArc(T.text2).frame(width: 13, height: 13) }
        Toggle("", isOn: Binding(get: { on }, set: set)).toggleStyle(.switch).controlSize(.small).labelsHidden().tint(T.accent).hand().disabled(wanted != nil).accessibilityLabel(L("ตื่นไว้ตลอด", "Keep awake"))
      }
      if asking {
        Txt(L("กำลังทำงานอยู่ ถ้าให้หลับ งานนี้จะหยุด", "It is working. Sleep stops this work."), .small, T.text).fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 8) {
          Button(L("ให้ทำต่อ", "Let it work")) { asking = false }.buttonStyle(Capsuled(kind: .bordered, height: 26))
          Button(L("ให้หลับ", "Sleep now")) { asking = false; sleep() }.buttonStyle(Capsuled(kind: .bordered, height: 26))
        }
      }
    }.padding(.horizontal, 12).padding(.vertical, 8)
  }
  private func set(_ on: Bool) { if on { change(true) { try await nav.store.wake(chat.id) } } else if chat.state.isWorking { asking = true } else { sleep() } }
  private func sleep() { change(false) { try await nav.store.sleep(chat.id) } }
  private func change(_ to: Bool, _ work: @escaping () async throws -> Void) {
    wanted = to
    Task { do { try await work() } catch { nav.store.conversation(chat.id).problem = error.localizedDescription }; wanted = nil }
  }
}

/// copies, and says so for a moment by its sign
struct SurfaceCopy: View {
  let text: String, words: String
  @State private var done = false
  var body: some View {
    IconButton(symbol: done ? "checkmark" : "doc.on.doc", words: done ? L("คัดลอกแล้ว", "Copied") : words, size: 24) {
      Mac.copy(text)
      done = true
      Task { try? await Task.sleep(for: .seconds(1.4)); done = false }
    }
  }
}
