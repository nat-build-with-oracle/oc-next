import OracleCore
import OracleKit
import SwiftUI

/// give an oracle something to do on its own: who, what, and start now or later
struct SheetsJob: View {
  let nav: Nav
  @State private var form: NewJobForm
  /// the list of people is open
  @State private var picking = false
  /// a new number puts the cursor back into the title
  @State private var turn = 0
  @State private var focus = ComposerFocus()
  init(nav: Nav, from: ChatID?) { self.nav = nav; _form = State(initialValue: NewJobForm(nav.store, for: from)) }
  // the form's own make() asks for "b:<team>/<bot>", which the core does not find for an oracle that also has its own chat:
  // then nothing happens and nobody is told. So the task goes out from here, under the chat's id.
  @State private var busy = false
  @State private var problem: String?
  private func make() {
    guard form.canMake, !busy, let w = form.worker else { return }
    busy = true
    problem = nil
    Task {
      do {
        let before = Set(nav.store.jobs.map(\.id))
        try await nav.store.newJob(for: w, title: form.title.trimmingCharacters(in: .whitespacesAndNewlines), detail: form.detail, run: form.run)
        TasksChoice.shared.open = nav.store.jobs.first { !before.contains($0.id) }?.id
        nav.sheet = nil
        nav.page = .tasks
      } catch { problem = Say.problem(error.localizedDescription) }
      busy = false
    }
  }

  var body: some View {
    @Bindable var form = form
    if form.workers.isEmpty {
      SheetsFrame(nav: nav, title: L("มอบงาน", "New task"), main: "", run: nil) {
        Txt(L("ยังไม่มี oracle ที่รับงานได้ เฉพาะ oracle ที่อยู่ในทีมเท่านั้นที่รับงานได้ เพิ่ม oracle เข้าทีมใน purrbot ก่อน", "No oracle can take tasks yet. Only oracles in a team take them: put one in a team in purrbot first."), .preview, T.text2).fixedSize(horizontal: false, vertical: true)
      }
    } else {
      SheetsFrame(nav: nav, title: L("มอบงาน", "New task"), main: L("มอบงาน", "Give the task"), problem: problem, busy: busy, ready: form.canMake, run: make) {
        SheetsPart(name: L("ให้ใครทำ", "Who does it")) {
          if picking { SheetsWho(nav: nav, people: form.workers) { if let id = $0 { form.worker = id }; picking = false; turn += 1 } } else { who }
        }
        if !picking {
          SheetsPart(name: L("งาน", "Task")) {
            SurfaceField(height: 38, on: false) {
              KeyField(L("เช่น สรุปยอดขายเดือนนี้", "For example: sum up this month's sales"), text: $form.title, size: 14, color: T.text, hint: T.text3) { k in
                switch k { case .take: make(); return true; case .escape: return nav.escape(); default: return false }
              }.id(turn)
            }
          }
          SheetsPart(name: L("รายละเอียด (ไม่ใส่ก็ได้)", "Details (optional)")) {
            ComposerField(text: $form.detail, focus: focus, placeholder: L("ต้องการอะไร ใช้ไฟล์ไหน ส่งผลแบบไหน", "What you need, which files, what to report"), size: 14, color: T.text, hint: T.text3, maxHeight: 120, keys: keys, onFiles: { _ in })
              .background(FieldName(name: L("รายละเอียดของงาน", "Details of the task"))).padding(.horizontal, 11).padding(.vertical, 8).frame(minHeight: 76, alignment: .top).background(T.ink(0.05), in: .rect(cornerRadius: 10, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(focus.isOn ? T.accent : T.strongLine, lineWidth: 1))
              .contentShape(Rectangle()).onTapGesture { focus.take() }
          }
          HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) { Txt(L("เริ่มทันที", "Start now"), .button, T.text); Txt(form.run ? L("oracle จะลงมือเลย", "The oracle begins right away") : L("เก็บไว้ในรายการ เริ่มเองทีหลัง", "It stays on the list until you start it"), .small, T.text2) }
            Spacer()
            Toggle("", isOn: $form.run).toggleStyle(.switch).labelsHidden().tint(T.accent).hand().accessibilityLabel(L("เริ่มทันที", "Start now"))
          }
        }
      }
    }
  }
  private var keys: ComposerKeys { var k = ComposerKeys { make() }; k.escape = { nav.escape() }; return k }
  @ViewBuilder private var who: some View {
    let c = form.worker.flatMap { nav.store.chat($0) }
    Button { picking = true } label: {
      HStack(spacing: 10) {
        if let c {
          FaceView(c.face, size: 28)
          VStack(alignment: .leading, spacing: 1) { Txt(Say.name(c), .button, T.text).lineLimit(1); if let a = c.about { Txt(a, .small, T.text2).lineLimit(1) } }
        } else {
          VStack(alignment: .leading, spacing: 1) { Txt(Say.noWorker, .button, T.text2); Txt(Say.whoCan, .small, T.text2) }
        }
        Spacer(minLength: 4)
        Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(T.text2)
      }.padding(.horizontal, 11).padding(.vertical, 6).frame(minHeight: 46)
    }.buttonStyle(SurfacePress(radius: 10, rest: 0.05)).overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(T.strongLine, lineWidth: 1)).help(L("เลือก oracle อื่น", "Pick another oracle"))
  }
}

/// a field with a list under it, to pick one oracle out of many
struct SheetsWho: View {
  @State private var model: PaletteModel
  init(nav: Nav, people: [Chat], done: @escaping (ChatID?) -> Void) {
    let team = Dictionary(nav.store.teams.map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
    _model = State(initialValue: PaletteModel(close: { done(nil) }) { words in
      let w = words.trimmingCharacters(in: .whitespaces).lowercased()
      let hits = people.filter { c in w.isEmpty || [c.name, c.about ?? "", team[c.team ?? ""] ?? ""].contains { $0.lowercased().contains(w) } }
      let make = PaletteMake.maker(nav)
      return [PaletteMake.section("", hits.compactMap { c in make(c.id, Say.name(c), [team[c.team ?? ""], c.about].compactMap { $0 }.joined(separator: " · "), c.face, nil, nil) { done(c.id) } }, nav)].compactMap { $0 }
    })
  }
  var body: some View {
    @Bindable var model = model
    VStack(spacing: 0) {
      HStack(spacing: 8) {
        Image(systemName: "magnifyingglass").font(.system(size: 13)).foregroundStyle(T.text2).accessibilityHidden(true)
        KeyField(L("ค้นชื่อหรือทีม", "Search a name or a team"), text: $model.words, size: 14, color: T.text, hint: T.text3, keys: model.key)
      }.padding(.horizontal, 12).frame(height: 40)
      T.line.frame(height: 1)
      PaletteList(model: model, maxHeight: 268, advice: L("ลองชื่อ ทีม หรือสิ่งที่ oracle นั้นทำ", "Try a name, a team, or what it does"))
    }.background(T.ink(0.03)).clipShape(.rect(cornerRadius: 12, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(T.accent, lineWidth: 1))
  }
}
