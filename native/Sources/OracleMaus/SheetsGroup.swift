import OracleCore
import OracleKit
import SwiftUI

/// a new group: the team on the left, who of it on the right, a name if one likes
struct SheetsGroup: View {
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
  private func make() { form.make { nav.sheet = nil; nav.go($0) } }

  var body: some View {
    if teams.isEmpty {
      SheetShell(nav: nav, title: L("กลุ่มใหม่", "New group"), main: L("เข้าใจแล้ว", "Got it"), why: L("กลุ่มมาจาก oracle ในทีมเดียวกัน ตอนนี้ยังไม่มีทีมที่มีตั้งแต่ 2 คน จัดทีมใน purrbot ก่อน", "A group takes its oracles from one team. No team has two of them yet. Make one in purrbot first."), act: { nav.sheet = nil; nav.focus.take() }) { EmptyView() }
    } else {
      SheetShell(nav: nav, title: L("กลุ่มใหม่", "New group"), main: L("สร้างกลุ่ม", "Create group"), why: L("ทุกคนในกลุ่มเห็นข้อความเดียวกัน และตอบทีละคน", "Everyone sees the same messages and answers in turn."), width: 580, can: form.canMake, busy: form.busy, problem: form.problem, act: make) {
        HStack(alignment: .top, spacing: 12) {
          SheetPart(name: L("ทีม", "Team")) { list { ForEach(Array(teams.enumerated()), id: \.element.id) { i, t in team(t, i) } } }.frame(width: 190)
          SheetPart(name: L("ใครบ้าง", "Who"), hint: form.picked.count < 2 ? L("เลือกอย่างน้อย 2", "at least 2") : L("เลือกแล้ว \(form.picked.count)", "\(form.picked.count) picked")) {
            if form.people.count > 10 { SheetLine(nav: nav, hint: L("ค้นชื่อ", "Find a name"), text: $words, takesFocus: false, act: make) }
            list { ForEach(Array(people.enumerated()), id: \.element.id) { i, c in person(c, i) } }
          }
        }.frame(maxHeight: 300)
        SheetPart(name: L("ชื่อกลุ่ม", "Name"), hint: L("ไม่ใส่ก็ได้", "optional")) { SheetLine(nav: nav, hint: form.suggestion.isEmpty ? L("เช่น แผนปีใหม่", "For example: New Year plan") : form.suggestion, text: $form.name, act: make) }
      }
      .onAppear { if !teams.contains(where: { $0.id == form.team }) { form.team = teams.first?.id } }
      .onChange(of: form.team) { words = "" }
    }
  }
  private func list<V: View>(@ViewBuilder _ rows: () -> V) -> some View {
    ScrollView { VStack(spacing: 0, content: rows) }.background(T.page).clipShape(.rect(cornerRadius: 8, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(T.ink(0.14), lineWidth: 0.5))
  }
  private func team(_ t: Team, _ i: Int) -> some View {
    let on = t.id == form.team
    return Button { form.team = t.id } label: {
      HStack(spacing: 6) {
        Txt(t.name, Role(13, on ? .semibold : .regular, line: 18, thai: 20), T.text).lineLimit(1)
        Spacer(minLength: 0)
        Text("\(t.bots.count)").font(Role.small.font).monospacedDigit().foregroundStyle(T.text2)
      }.padding(.horizontal, 10).frame(minHeight: 36)
    }.buttonStyle(DetailsPress()).background(on ? T.ink(0.11) : T.ink(i % 2 == 1 ? 0.03 : 0)).help(t.brief ?? t.name).accessibilityAddTraits(on ? .isSelected : [])
  }
  private func person(_ c: Chat, _ i: Int) -> some View {
    let on = form.has(c.id)
    return Button { form.toggle(c.id) } label: {
      HStack(spacing: 10) {
        FaceView(c.face, size: 28)
        VStack(alignment: .leading, spacing: 0) { Txt(c.name, Role(13, .medium, line: 18, thai: 20), T.text).lineLimit(1); if let a = c.about { Txt(a, .small, T.text2).lineLimit(1) } }
        Spacer(minLength: 0)
        Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 17)).foregroundStyle(on ? T.accent : T.text3)
      }.padding(.horizontal, 10).padding(.vertical, 5).frame(minHeight: 46)
    }.buttonStyle(DetailsPress()).background(T.ink(i % 2 == 1 ? 0.03 : 0)).accessibilityLabel(c.name).accessibilityAddTraits(on ? .isSelected : [])
  }
}
