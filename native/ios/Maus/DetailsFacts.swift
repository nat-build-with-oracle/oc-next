import OracleCore
import OracleKit
import SwiftUI

/// model, memory, limits, folder and branch: only what is really known
struct DetailsFacts: View {
  let chat: Chat, nav: Nav
  @State private var health: Health?
  @State private var copied = false
  var body: some View {
    PaperBlock {
      if chat.kind == .topic, let p = chat.parent.flatMap({ nav.store.chat($0) }) {
        Button { nav.go(p.id) } label: { PaperLine("Oracle") { HStack(spacing: 8) { FaceView(p.face, size: 28); Txt(p.name, .body, T.text2).lineLimit(1); Chevron(open: false) } } }.buttonStyle(Press(shape: Rectangle())).accessibilityHint(L("เปิดแชทหลัก", "Opens the main chat"))
      }
      if !(chat.kind == .session && health?.model == nil) { model }
      if let c = health?.context { memory(c) }
      if let l = health?.limit, !l.isEmpty { warning(L("โควตา", "Limit"), l) }
      if let l = health?.login, !l.isEmpty { warning(L("ล็อกอิน", "Login"), l) }
      if let p = chat.place {
        Button { Clip.copy(p.cwd); copied = true; Task { try? await Task.sleep(for: .seconds(1.4)); copied = false } } label: {
          PaperLine(L("โฟลเดอร์", "Folder")) { HStack(spacing: 8) { if copied { value(L("คัดลอกแล้ว", "Copied")) } else { ViewThatFits(in: .horizontal) { value(p.folder).fixedSize(); value((p.folder as NSString).lastPathComponent) } }; Image(systemName: copied ? "checkmark" : "doc.on.doc").font(.system(size: 14)).foregroundStyle(T.text2).contentTransition(.symbolEffect(.replace)).accessibilityHidden(true) } }
        }.buttonStyle(Press(shape: Rectangle())).accessibilityHint(L("คัดลอกที่อยู่โฟลเดอร์", "Copies the path"))
        if let b = p.branch { PaperLine(L("สาขา git", "Git branch")) { value(b) } }
        if p.pane != nil { PaperLine("herdr") { value([p.hsession, p.pane].compactMap { $0 }.joined(separator: " · ")) } }
      }
    }
    // asked again when a turn ends: then its memory has grown
    .task(id: "\(chat.session ?? "")\(chat.state.isWorking)") { let h = await nav.store.health(chat.id); if !Task.isCancelled { health = h } }
  }
  private func value(_ s: String) -> some View { Txt(s, .body, T.text2).lineLimit(1).truncationMode(.middle) }
  private func warning(_ name: String, _ words: String) -> some View { VStack(alignment: .leading, spacing: 2) { Txt(name, .body, T.text); Txt(words, .preview, T.needs).whole() }.padding(.horizontal, 16).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine) }

  /// a session in a herdr pane keeps the model it was started with: there it is a fact and not a choice
  @ViewBuilder private var model: some View {
    let picked = nav.store.model(of: chat.id), now = nav.store.models.first { $0.id == picked }?.name
    if chat.place?.pane != nil || nav.store.models.isEmpty || chat.kind == .session {
      VStack(alignment: .leading, spacing: 0) {
        PaperLine(L("โมเดล", "Model")) { value(Say.model(health?.model)) }.mark(.model)
        if chat.place?.pane != nil, chat.kind != .session { Txt(L("ตอนนี้เปิดอยู่ใน herdr เปลี่ยนได้เมื่อหลับแล้ว", "Open in herdr now. It can be changed once it sleeps."), .small, T.text2).whole().padding(.horizontal, 16).padding(.top, -8).padding(.bottom, 12) }
      }
    } else {
      let name = now ?? (health?.model).map { Say.model($0) } ?? L("ค่าเริ่มต้น", "Default")
      Menu {
        Section(L("ใช้ตั้งแต่ข้อความถัดไป", "From the next message on")) {
          ForEach(nav.store.models) { m in Toggle(isOn: Binding { m.id == (picked ?? "default") } set: { _ in nav.store.setModel(m.id, for: chat.id) }) { Text(m.name); if let a = m.about { Text(a) } } }
        }
      } label: { PaperLine(L("โมเดล", "Model")) { HStack(spacing: 6) { value(name); ChooseSign() } }.contentShape(Rectangle()) }
        .buttonStyle(Press(shape: Rectangle())).mark(.model).accessibilityLabel(L("โมเดล \(name)", "Model \(name)"))
    }
  }
  private func memory(_ part: Double) -> some View {
    let full = part >= 0.8, ink = full ? T.needs : T.text2, percent = Int((part * 100).rounded())
    return PaperLine(L("ความจำที่ใช้", "Memory used")) {
      HStack(spacing: 10) {
        Capsule().fill(T.ink(0.1)).frame(width: 72, height: 6).overlay(alignment: .leading) { Capsule().fill(ink).frame(width: max(6, 72 * min(1, part)), height: 6) }.accessibilityHidden(true)
        Text("\(percent)%").role(.body).monospacedDigit().foregroundStyle(ink)
      }
    }.accessibilityElement(children: .ignore).accessibilityLabel(L("ใช้ความจำไป \(percent) เปอร์เซ็นต์", "\(percent) percent of its memory used"))
  }
}

