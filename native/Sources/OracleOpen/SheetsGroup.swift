import OracleCore
import OracleKit
import SwiftUI

/// several oracles in one room: the team, then who, and a name if one likes
struct GroupSheet: View {
  let nav: Nav
  @State private var form: NewGroupForm
  @State private var words = ""
  @State private var first: ChatID?
  init(nav: Nav) {
    self.nav = nav
    let f = NewGroupForm(nav.store, for: nav.chat)
    // a team of one cannot fill a room
    if !Self.teams(f).contains(where: { $0.id == f.team }) { f.team = Self.teams(f).first?.id }
    _form = State(initialValue: f)
    // the oracle one came from stands first, already picked
    _first = State(initialValue: f.picked.first)
  }
  static func teams(_ f: NewGroupForm) -> [Team] { f.teams.filter { $0.bots.count > 1 } }

  var body: some View {
    let teams = Self.teams(form)
    if teams.isEmpty {
      Dialog(nav: nav, title: L("ยังตั้งกลุ่มไม่ได้", "No group yet"), words: L("กลุ่มต้องมี oracle จากทีมเดียวกันอย่างน้อย 2 ตัว เพิ่มเข้าทีมใน purrbot ก่อน", "A group needs two oracles of one team. Add them to a team in purrbot first.")) { EmptyView() }
    } else {
      let n = form.picked.count
      Dialog(nav: nav, title: L("กลุ่มใหม่", "New group"), words: L("พิมพ์ครั้งเดียว ทุกคนในกลุ่มเห็นและตอบได้", "You write once; everyone in the group sees it and can answer."),
             main: n < 2 ? L("เลือกอย่างน้อย 2", "Pick at least 2") : L("สร้างกลุ่ม \(n) oracle", "Create group of \(n)"), can: form.canMake, busy: form.busy, problem: form.problem, action: make) {
        Labelled(label: L("ทีม", "Team")) {
          Menu { ForEach(teams) { t in Toggle(isOn: Binding(get: { form.team == t.id }, set: { _ in form.team = t.id; words = ""; first = nil })) { Text(t.name); Text("\(t.bots.count) oracle") } } } label: {
            HStack(spacing: 6) { Text(teams.first { $0.id == form.team }?.name ?? "").lineLimit(1); Text("\(form.people.count)").opacity(0.7); Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)) }
          }.menuStyle(.button).menuIndicator(.hidden).buttonStyle(SoftButton()).disabled(teams.count < 2).help(L("กลุ่มอยู่ในทีมเดียว", "A group lives inside one team"))
        }
        Labelled(label: L("ใครบ้าง", "Who"), note: n == 0 ? nil : form.picked.compactMap { nav.store.chat($0)?.name }.joined(separator: ", ")) {
          VStack(spacing: 6) {
            FieldBox(on: true) { KeyField(L("พิมพ์ชื่อเพื่อหา แล้วกด Return เพื่อเลือก", "Type a name, Return picks it"), text: $words, size: 14, color: T.text, hint: T.text3, keys: key).frame(minHeight: 22) }
            people
          }
        }
        Labelled(label: L("ชื่อกลุ่ม", "Group name"), note: L("ไม่ตั้งก็ได้", "optional")) {
          FieldBox { KeyField(form.suggestion.isEmpty ? L("เช่น แผนปีใหม่", "For example: New year plan") : form.suggestion, text: $form.name, size: 14, color: T.text, hint: T.text3, takesFocus: false) { k in
            switch k { case .take: make(); return true; case .escape: nav.escape(); return true; default: return false }
          }.frame(minHeight: 22) }
        }
      }
    }
  }

  private var found: [Chat] {
    let w = words.trimmingCharacters(in: .whitespaces).lowercased()
    let all = form.people.filter { w.isEmpty || $0.name.lowercased().contains(w) || ($0.about ?? "").lowercased().contains(w) }
    guard let first, let i = all.firstIndex(where: { $0.id == first }) else { return all }
    var out = all
    out.insert(out.remove(at: i), at: 0)
    return out
  }
  private var people: some View {
    let found = found
    return HugScroll(max: 232) {
      LazyVStack(spacing: 0) {
        if found.isEmpty { Txt(L("ไม่มีใครชื่อนี้ในทีม", "Nobody by that name in this team"), .preview, T.text3).padding(.vertical, 18).frame(maxWidth: .infinity) }
        ForEach(Array(found.enumerated()), id: \.element.id) { i, c in PersonRow(chat: c, on: form.has(c.id), next: i == 0 && !words.isEmpty, tint: i % 2 == 1) { form.toggle(c.id) } }
      }
    }.clipShape(.rect(cornerRadius: 12, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(T.strongLine, lineWidth: 1))
  }
  /// Return picks the first match; with nothing typed it makes the group
  private func key(_ k: KeyField.Key) -> Bool {
    switch k {
    case .take: if words.trimmingCharacters(in: .whitespaces).isEmpty { make() } else if let c = found.first { form.toggle(c.id); words = "" }; return true
    case .escape: if words.isEmpty { nav.escape() } else { words = "" }; return true
    default: return false
    }
  }
  private func make() { form.make { nav.sheet = nil; nav.go($0) } }
}

/// someone to pick: the whole row is the switch
struct PersonRow: View {
  let chat: Chat, on: Bool
  /// its team, where people of several teams stand together
  var team: String?
  /// Return would take this one
  var next = false
  var tint = false
  /// one of many (a tick) or exactly one
  var many = true
  let action: () -> Void
  @State private var over = false
  private var line: String { [team, chat.about].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ") }
  var body: some View {
    Button(action: action) {
      HStack(spacing: 10) {
        ChatFace(chat: chat, size: 28)
        VStack(alignment: .leading, spacing: 0) {
          Txt(chat.name, Role.preview.weight(.medium), T.text).lineLimit(1)
          if !line.isEmpty { Txt(line, .small, T.text3).lineLimit(1) }
        }
        Spacer(minLength: 4)
        if next { KeyCap("↩") }
        if many || on { Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 17)).foregroundStyle(on ? T.primary : T.text3.opacity(0.6)) }
      }.padding(.horizontal, 10).padding(.vertical, 5).frame(minHeight: 46).background(T.ink(over || next ? 0.07 : tint ? 0.03 : 0)).contentShape(Rectangle())
    }.buttonStyle(.plain).hand().onHover { over = $0 }.accessibilityAddTraits(on ? .isSelected : [])
  }
}
