import OracleCore
import OracleKit
import SwiftUI

/// give an oracle something to do on its own: what, who, and start now or later
struct JobForm: View {
  let nav: Nav
  @State private var form: NewJobForm
  @State private var picking = false
  private enum Field { case title, more }
  @FocusState private var typing: Field?
  init(nav: Nav, from: ChatID?) { self.nav = nav; _form = State(initialValue: NewJobForm(nav.store, for: from)) }
  private func make() {
    let before = Set(nav.store.jobs.map(\.id))
    form.make { TaskChoice.shared.open = nav.store.jobs.first { !before.contains($0.id) }?.id; nav.sheet = nil; nav.page = .tasks }
  }
  var body: some View {
    Sheeted(L("มอบงานใหม่", "New task"), close: { nav.closeForm() }) {
      if form.workers.isEmpty {
        NoWorkers()
      } else {
        SheetPage {
          VStack(alignment: .leading, spacing: 12) {
            SectionWord(L("งาน", "Task"))
            FormField(hint: L("เช่น สรุปยอดขายเดือนนี้", "For example: sum up this month's sales"), text: $form.title, name: L("งาน", "Task"), done: make).focused($typing, equals: .title)
            FormField(hint: L("ต้องการอะไร ใช้ไฟล์ไหน ส่งผลแบบไหน (ไม่ใส่ก็ได้)", "What you need, which files, what to report (optional)"), text: $form.detail, name: L("รายละเอียดของงาน", "More about the task"), tall: true).focused($typing, equals: .more)
          }
          SheetPart(L("ให้ใครทำ", "Who does it")) { who }
          SheetPart("") {
            Toggle(isOn: $form.run) { VStack(alignment: .leading, spacing: 0) { Txt(L("เริ่มทันที", "Start now"), .row, T.text); Txt(form.run ? L("oracle จะลงมือเลย", "The oracle begins right away") : L("เก็บไว้ในรายการ เริ่มเองทีหลัง", "It stays on the list until you start it"), .preview, T.text2) } }.tint(T.accent).frame(minHeight: 52)
          }
        }
        .foot { FormFoot(words: form.run ? L("มอบงานและเริ่มเลย", "Give the task and start") : L("มอบงาน", "Give the task"), problem: form.problem, busy: form.busy, ready: form.canMake, run: make) }
        .navigationDestination(isPresented: $picking) { WhoPicker(nav: nav, people: form.workers) { if let id = $0 { form.worker = id }; picking = false } }
      }
    }.onAppear { if ComposerFocus.hasKeys { typing = .title } }
  }
  private var who: some View {
    let c = form.worker.flatMap { nav.store.chat($0) }
    // with a cursor left behind iOS brings the keyboard back after the list, and the button at the foot stays under it
    return Button { typing = nil; picking = true } label: {
      HStack(spacing: 12) {
        if let c { FaceView(c.face, size: 36).frame(width: 40) } else { Sign("person", 17, T.text2).frame(width: 36, height: 36).background(T.field, in: .circle).frame(width: 40) }
        VStack(alignment: .leading, spacing: 0) {
          Txt(c.map(Say.name) ?? Say.noWorker, .row.weight(.medium), T.text).few()
          // the chat one came from can take no task: nobody is picked for them
          if let a = c == nil ? Say.whoCan : c?.about { Txt(a, .preview, T.text2).few() }
        }
        Spacer(minLength: 4)
        Sign("chevron.right", 12, T.text3, weight: .medium)
      }.padding(.vertical, 8).frame(minHeight: 60)
    }.buttonStyle(RowPress()).accessibilityElement(children: .combine).accessibilityHint(c == nil ? "" : L("เลือก oracle อื่น", "Picks another oracle"))
  }
}

/// one oracle out of all that can take a task
private struct WhoPicker: View {
  let nav: Nav
  @State private var model: PaletteModel
  @Environment(\.ground) private var ground
  init(nav: Nav, people: [Chat], done: @escaping (ChatID?) -> Void) {
    self.nav = nav
    let team = Dictionary(nav.store.teams.map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
    _model = State(initialValue: PaletteModel(close: { done(nil) }) { words in
      let w = words.trimmingCharacters(in: .whitespaces).lowercased()
      let hits = people.filter { c in w.isEmpty || [c.name, c.about ?? "", team[c.team ?? ""] ?? ""].contains { $0.lowercased().contains(w) } }
      return hits.isEmpty ? [] : [PaletteSection(title: "", items: hits.map { c in PaletteItem(id: c.id, title: Say.name(c), hint: [team[c.team ?? ""], c.about].compactMap { $0 }.joined(separator: " · "), face: c.face) { done(c.id) } })]
    })
  }
  var body: some View {
    PickList(model: model, nav: nav, hint: L("ค้นชื่อหรือทีม", "Search a name or a team"), advice: L("ลองชื่อ ทีม หรือสิ่งที่ oracle นั้นทำ", "Try a name, a team, or what it does"))
      .background(ground.ignoresSafeArea()).navigationTitle(L("ให้ใครทำ", "Who does it")).navigationBarTitleDisplayMode(.inline)
  }
}