/// who sits in a group; each opens its own chat
struct DetailsMembers: View {
  let chat: Chat, nav: Nav
  var body: some View {
    PaperBlock(L("ในกลุ่มนี้", "In this group")) {
      ForEach(chat.members) { m in
        // the room knows its members by their team names; the chat may be an oracle of the list
        let own = nav.store.chats.values.first { $0.bot == "b:\(chat.team ?? "")/\(m.id)" }
        Button { if let own { nav.go(own.id) } } label: {
          HStack(spacing: 14) {
            if let own { StateFace(chat: own, size: 40, ground: T.sheet) } else { FaceView(m.face, size: 40) }
            VStack(alignment: .leading, spacing: 0) {
              Txt(m.name, .name, T.text).lineLimit(2)
              if let a = own?.about { Txt(a, .preview, T.text2).lineLimit(2).multilineTextAlignment(.leading) }
            }
            Spacer(minLength: 0)
            if own?.leads == true { Txt(L("หัวหน้า", "Lead"), .small, T.text2).padding(.horizontal, 10).padding(.vertical, 3).background(T.ink(0.06), in: .capsule).fixedSize() }
            if own != nil { Chevron(open: false) }
          }.padding(.horizontal, 16).padding(.vertical, 10).frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        }.buttonStyle(Press(shape: Rectangle(), fades: false)).disabled(own == nil)
      }
    }
  }
}

/// an oracle's topics, and a new one
struct DetailsTopics: View {
  let chat: Chat, nav: Nav
  @State private var all = false
  var body: some View {
    let topics = nav.store.topics(of: chat.id), few = 5, cut = topics.count > few + 1 && !all
    PaperBlock(L("เรื่อง", "Topics"), note: topics.isEmpty ? L("เรื่องคือแชทแยกอีกอันกับ \(chat.name) เริ่มจากศูนย์", "A topic is another chat with \(chat.name), with nothing in it yet") : nil) {
      ForEach(cut ? Array(topics.prefix(few)) : topics) { t in
        Button { nav.go(t.id) } label: {
          HStack(spacing: 10) {
            Txt(Say.name(t), Role.body.weight(t.unread ? .semibold : .regular), T.text).lineLimit(2).multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if t.needsYou { Txt(L("รอคุณตอบ", "Waiting"), .small.weight(.medium), T.needs).fixedSize() }
            else if case .working(_, let since) = t.state { SpinArc(Tint.of(t.face).name, width: 2).frame(width: 14, height: 14); RunningClock(since: since).role(.small).foregroundStyle(T.text2) }
            else { if t.unread { CountBadge(n: max(1, t.news)) }; Txt(Say.time(t.at), .small, T.text2).fixedSize() }
          }.padding(.horizontal, 16).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        }.buttonStyle(Press(shape: Rectangle())).contextMenu { RowMenu(nav: nav, chat: t) }
      }
      if cut { Button { all = true } label: { Txt(L("ดูทั้ง \(topics.count) เรื่อง", "Show all \(topics.count)"), .body, T.accentText).padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading) }.buttonStyle(Press(shape: Rectangle())) }
      PaperButton("plus.bubble", L("เรื่องใหม่", "New topic")) { nav.newTopic(with: chat.id) }
    }
  }
}

/// the tasks of a team's oracle, what is open first
struct DetailsJobs: View {
  let chat: Chat, nav: Nav
  var body: some View {
    let jobs = nav.store.jobs(of: chat.id).sorted(by: TaskOrder.before), few = 4
    PaperBlock(L("งาน", "Tasks")) {
      ForEach(jobs.prefix(few)) { j in
        Button { TaskOrder.shared.open = [j.id]; nav.panel = nil; nav.page = .tasks } label: {
          HStack(spacing: 12) {
            TaskMark(state: j.state)
            Txt(j.title, .body, T.text).lineLimit(2).multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Txt(Say.job(j.state), .small, j.state == .failed ? T.danger : T.text2).fixedSize()
          }.padding(.horizontal, 16).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        }.buttonStyle(Press(shape: Rectangle()))
      }
      if jobs.count > few { PaperButton("checklist", L("ดูงานทั้งหมด", "All tasks"), goes: true) { nav.panel = nil; nav.page = .tasks } }
      PaperButton("plus", L("มอบงานใหม่", "Give a new task")) { nav.sheet = .newJob(chat.id) }
    }
  }
}
