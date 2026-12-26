import OracleCore
import OracleKit
import SwiftUI

/// tasks are for the oracles of a team, and there is none
struct NoWorkers: View {
  var body: some View { Nothing("person.3", L("ยังมอบงานไม่ได้", "No one can take tasks yet"), L("มอบงานได้เฉพาะ oracle ที่อยู่ในทีม จัดทีมใน purrbot ก่อน แล้วรายชื่อจะขึ้นเอง", "Only oracles in a team can take a task. Make a team in purrbot, and they show up here.")) }
}

/// a new task: who, what, and whether it starts now
struct JobForm: View {
  let nav: Nav
  @State private var form: NewJobForm
  @Environment(\.dynamicTypeSize) private var reader
  init(nav: Nav, chat: ChatID?) { self.nav = nav; _form = State(initialValue: NewJobForm(nav.store, for: chat)) }
  var body: some View {
    PaperPage(L("มอบงานใหม่", "New task")) {
      if !nav.canGiveJob { NoWorkers() }
      else {
        PaperBlock(L("ให้ใครทำ", "Who does it")) { who }
        PaperBlock(L("ทำอะไร", "What to do")) {
          // a hint has one line: with very large words only the example itself fits
          WordsField(reader.isAccessibilitySize ? L("ตรวจไฟล์สำรอง", "Check the backup") : L("เช่น ตรวจว่าไฟล์สำรองเปิดได้", "For example, check the backup"), text: $form.title, lines: 1...4).fieldGround()
          WordsField(L("รายละเอียด ไม่ใส่ก็ได้", "Details, optional"), text: $form.detail, lines: 3...10).fieldGround()
        }
        PaperBlock(note: form.run ? L("oracle จะไปทำเอง เสร็จแล้วผลอยู่ในหน้างาน", "It works on its own. The result shows up under Tasks.") : L("งานจะรออยู่ในรายการ จนกว่าคุณจะกดเริ่ม", "It waits on the list until you start it.")) {
          Toggle(isOn: $form.run) { Txt(L("เริ่มทำทันที", "Start right away"), .body, T.text).whole() }.tint(T.accent).fieldGround()
        }
      }
    } foot: {
      if nav.canGiveJob { FormFoot(words: L("มอบงาน", "Give the task"), can: form.canMake, busy: form.busy, problem: form.problem) { form.make { nav.panel = nil; nav.page = .tasks; nav.sheet = nil } } }
    }
  }
  /// teams as groups of one menu: that stays usable with a hundred of them
  private var who: some View {
    let now = form.worker.flatMap { nav.store.chat($0) }
    return Menu {
      ForEach(nav.store.teams.filter { !$0.bots.isEmpty }) { t in
        let bots = nav.store.bots(of: t.id).filter { $0.bot != nil }
        if nav.store.teams.count > 4 { Menu(t.name) { ForEach(bots) { choice($0) } } } else { Section(t.name) { ForEach(bots) { choice($0) } } }
      }
    } label: {
      HStack(spacing: 14) {
        if let now {
          FaceView(now.face, size: 44)
          VStack(alignment: .leading, spacing: 0) { Txt(now.name, .name, T.text).lineLimit(2); if let a = now.about { Txt(a, .preview, T.text2).lineLimit(2).multilineTextAlignment(.leading) } }
        } else {
          Image(systemName: "person").font(.system(size: 19, weight: .medium)).foregroundStyle(T.text2).frame(width: 44, height: 44).background(T.ink(0.06), in: .circle)
          VStack(alignment: .leading, spacing: 0) { Txt(Say.noWorker, .name, T.text); Txt(Say.whoCan, .preview, T.text2) }.multilineTextAlignment(.leading)
        }
        Spacer(minLength: 0)
        ChooseSign()
      }.padding(.horizontal, 16).padding(.vertical, 10).frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
    }.buttonStyle(Press(shape: Rectangle())).accessibilityLabel(L("ให้ใครทำ: \(now?.name ?? Say.noWorker)", "Who does it: \(now?.name ?? Say.noWorker)"))
  }
  private func choice(_ c: Chat) -> some View { Toggle(isOn: Binding { c.id == form.worker } set: { _ in form.worker = c.id }) { Text(c.name); if let a = c.about { Text(a) } } }
}
