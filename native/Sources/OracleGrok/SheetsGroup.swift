import OracleCore
import OracleKit
import SwiftUI

/// a group: its team first (purrbot keeps rooms inside a team), then who, and a name if one likes
struct SheetsGroup: View {
  let nav: Nav
  @State private var form: NewGroupForm
  @State private var words = ""
  @State private var turn = 0
  init(nav: Nav) {
    self.nav = nav
    let f = NewGroupForm(nav.store, for: nav.chat)
    // a team with one oracle has nobody to talk with
    if !nav.store.teams.contains(where: { $0.id == f.team && $0.bots.count > 1 }) { f.team = nav.store.teams.first { $0.bots.count > 1 }?.id }
    _form = State(initialValue: f)
  }
  private var teams: [Team] { form.teams.filter { $0.bots.count > 1 } }
  private var many: Bool { form.people.count > 8 }
  private var shown: [Chat] { let w = words.trimmingCharacters(in: .whitespaces).lowercased(); return w.isEmpty ? form.people : form.people.filter { $0.name.lowercased().contains(w) || $0.about?.lowercased().contains(w) == true } }
  private func make() { form.make { id in nav.sheet = nil; nav.go(id) } }

  var body: some View {
    @Bindable var form = form
    if teams.isEmpty {
      SheetsFrame(nav: nav, title: L("กลุ่มใหม่", "New group"), main: "", run: nil) { Txt(L("กลุ่มมีได้เฉพาะ oracle ในทีมเดียวกัน ตอนนี้ยังไม่มีทีมที่มีตั้งแต่ 2 oracle", "A group is made of oracles from one team. No team has two of them yet."), .preview, T.text2).fixedSize(horizontal: false, vertical: true) }
    } else {
      SheetsFrame(nav: nav, title: L("กลุ่มใหม่", "New group"), main: form.picked.count >= 2 ? L("สร้างกลุ่ม \(form.picked.count) oracle", "Make a group of \(form.picked.count)") : L("สร้างกลุ่ม", "Make the group"), problem: form.problem, busy: form.busy, ready: form.canMake, run: make) {
        SheetsPart(name: L("ทีม", "Team")) { team }
        SheetsPart(name: form.picked.count < 2 ? L("เลือกอย่างน้อย 2 oracle", "Pick at least two") : L("เลือกแล้ว \(form.picked.count) oracle", "\(form.picked.count) picked")) { people }
        SheetsPart(name: L("ชื่อกลุ่ม (ไม่ใส่ก็ได้)", "Name (optional)")) {
          SurfaceField(height: 38, on: false) {
            KeyField(form.suggestion.isEmpty ? L("ตั้งชื่อให้จำง่าย", "Something easy to remember") : form.suggestion, text: $form.name, size: 14, color: T.text, hint: T.text3, takesFocus: !many) { k in
              switch k { case .take: make(); return true; case .escape: return nav.escape(); default: return false }
            }.id(many)
          }
        }
      }
    }
  }

  private var team: some View {
    let now = teams.first { $0.id == form.team }
    return Menu {
      ForEach(teams) { t in Toggle(isOn: Binding(get: { t.id == form.team }, set: { _ in form.team = t.id; words = "" })) { Text(t.name); Text(L("\(t.bots.count) oracle", "\(t.bots.count) oracles")) } }
    } label: {
      HStack(spacing: 8) {
        Txt(now?.name ?? "", .button, T.text).lineLimit(1)
        Txt(L("\(now?.bots.count ?? 0) oracle", "\(now?.bots.count ?? 0) oracles"), .small, T.text2).fixedSize()
        Spacer(minLength: 4)
        Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(T.text2)
      }.padding(.horizontal, 12).frame(minHeight: 38).accessibilityElement(children: .ignore).accessibilityLabel(L("ทีม \(now?.name ?? "")", "Team \(now?.name ?? "")"))
    }
    .menuStyle(.button).menuIndicator(.hidden).buttonStyle(SurfacePress(radius: 10, rest: 0.05)).overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(T.strongLine, lineWidth: 1).allowsHitTesting(false))
  }

  private var people: some View {
    let shown = shown
    return VStack(spacing: 0) {
      if many {
        HStack(spacing: 8) {
          Image(systemName: "magnifyingglass").font(.system(size: 13)).foregroundStyle(T.text2).accessibilityHidden(true)
          // Return takes the first hit; with nothing typed it makes the group
          KeyField(L("ค้นชื่อ แล้วกด ↩ เพื่อเลือก", "Search a name, ↩ picks it"), text: $words, size: 14, color: T.text, hint: T.text3) { k in
            switch k {
            case .take: if words.isEmpty { make() } else if let c = shown.first { form.toggle(c.id); words = "" }; return true
            case .escape: if words.isEmpty { return nav.escape() }; words = ""; return true
            default: return false
            }
          }
        }.padding(.horizontal, 12).frame(height: 40)
        if !form.picked.isEmpty { SheetsFlow(gap: 6) { ForEach(form.picked, id: \.self) { picked($0) } }.padding(.horizontal, 10).padding(.bottom, 10).frame(maxWidth: .infinity, alignment: .leading) }
        T.line.frame(height: 1)
      }
      if shown.isEmpty { Txt(L("ไม่พบ “\(words)”", "Nobody called “\(words)”"), .row, T.text2).frame(maxWidth: .infinity).padding(.vertical, 24) } else {
        ScrollView { LazyVStack(spacing: 0) { ForEach(Array(shown.enumerated()), id: \.element.id) { i, c in row(c).background(T.ink(i.isMultiple(of: 2) ? 0 : 0.03)) } }.surfaceScrollers() }.frame(height: min(CGFloat(shown.count) * 48, many ? 192 : 216))
      }
    }.background(T.ink(0.03)).clipShape(.rect(cornerRadius: 12, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(T.line, lineWidth: 1))
  }
  private func row(_ c: Chat) -> some View {
    let on = form.has(c.id)
    return Button { form.toggle(c.id) } label: {
      HStack(spacing: 10) {
        FaceView(c.face, size: 28)
        VStack(alignment: .leading, spacing: 1) { Txt(Say.name(c), .button, T.text).lineLimit(1); if let a = c.about { Txt(a, .small, T.text2).lineLimit(1) } }
        Spacer(minLength: 4)
        if c.leads { Txt(L("หัวหน้า", "Lead"), .small, T.text2).fixedSize() }
        Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 18)).foregroundStyle(on ? T.accent : T.text3)
      }.padding(.horizontal, 12).frame(height: 48)
    }.buttonStyle(SurfacePress()).accessibilityAddTraits(on ? .isSelected : [])
  }
  @ViewBuilder private func picked(_ id: ChatID) -> some View {
    if let c = nav.store.chat(id) {
      Button { form.toggle(id) } label: { HStack(spacing: 6) { FaceView(c.face, size: 18); Txt(Say.name(c), .small, T.text).lineLimit(1); Image(systemName: "xmark").font(.system(size: 9, weight: .semibold)).foregroundStyle(T.text2) }.padding(.leading, 4).padding(.trailing, 9).frame(height: 26) }
        .buttonStyle(SurfacePress(radius: 13, rest: 0.09)).help(L("เอา \(c.name) ออก", "Remove \(c.name)"))
    }
  }
}
