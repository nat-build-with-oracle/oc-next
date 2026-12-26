import OracleCore
import OracleKit
import SwiftUI

/// the model, how full its memory is, limits, and where it works
struct DetailsEngine: View {
  let nav: Nav, chat: Chat
  var body: some View {
    let health = Condition.shared.of[chat.id]
    Part(L("การทำงาน", "How it runs")) {
      model
      if let h = health, let part = h.context { memory(h, part) }
      if let l = health?.limit { warning("hourglass", l) }
      if let l = health?.login { warning("person.badge.key", l) }
      if let p = chat.place, !p.cwd.isEmpty {
        fact(L("โฟลเดอร์", "Folder"), "folder", Who.folder(p), copies: p.cwd)
        if let b = p.branch, !b.isEmpty { fact(L("branch", "Branch"), "arrow.triangle.branch", b, copies: b) }
        if let pane = p.pane { fact(L("หน้าต่าง herdr", "herdr pane"), "macwindow", [p.hsession, pane].compactMap { $0 }.joined(separator: " · "), copies: pane) }
      }
    }
  }
  /// the running one, or the one chosen for the next message
  @ViewBuilder private var model: some View {
    let name = ModelChoices.name(of: chat, nav.store)
    if ModelChoices.can(chat, nav.store) {
      let name = name ?? Say.model(nil)
      Fact(label: L("โมเดล", "Model"), symbol: "cpu") {
        Menu { ModelChoices(store: nav.store, chat: chat) } label: { HStack(spacing: 6) { Text(name).lineLimit(1); Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold)) } }
          .buttonStyle(SoftButton(height: 36)).accessibilityLabel(L("โมเดล \(name)", "Model \(name)")).accessibilityHint(L("ใช้ตั้งแต่ข้อความถัดไป", "From the next message on"))
      }
    } else if let name { Fact(label: L("โมเดล", "Model"), symbol: "cpu") { Txt(name, .preview, T.text3) } }
  }
  private func fact(_ label: String, _ symbol: String, _ value: String, copies: String) -> some View {
    Fact(label: label, symbol: symbol) { HStack(spacing: 0) { Txt(value, .preview, T.text3).lines(1).truncationMode(.middle); CopyButton(what: copies) }.padding(.trailing, -12) }
  }
  private func memory(_ h: Health, _ part: Double) -> some View {
    let full = part >= 0.8
    return HStack(alignment: .top, spacing: 12) {
      Icon("gauge.with.needle", 16, T.text3).frame(minWidth: 24).padding(.top, 3)
      VStack(alignment: .leading, spacing: 7) {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          Txt(L("ความจำที่ใช้ไป", "Memory used"), .body, T.text)
          Spacer(minLength: 0)
          Txt("\(Int((part * 100).rounded()))%", .preview.weight(.semibold), full ? T.needsText : T.text).monospacedDigit()
        }
        Capsule().fill(T.ink(0.1)).frame(height: 8).overlay { GeometryReader { g in Capsule().fill(full ? T.needs : T.accent).frame(width: max(8, g.size.width * min(1, part))) } }
        if full { Txt(L("ใกล้เต็มแล้ว เริ่มเรื่องใหม่จะตอบได้ดีกว่า", "Almost full. A new topic will answer better"), .small, T.needsText).fixedSize(horizontal: false, vertical: true) }
        else if let u = h.used, let w = h.window { Txt(L("\(Say.thousands(u)) จาก \(Say.thousands(w)) token", "\(Say.thousands(u)) of \(Say.thousands(w)) tokens"), .small, T.text3).monospacedDigit() }
      }
    }.padding(.horizontal, 16).padding(.vertical, 12).accessibilityElement(children: .combine)
  }
  private func warning(_ symbol: String, _ words: String) -> some View {
    HStack(alignment: .top, spacing: 12) { Icon(symbol, 16, T.needsText).frame(minWidth: 24).padding(.top, 2); Txt(words, .preview, T.needsText).fixedSize(horizontal: false, vertical: true) }.padding(.horizontal, 16).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading).background(T.needs.opacity(0.1))
  }
}

