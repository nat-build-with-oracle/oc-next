import OracleCore
import OracleKit
import SwiftUI

/// a new task: who, what, and whether it starts now
struct SheetsJob: View {
  let nav: Nav
  @State private var form: NewJobForm
  init(nav: Nav, chat: ChatID?) { self.nav = nav; _form = State(initialValue: NewJobForm(nav.store, for: chat)) }
  @State private var busy = false
  @State private var problem: String?
  /// not form.make: it names a team's oracle by its team name, the store looks for the chat's id, and the task is lost
  /// without a word when that oracle is also one of the list
  private func make() {
    guard form.canMake, !busy, let w = form.worker else { return }
    busy = true
    problem = nil
    Task {
      do {
        try await nav.store.newJob(for: w, title: form.title.trimmingCharacters(in: .whitespacesAndNewlines), detail: form.detail.trimmingCharacters(in: .whitespacesAndNewlines), run: form.run)
        nav.sheet = nil
        TasksState.shared.only = nil
        nav.page = .tasks
      } catch { problem = Say.problem(error.localizedDescription) }
      busy = false
    }
  }
  var body: some View {
    if form.workers.isEmpty {
      SheetShell(nav: nav, title: L("มอบงานใหม่", "New task"), main: L("เข้าใจแล้ว", "Got it"), why: L("มอบงานได้เฉพาะ oracle ที่อยู่ในทีม จัดทีมใน purrbot ก่อน แล้วรายชื่อจะขึ้นเอง", "Only oracles in a team can take a task. Make a team in purrbot, and they show up here."), act: { nav.sheet = nil; nav.focus.take() }) { EmptyView() }
    } else {
      SheetShell(nav: nav, title: L("มอบงานใหม่", "New task"), main: L("มอบงาน", "Give the task"), why: L("oracle จะไปทำเอง เสร็จแล้วผลอยู่ในหน้างาน", "It works on its own. The result shows up under Tasks."), can: form.canMake && !busy, busy: busy, problem: problem, act: make) {
        SheetPart(name: L("ให้ใครทำ", "Who does it")) { who }
        SheetPart(name: L("ทำอะไร", "What to do")) { SheetLine(nav: nav, hint: L("เช่น ตรวจว่าไฟล์สำรองเปิดได้จริง", "For example: check that the backup really opens"), text: $form.title, act: make) }
        SheetPart(name: L("รายละเอียด", "Details"), hint: L("ไม่ใส่ก็ได้", "optional")) { SheetsText(text: $form.detail, hint: L("สิ่งที่ควรรู้ และอยากได้ผลแบบไหน", "What it should know, and what you want back")) }
        Toggle(isOn: $form.run) { Txt(L("เริ่มทำทันที", "Start right away"), .body, T.text).frame(maxWidth: .infinity, alignment: .leading) }.toggleStyle(.switch).tint(T.accent).hand().help(L("ถ้าปิด งานจะรออยู่ในรายการจนกว่าคุณจะกดเริ่ม", "When off, it waits on the list until you start it"))
      }
    }
  }
  /// teams as groups of one menu: that stays usable with a hundred of them
  private var who: some View {
    let now = form.worker.flatMap { nav.store.chat($0) }
    return SheetField(height: 44) {
      HStack(spacing: 10) {
        if let now {
          FaceView(now.face, size: 28)
          VStack(alignment: .leading, spacing: 0) { Txt(now.name, .cardTitle, T.text).lineLimit(1); if let a = now.about { Txt(a, .small, T.text2).lineLimit(1) } }
        } else {
          VStack(alignment: .leading, spacing: 0) { Txt(Say.noWorker, .cardTitle, T.text2); Txt(Say.whoCan, .small, T.text2) }
        }
        Spacer(minLength: 0)
        Image(systemName: "chevron.up.chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(T.text2)
      }.padding(.vertical, 4)
    }.opensMenu(L("ให้ใครทำ: \(now?.name ?? Say.noWorker)", "Who does it: \(now?.name ?? Say.noWorker)"), L("เลือก oracle", "Pick an oracle")) {
      ForEach(nav.store.teams.filter { !$0.bots.isEmpty }) { t in
        let bots = nav.store.bots(of: t.id).filter { $0.bot != nil }
        if nav.store.teams.count > 4 { Menu(t.name) { ForEach(bots) { choice($0) } } } else { Section(t.name) { ForEach(bots) { choice($0) } } }
      }
    }
  }
  private func choice(_ c: Chat) -> some View { Button { form.worker = c.id } label: { Text((c.id == form.worker ? "✓ " : "") + c.name); if let a = c.about { Text(a) } } }
}

/// several lines of text; Return makes a new one
private struct SheetsText: View {
  @Binding var text: String
  let hint: String
  var body: some View {
    TextEditor(text: $text).font(.system(size: 14)).foregroundStyle(T.text).scrollContentBackground(.hidden).scrollIndicators(.never).padding(.horizontal, 7).padding(.vertical, 8).frame(height: 92)
      .overlay(alignment: .topLeading) { if text.isEmpty { Txt(hint, Role(14, line: 18, thai: 21), T.text3).padding(.horizontal, 12).padding(.vertical, 7).allowsHitTesting(false).accessibilityHidden(true) } }
      .background(T.page, in: .rect(cornerRadius: 8, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(T.ink(0.22), lineWidth: 1)).accessibilityLabel(hint)
  }
}
