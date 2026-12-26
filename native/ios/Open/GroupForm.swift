import OracleCore
import OracleKit
import SwiftUI

/// several oracles in one room: the team, then who, and a name if one likes
struct GroupForm: View {
  let nav: Nav
  @State private var form: NewGroupForm
  @State private var words = ""
  init(nav: Nav) {
    self.nav = nav
    let f = NewGroupForm(nav.store, for: nav.chat)
    // a team of one cannot fill a room
    if !Self.teams(f).contains(where: { $0.id == f.team }) { f.team = Self.teams(f).first?.id }
    _form = State(initialValue: f)
  }
  private static func teams(_ f: NewGroupForm) -> [Team] { f.teams.filter { $0.bots.count > 1 } }
  var body: some View {
    let teams = Self.teams(form), n = form.picked.count
    if teams.isEmpty {
      FormFrame(nav: nav, title: L("ยังตั้งกลุ่มไม่ได้", "No group yet"),
                words: L("กลุ่มต้องมี oracle จากทีมเดียวกันอย่างน้อย 2 ตัว เพิ่มเข้าทีมใน purrbot ก่อน", "A group needs two oracles of one team. Add them to a team in purrbot first.")) { EmptyView() }.presentationDetents([.medium])
    } else {
      FormFrame(nav: nav, title: L("กลุ่มใหม่", "New group"), words: L("พิมพ์ครั้งเดียว ทุกคนในกลุ่มเห็นและตอบได้", "You write once; everyone in the group sees it and can answer."),
                main: n < 2 ? L("เลือกอย่างน้อย 2", "Pick at least 2") : L("สร้างกลุ่ม \(n) oracle", "Create the group of \(n)"), can: form.canMake, busy: form.busy, problem: form.problem, action: { form.make { nav.closeForm(); nav.go($0) } }) {
        if !form.picked.isEmpty { chosen }
        if teams.count > 1 {
          Labelled(label: L("ทีม", "Team"), note: L("กลุ่มอยู่ในทีมเดียว", "a group lives inside one team")) {
            ScrollView(.horizontal) {
              HStack(spacing: 4) {
                ForEach(teams) { t in TeamTile(label: t.name, faces: t.bots.prefix(4).compactMap { nav.store.chat($0)?.face }, side: 52, on: form.team == t.id) { form.team = t.id; words = "" } }
              }.padding(.horizontal, 16)
            }.scrollIndicators(.never).softEnds(16).padding(.horizontal, -16)
          }
        }
        Labelled(label: L("ใครบ้าง", "Who")) {
          let found = PickRow.match(form.people, words)
          if form.people.count > 8 { TextField("", text: $words, prompt: Text(L("หาด้วยชื่อหรือเรื่องที่ถนัด", "Find by name or skill")).foregroundStyle(T.text3)).font(.body).autocorrectionDisabled().accessibilityLabel(L("หาคนในทีม", "Find somebody in the team")).modifier(FieldBox()) }
          if found.isEmpty { Txt(L("ไม่มีใครชื่อนี้ในทีม", "Nobody by that name in this team"), .preview, T.text3).frame(maxWidth: .infinity).padding(.vertical, 20) }
          else { Box { ForEach(found) { c in PickRow(chat: c, on: form.has(c.id)) { form.toggle(c.id) } } } }
        }
        Labelled(label: L("ชื่อกลุ่ม", "Name"), note: L("ไม่ตั้งก็ได้", "optional")) {
          TextField("", text: $form.name, prompt: Text(form.suggestion.isEmpty ? L("เช่น แผนปีใหม่", "For example: New year plan") : form.suggestion).foregroundStyle(T.text3)).font(.body).submitLabel(.done).accessibilityLabel(L("ชื่อกลุ่ม", "Name of the group")).modifier(FieldBox())
        }
      }
    }
  }
  /// the ones picked so far: a tap takes one out again
  private var chosen: some View {
    ScrollView(.horizontal) {
      HStack(spacing: 12) {
        ForEach(form.picked.compactMap { nav.store.chat($0) }) { c in
          Button { form.toggle(c.id) } label: {
            VStack(spacing: 6) {
              ChatFace(chat: c, size: 52).overlay(alignment: .topTrailing) { Image(systemName: "xmark").font(.system(size: 9, weight: .heavy)).foregroundStyle(T.onPrimary).frame(width: 20, height: 20).background(T.primary, in: .circle).ring(T.page).offset(x: 6, y: -6) }
              Txt(c.name, .tile, T.text2).lineLimit(1)
            }.frame(maxWidth: 88).padding(.top, 6).contentShape(Rectangle())
          }.buttonStyle(.plain).accessibilityLabel(L("เอา \(c.name) ออก", "Take \(c.name) out"))
        }
      }.padding(.horizontal, 24)
    }.scrollIndicators(.never).softEnds(16).padding(.horizontal, -16)
  }
}