/// what this oracle was given to do; only one that is in a team can take tasks
struct DetailsJobs: View {
  let nav: Nav, chat: Chat
  var body: some View {
    let jobs = nav.store.jobs(of: chat.id).sorted { $0.created > $1.created }
    Part(L("งานที่มอบไว้", "Tasks"), count: jobs.count) {
      ForEach(jobs.prefix(4)) { j in
        Button { TaskPlace.shared.show(j, nav) } label: {
          HStack(spacing: 12) {
            JobSign(state: TaskPlace.shared.state(j)).frame(minWidth: 24)
            Txt(j.title, .body, T.text).lines(2).multilineTextAlignment(.leading)
            Spacer(minLength: 4)
            Icon("chevron.right", 12, T.text3, .semibold)
          }.padding(.horizontal, 16).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 52)
        }.buttonStyle(PressStyle(radius: 0)).accessibilityValue(Say.job(j.state))
      }
      if jobs.count > 4 { DoRow(label: L("ดูงานทั้งหมด", "All tasks"), symbol: "list.bullet", opens: true) { TaskPlace.shared.show(nil, nav) } }
      DoRow(label: L("มอบงานให้ \(chat.name)", "Give \(chat.name) a task"), symbol: "plus") { nav.sheet = .newJob(chat.id) }
    }
  }
}

/// what one can switch and change
struct DetailsSwitches: View {
  let nav: Nav, chat: Chat
  /// asked to wake or sleep, not there yet
  @State private var waking: Bool?
  var body: some View {
    let s = nav.store, awake = chat.state != .asleep && chat.state != .failed, busy = chat.state.isWorking || chat.needsYou
    Part(L("แชทนี้", "This chat")) {
      if chat.kind != .session { SwitchRow(label: L("ปักหมุดไว้บนสุด", "Pin to the top"), symbol: "pin", isOn: Binding(get: { chat.pinned }, set: { _ in s.toggle(pin: chat.id) })) }
      SwitchRow(label: L("แจ้งเตือนจากแชทนี้", "Notify me about this chat"), symbol: "bell", isOn: Binding(get: { !chat.muted }, set: { _ in s.toggle(mute: chat.id) }))
      if chat.kind != .group, chat.kind != .session, chat.session != nil {
        let more = busy ? L("ทำงานอยู่ ให้หลับได้เมื่อเสร็จ", "It is at work. It can sleep when it is done") : L("ให้หลับแล้วแชทยังอยู่ พิมพ์เมื่อไหร่ก็ตื่น", "Asleep, the chat stays; a message wakes it")
        let isOn = Binding(get: { waking ?? awake }, set: { on in waking = on; if on { nav.wake(chat.id) } else { nav.sleep(chat.id) } })
        SwitchRow(label: L("ให้ตื่นไว้ ตอบเร็วขึ้น", "Keep awake, answers faster"), symbol: awake ? "sun.max" : "moon.zzz", more: more, isOn: isOn).disabled(busy || waking != nil)
      }
      if chat.kind == .topic { DoRow(label: L("เปลี่ยนชื่อเรื่อง", "Rename this topic"), symbol: "pencil", opens: true) { nav.sheet = .rename(chat.id) } }
      if chat.kind == .oracle || chat.kind == .bot { DoRow(label: L("รูปและสี", "Picture and colour"), symbol: "paintpalette", opens: true) { nav.sheet = .look(chat.id) } }
      if chat.kind == .topic || chat.kind == .group {
        let label = chat.kind == .topic ? L("ซ่อนเรื่องนี้", "Hide this topic") : L("ซ่อนกลุ่มนี้", "Hide this group")
        DoRow(label: label, symbol: "eye.slash", more: L("บทสนทนายังอยู่ เอากลับมาได้", "The conversation is kept; you can undo this")) {
          if nav.panelIsLayer { nav.panel = nil }
          JustHidden.hide(chat, nav)
        }
      }
    }
    .onChange(of: chat.id) { waking = nil }.onChange(of: awake) { waking = nil }
    // an answer that never comes must not leave the switch wrong
    .task(id: waking) { if waking != nil { try? await Task.sleep(for: .seconds(12)); if !Task.isCancelled { waking = nil } } }
  }
}
