import OracleCore
import OracleKit
import SwiftUI

/// a new group: which team, who of it, and a name if one likes
struct GroupForm: View {
  let nav: Nav
  @State private var form: NewGroupForm
  @State private var words = ""
  init(nav: Nav) { self.nav = nav; _form = State(initialValue: NewGroupForm(nav.store, for: nav.chat)) }
  /// a group needs two
  private var teams: [Team] { form.teams.filter { $0.bots.count >= 2 } }
  private var people: [Chat] {
    let w = words.trimmingCharacters(in: .whitespaces)
    return w.isEmpty ? form.people : form.people.filter { $0.name.localizedCaseInsensitiveContains(w) || $0.about?.localizedCaseInsensitiveContains(w) == true }
  }
  var body: some View {
    PaperPage(L("กลุ่มใหม่", "New group")) {
      if teams.isEmpty { Nothing("person.2", L("ยังสร้างกลุ่มไม่ได้", "No group can be made yet"), L("กลุ่มมาจาก oracle ในทีมเดียวกัน ตอนนี้ยังไม่มีทีมที่มีตั้งแต่ 2 oracle จัดทีมใน purrbot ก่อน", "A group takes its oracles from one team, and no team has two of them. Make one in purrbot first.")) }
      else {
        Txt(L("ทุก oracle ในกลุ่มเห็นข้อความเดียวกัน และผลัดกันตอบ", "Everyone sees the same messages and answers in turn."), .body, T.text2).whole().padding(.horizontal, 16)
        PaperBlock { team }
        PaperBlock(form.picked.count < 2 ? L("ใครบ้าง เลือกอย่างน้อย 2", "Who, at least 2") : L("ใครบ้าง เลือกแล้ว \(form.picked.count)", "Who, \(form.picked.count) picked")) {
          if form.people.count > 10 { KeyField(L("ค้นชื่อ", "Find a name"), text: $words, color: T.text, hint: T.text2, takesFocus: false).fieldGround() }
          ForEach(people) { person($0) }
          if people.isEmpty { PaperNote(L("ไม่พบ “\(words)” ในทีมนี้", "Nobody called “\(words)” in this team")) }
        }
        PaperBlock(L("ชื่อกลุ่ม ไม่ใส่ก็ได้", "Name, optional")) { WordsField(form.suggestion.isEmpty ? L("เช่น แผนปีใหม่", "For example, New Year plan") : form.suggestion, text: $form.name).submitLabel(.done).fieldGround() }
      }
    } foot: {
      if !teams.isEmpty { FormFoot(words: L("สร้างกลุ่ม", "Create group"), can: form.canMake, busy: form.busy, problem: form.problem) { form.make { nav.sheet = nil; nav.go($0) } } }
    }
    .onAppear { if !teams.contains(where: { $0.id == form.team }) { form.team = teams.first?.id } }
    .onChange(of: form.team) { words = "" }
  }
  private var team: some View {
    let now = teams.first { $0.id == form.team }
    return Menu { ForEach(teams) { t in Toggle(isOn: Binding { t.id == form.team } set: { _ in form.team = t.id }) { Text(t.name); Text(L("\(t.bots.count) oracle", "\(t.bots.count) oracles")) } } } label: {
      PaperLine(L("ทีม", "Team")) { HStack(spacing: 6) { Txt(now?.name ?? "", .body, T.text2).lineLimit(2).multilineTextAlignment(.trailing); ChooseSign() } }.contentShape(Rectangle())
    }.buttonStyle(Press(shape: Rectangle())).accessibilityLabel(L("ทีม \(now?.name ?? "")", "Team \(now?.name ?? "")"))
  }
  private func person(_ c: Chat) -> some View {
    let on = form.has(c.id)
    return Button { form.toggle(c.id) } label: {
      HStack(spacing: 14) {
        FaceView(c.face, size: 40)
        VStack(alignment: .leading, spacing: 0) { Txt(c.name, .name, T.text).lineLimit(2); if let a = c.about { Txt(a, .preview, T.text2).lineLimit(2).multilineTextAlignment(.leading) } }
        Spacer(minLength: 0)
        Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 24)).foregroundStyle(on ? T.accent : T.ink(0.35)).contentTransition(.symbolEffect(.replace))
      }.padding(.horizontal, 16).padding(.vertical, 10).frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
    }.buttonStyle(Press(shape: Rectangle())).accessibilityElement(children: .combine).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
  }
}
