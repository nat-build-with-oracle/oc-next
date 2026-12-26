import OracleCore
import OracleKit
import SwiftUI

/// a group: who is in it, and a name if one likes. purrbot keeps rooms inside a team, so with several teams the team comes first
struct GroupForm: View {
  let nav: Nav
  @State private var form: NewGroupForm
  @State private var words = ""
  init(nav: Nav) {
    self.nav = nav
    let f = NewGroupForm(nav.store, for: nav.chat)
    // a team with one oracle has nobody to talk with
    if !nav.store.teams.contains(where: { $0.id == f.team && $0.bots.count > 1 }) { f.team = nav.store.teams.first { $0.bots.count > 1 }?.id }
    _form = State(initialValue: f)
  }
  private var teams: [Team] { form.teams.filter { $0.bots.count > 1 } }
  private var shown: [Chat] {
    let w = words.trimmingCharacters(in: .whitespaces).lowercased()
    return w.isEmpty ? form.people : form.people.filter { $0.name.lowercased().contains(w) || $0.about?.lowercased().contains(w) == true }
  }
  private func make() { form.make { id in nav.sheet = nil; nav.go(id) } }

  var body: some View {
    let n = form.picked.count
    Sheeted(L("กลุ่มใหม่", "New group"), close: { nav.closeForm() }) {
      if teams.isEmpty {
        Blank(L("ยังตั้งกลุ่มไม่ได้", "No group yet"), L("กลุ่มมีได้เฉพาะ oracle ในทีมเดียวกัน ตอนนี้ยังไม่มีทีมที่มีตั้งแต่ 2 oracle", "A group is made of oracles from one team. No team has two of them yet."))
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        SheetPage {
          VStack(alignment: .leading, spacing: 8) {
            SectionWord(L("ชื่อกลุ่ม (ไม่ใส่ก็ได้)", "Name (optional)"))
            FormField(hint: form.suggestion.isEmpty ? L("ตั้งชื่อให้จำง่าย", "Something easy to remember") : form.suggestion, text: $form.name, name: L("ชื่อกลุ่ม", "Name of the group"))
          }
          if teams.count > 1 { team }
          SheetPart(n < 2 ? L("เลือกอย่างน้อย 2 oracle", "Pick at least two") : L("เลือกแล้ว \(n) oracle", "\(n) picked")) {
            if form.people.count > 12 { FormField(hint: L("ค้นชื่อ", "Search a name"), text: $words).padding(.bottom, 8) }
            ForEach(shown) { row($0) }
          }
        }
        .foot { FormFoot(words: n >= 2 ? L("สร้างกลุ่ม \(n) oracle", "Make a group of \(n)") : L("สร้างกลุ่ม", "Make the group"), problem: form.problem, busy: form.busy, ready: form.canMake, run: make) }
      }
    }
  }
  private var team: some View {
    let now = teams.first { $0.id == form.team }
    return SheetPart(L("ทีม", "Team")) {
      Menu {
        ForEach(teams) { t in Toggle(isOn: Binding(get: { t.id == form.team }, set: { _ in form.team = t.id; words = "" })) { Text(t.name); Text(L("\(t.bots.count) oracle", "\(t.bots.count) oracles")) } }
      } label: {
        HStack(spacing: 8) { Txt(now?.name ?? "", .row, T.text).lineLimit(1); Txt(L("\(now?.bots.count ?? 0) oracle", "\(now?.bots.count ?? 0) oracles"), .preview, T.text2).fixedSize(); Spacer(minLength: 4); Sign("chevron.up.chevron.down", 12, T.text2, weight: .medium) }.padding(.vertical, 8).frame(minHeight: 52)
      }.buttonStyle(RowPress()).accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).accessibilityLabel(L("ทีม \(now?.name ?? "")", "Team \(now?.name ?? "")"))
    }
  }
  private func row(_ c: Chat) -> some View {
    let on = form.has(c.id)
    return Button { form.toggle(c.id) } label: {
      HStack(spacing: 12) {
        FaceView(c.face, size: 36).frame(width: 40)
        VStack(alignment: .leading, spacing: 0) { Txt(Say.name(c), .row.weight(.medium), T.text).few(); if let a = c.work(c.about) { Txt(a, .preview, T.text2).few() } }
        Spacer(minLength: 4)
        Sign(on ? "checkmark.circle.fill" : "circle", 22, on ? T.accent : T.text3)
      }.padding(.vertical, 8).frame(minHeight: 60)
    }.buttonStyle(RowPress()).accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : [])
  }
}
