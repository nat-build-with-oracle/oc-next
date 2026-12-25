import OracleCore
import OracleKit
import SwiftUI

/// model, context, limits, folder and branch: only what is really known
struct DetailsFacts: View {
  let chat: Chat, nav: Nav
  @State private var health: Health?
  private enum Fact: Hashable { case model, context, limit, login, folder, branch, pane, parent }

  var body: some View {
    let facts = facts
    DetailsRows(facts) { _, f in fact(f).padding(.horizontal, 12).padding(.vertical, 6).frame(minHeight: 40) }
      // asked again when a turn ends: then the context has grown
      .task(id: "\(chat.session ?? "")\(chat.state.isWorking)") { let h = await nav.store.health(chat.id); if !Task.isCancelled { health = h } }
  }
  private var facts: [Fact] {
    var out: [Fact] = []
    if chat.kind == .topic { out.append(.parent) }
    if !(chat.kind == .session && health?.model == nil) { out.append(.model) }
    if health?.context != nil { out.append(.context) }
    if health?.limit?.isEmpty == false { out.append(.limit) }
    if health?.login?.isEmpty == false { out.append(.login) }
    if let p = chat.place { out.append(.folder); if p.branch != nil { out.append(.branch) }; if p.pane != nil { out.append(.pane) } }
    return out
  }
  @ViewBuilder private func fact(_ f: Fact) -> some View {
    switch f {
    case .parent: if let p = chat.parent.flatMap({ nav.store.chat($0) }) { line("Oracle") { Button { nav.go(p.id) } label: { HStack(spacing: 6) { FaceView(p.face, size: 20); Text(p.name) } }.buttonStyle(Pill(height: 28)).help(L("เปิดแชทหลักของ \(p.name)", "Open the main chat with \(p.name)")) } }
    case .model: line(L("โมเดล", "Model")) { model }
    case .context: if let c = health?.context { line(L("ความจำที่ใช้", "Context used")) { context(c) } }
    case .limit: long(L("โควตา", "Limit"), health?.limit ?? "")
    case .login: long(L("ล็อกอิน", "Login"), health?.login ?? "")
    case .folder: if let p = chat.place { line(L("โฟลเดอร์", "Folder")) { HStack(spacing: 2) { value(p.folder).truncationMode(.middle).help(p.cwd); CardsCopy(text: p.cwd, words: L("คัดลอกที่อยู่โฟลเดอร์", "Copy the path")); RoundButton(symbol: "folder", words: L("เปิดใน Finder", "Show in Finder"), size: 24) { Mac.reveal(p.cwd) } } } }
    case .branch: line(L("สาขา git", "Git branch")) { value(chat.place?.branch ?? "").help(chat.place?.branch ?? "") }
    case .pane: line("herdr") { value([chat.place?.hsession, chat.place?.pane].compactMap { $0 }.joined(separator: " · ")) }
    }
  }
  private func value(_ s: String) -> some View { Txt(s, .body, T.text).lineLimit(1).textSelection(.enabled) }
  private func line<V: View>(_ name: String, @ViewBuilder _ v: () -> V) -> some View { HStack(spacing: 10) { Txt(name, .body, T.text2).fixedSize(); Spacer(minLength: 0); v() } }
  private func long(_ name: String, _ words: String) -> some View { VStack(alignment: .leading, spacing: 1) { Txt(name, .body, T.text2); Txt(words, .body, T.needs).fixedSize(horizontal: false, vertical: true) }.frame(maxWidth: .infinity, alignment: .leading) }

  /// a session in a herdr pane keeps the model it was started with: there it is a fact and not a choice
  @ViewBuilder private var model: some View {
    let picked = nav.store.model(of: chat.id), now = nav.store.models.first { $0.id == picked }?.name
    if chat.place?.pane != nil || nav.store.models.isEmpty || chat.kind == .session { value(Say.model(health?.model)).help(L("เปลี่ยนได้เมื่อไม่ได้เปิดอยู่ใน herdr", "Can be changed when it is not open in herdr")) }
    else {
      let name = now ?? (health?.model).map { Say.model($0) } ?? L("ค่าเริ่มต้น", "Default")
      Button {} label: { HStack(spacing: 6) { Text(name); Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)) } }.buttonStyle(Pill(height: 28))
        .opensMenu(L("โมเดล: \(name)", "Model: \(name)"), L("ใช้ตั้งแต่ข้อความถัดไป", "From the next message on")) {
        ForEach(nav.store.models) { m in
          Button { nav.store.setModel(m.id, for: chat.id) } label: { Text((m.id == (picked ?? "default") ? "✓ " : "") + m.name); if let a = m.about { Text(a) } }
        }
      }
    }
  }
  private func context(_ part: Double) -> some View {
    let full = part >= 0.8, ink = full ? T.needs : T.text2
    return HStack(spacing: 8) {
      Capsule().fill(T.ink(0.10)).frame(width: 64, height: 5).overlay(alignment: .leading) { Capsule().fill(ink).frame(width: max(5, 64 * min(1, part)), height: 5) }.accessibilityHidden(true)
      Text("\(Int((part * 100).rounded()))%").font(Role.body.font).monospacedDigit().foregroundStyle(full ? T.needs : T.text)
    }.help([health?.used, health?.window].allSatisfy { $0 != nil } ? L("ใช้ไป \(Say.thousands(health?.used)) จาก \(Say.thousands(health?.window))", "\(Say.thousands(health?.used)) of \(Say.thousands(health?.window)) used") : "")
  }
}

/// what it wants to do, line by line, as it ticks it off
struct DetailsPlan: View {
  let plan: [Todo], busy: Bool
  @State private var all = false
  var body: some View {
    let done = plan.filter { $0.state == .done }.count, cut = plan.count > 7 && !all
    // what is being done now must be in sight, also in a long plan
    let from = cut ? max(0, min(plan.count - 6, (plan.firstIndex { $0.state != .done } ?? 0) - 1)) : 0
    VStack(alignment: .leading, spacing: 4) {
      DetailsLabel(L("แผน เสร็จ \(done) จาก \(plan.count)", "Plan, \(done) of \(plan.count) done")) { if plan.count > 7 { DetailsMore(all ? L("ย่อ", "Less") : L("ดูทั้งหมด", "Show all")) { all.toggle() } } }
      DetailsRows(cut ? Array(plan[from..<(from + 6)]) : plan) { _, t in
        HStack(alignment: .top, spacing: 8) {
          mark(t.state).frame(width: 16, height: 20)
          Txt(t.text, .body, t.state == .doing ? T.text : T.text2).strikethrough(t.state == .done, color: T.text3).fixedSize(horizontal: false, vertical: true)
        }.padding(.horizontal, 12).padding(.vertical, 7)
      }
    }
  }
  @ViewBuilder private func mark(_ s: Todo.State) -> some View {
    switch s {
    case .done: Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(T.success).accessibilityLabel(L("เสร็จ", "Done"))
    case .doing: if busy { SpinArc(T.text2, width: 1.5).frame(width: 13, height: 13) } else { Image(systemName: "circle.lefthalf.filled").font(.system(size: 12)).foregroundStyle(T.text2) }
    case .todo: Circle().strokeBorder(T.text3, lineWidth: 1).frame(width: 12, height: 12).accessibilityLabel(L("รอทำ", "To do"))
    }
  }
}
