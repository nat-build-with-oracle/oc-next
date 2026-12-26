import OracleCore
import OracleKit
import SwiftUI

/// give an oracle something to do on its own
struct JobSheet: View {
  let nav: Nav
  @State private var form: NewJobForm
  @State private var detail = ComposerFocus()
  /// choosing somebody else, in place
  @State private var picking = false
  @State private var words = ""
  @State private var busy = false
  @State private var problem: String?
  init(nav: Nav, from: ChatID?) { self.nav = nav; _form = State(initialValue: NewJobForm(nav.store, for: from)) }

  var body: some View {
    if form.workers.isEmpty {
      Dialog(nav: nav, title: L("ยังไม่มีใครรับงานได้", "Nobody can take tasks yet"), words: L("งานมอบได้เฉพาะ oracle ที่อยู่ในทีม เพิ่ม oracle เข้าทีมใน purrbot ก่อน", "Only an oracle in a team can take a task. Add one to a team in purrbot first.")) { EmptyView() }
    } else {
      Dialog(nav: nav, title: L("มอบงานใหม่", "New task"), words: L("oracle ไปทำเอง เสร็จแล้วผลอยู่ในหน้า “งาน”", "The oracle does it on its own; the result shows under Tasks."), main: L("มอบงาน", "Give task"), can: form.canMake && !picking, busy: busy, problem: problem, action: make) {
        Labelled(label: L("ให้ใครทำ", "Who does it")) { if picking { picker } else { worker } }
        if !picking {
          Labelled(label: L("ให้ทำอะไร", "What to do")) {
            FieldBox(on: !detail.isOn) {
              KeyField(L("เช่น ตรวจว่าไฟล์สำรองเปิดได้จริง", "For example: check that the backups open"), text: $form.title, size: 14, color: T.text, hint: T.text3) { k in
                switch k { case .take: make(); return true; case .down: detail.take(); return true; case .escape: nav.escape(); return true; default: return false }
              }.frame(minHeight: 22)
            }
          }
          Labelled(label: L("รายละเอียด", "Details"), note: L("ไม่ใส่ก็ได้", "optional")) {
            GrowField(text: $form.detail, focus: detail, placeholder: L("อยากได้ผลแบบไหน ห้ามแตะอะไร", "What a good result is, and what to leave alone"), lines: 5, takesFocus: false, send: make) { nav.escape() }
          }
          HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 0) { Txt(L("เริ่มทำทันที", "Start right away"), .preview, T.text); Txt(form.run ? L("ปิดไว้ถ้าอยากกดเริ่มเอง", "Turn off to start it yourself later") : L("จะรออยู่ในรายการจนกว่าคุณกดเริ่ม", "It waits on the list until you start it"), .small, T.text3) }
            Spacer(minLength: 0)
            Toggle("", isOn: $form.run).labelsHidden().toggleStyle(GreenSwitch()).accessibilityLabel(L("เริ่มทำทันที", "Start right away")).hand()
          }
        }
      }
    }
  }

  private var worker: some View {
    let c = form.worker.flatMap { nav.store.chat($0) }
    return HStack(spacing: 10) {
      if let c {
        ChatFace(chat: c, size: 32)
        VStack(alignment: .leading, spacing: 0) { Txt(c.name, Role.preview.weight(.semibold), T.text).lineLimit(1); if let a = c.about { Txt(a, .small, T.text3).lineLimit(1) } }
      } else {
        VStack(alignment: .leading, spacing: 0) { Txt(Say.noWorker, Role.preview.weight(.semibold), T.text2); Txt(Say.whoCan, .small, T.text3) }
      }
      Spacer(minLength: 0)
      if form.workers.count > 1 { Button(c == nil ? L("เลือก", "Choose") : L("เปลี่ยน", "Change")) { words = ""; picking = true }.buttonStyle(SoftButton(height: 28)).help(L("ให้คนอื่นทำ", "Give it to somebody else")) }
    }.padding(.horizontal, 10).padding(.vertical, 6).background(T.page, in: .rect(cornerRadius: 10, style: .continuous))
  }
  private var found: [Chat] { let w = words.trimmingCharacters(in: .whitespaces).lowercased(); return form.workers.filter { w.isEmpty || $0.name.lowercased().contains(w) || ($0.about ?? "").lowercased().contains(w) } }
  private var picker: some View {
    let found = found
    return VStack(spacing: 6) {
      FieldBox(on: true) {
        KeyField(L("พิมพ์ชื่อหรือเรื่องที่ถนัด", "Type a name or a skill"), text: $words, size: 14, color: T.text, hint: T.text3) { k in
          switch k { case .take: if let c = found.first { pick(c) }; return true; case .escape: picking = false; return true; default: return false }
        }.frame(minHeight: 22)
      }
      HugScroll(max: 280) {
        LazyVStack(spacing: 0) {
          if found.isEmpty { Txt(L("ไม่พบ", "Nobody found"), .preview, T.text3).padding(.vertical, 18).frame(maxWidth: .infinity) }
          ForEach(Array(found.enumerated()), id: \.element.id) { i, c in PersonRow(chat: c, on: form.worker == c.id, team: nav.store.teams.first { $0.id == c.team }?.name, next: i == 0 && !words.isEmpty, tint: i % 2 == 1, many: false) { pick(c) } }
        }
      }.clipShape(.rect(cornerRadius: 12, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(T.strongLine, lineWidth: 1))
    }
  }
  private func pick(_ c: Chat) { form.worker = c.id; picking = false }
  /// done: the page with the tasks, the new one open.
  /// Not form.make: it passes the team's name of an oracle ("b:home/…"), which store.newJob does not find when the oracle
  /// also has a chat of its own, and then nothing happens
  private func make() {
    guard form.canMake, !busy, !picking, let who = form.worker else { return }
    let store = nav.store, old = Set(store.jobs.map(\.id))
    busy = true
    problem = nil
    Task {
      do {
        try await store.newJob(for: who, title: form.title.trimmingCharacters(in: .whitespacesAndNewlines), detail: form.detail.trimmingCharacters(in: .whitespacesAndNewlines), run: form.run)
        TasksPlace.shared.only = nil
        TasksPlace.shared.open = store.jobs.first { !old.contains($0.id) }?.id
        nav.sheet = nil
        nav.page = .tasks
      } catch { problem = Say.problem(error.localizedDescription) }
      busy = false
    }
  }
}
