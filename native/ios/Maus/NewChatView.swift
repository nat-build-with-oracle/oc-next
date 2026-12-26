import OracleCore
import OracleKit
import SwiftUI

/// "whom to talk to": the oracles, groups and teams to tap, and a field to find one by name
struct NewChatView: View {
  let nav: Nav
  @State private var model: PaletteModel
  init(nav: Nav) {
    self.nav = nav
    _model = State(initialValue: PaletteModel(close: { nav.page = .chat }) { NewChatWho.sections(nav, $0) })
  }
  var body: some View {
    FindList(nav: nav, title: L("แชทใหม่", "New chat"), hint: L("ชื่อ oracle กลุ่ม หรือโฟลเดอร์", "An oracle, a group or a folder"), model: model)
  }
}

@MainActor enum NewChatWho {
  /// a new topic and a new group first, then oracles, groups, teams and what else runs
  static func sections(_ nav: Nav, _ words: String) -> [PaletteSection] {
    let s = nav.store, w = words.trimmingCharacters(in: .whitespaces), all = !w.isEmpty
    // newest first without words, best match first with words
    let found = all ? s.find(w) : s.oracles + s.groups + s.teams.flatMap { s.bots(of: $0.id).filter { $0.kind == .bot } } + s.fleet
    func pick(_ k: ChatKind) -> [Chat] { found.filter { $0.kind == k } }
    let oracles = pick(.oracle)
    let home = nav.current.flatMap { $0.kind == .topic ? $0.parent.flatMap { s.chat($0) } : $0 }.flatMap { $0.kind == .oracle ? $0 : nil }
    func item(_ c: Chat, _ hint: String) -> PaletteItem { PaletteItem(id: c.id, title: Say.name(c), hint: hint, face: c.face) { [weak nav] in nav?.go(c.id) } }
    func team(_ c: Chat) -> String { [s.teams.first { $0.id == c.team }?.name, c.about].compactMap { $0 }.joined(separator: " · ") }
    var top = (all ? oracles.first : home ?? oracles.first).map { o in [PaletteItem(id: "topic", title: L("เรื่องใหม่กับ \(o.name)", "New topic with \(o.name)"), hint: L("แชทแยก เริ่มจากศูนย์", "A separate, empty chat"), symbol: "plus.bubble") { [weak nav] in nav?.newTopic(with: o.id) }] } ?? []
    if !all, nav.canGroup { top.append(PaletteItem(id: "group", title: L("กลุ่มใหม่", "New group"), hint: L("คุยกับหลาย oracle พร้อมกัน", "Several oracles in one chat"), symbol: "person.2") { [weak nav] in nav?.sheet = .newGroup }) }
    var out = [
      PaletteSection(title: L("เริ่มใหม่", "Start something new"), items: top),
      PaletteSection(title: "Oracle", items: oracles.map { item($0, $0.about ?? "") }),
      PaletteSection(title: L("กลุ่ม", "Groups"), items: pick(.group).map { item($0, nav.about(group: $0)) }),
    ]
    if all { out.append(PaletteSection(title: L("เรื่อง", "Topics"), items: pick(.topic).prefix(8).map { c in item(c, c.parent.flatMap { s.chat($0)?.name }.map { L("กับ \($0)", "with \($0)") } ?? "") })) }
    // a hundred team members would bury everything: without words only those one has talked to. On a computer that was just
    // connected that is nobody yet, and then all of them stand here.
    var seen: Set<ChatID> = []
    let bots = pick(.bot).filter { seen.insert($0.id).inserted }, used = bots.filter { $0.last != nil }
    out.append(PaletteSection(title: L("ในทีม", "In a team"), items: (all || used.isEmpty ? bots.prefix(40) : used.prefix(8)).map { item($0, team($0)) }))
    out.append(PaletteSection(title: Say.runningHere, items: pick(.session).map { item($0, $0.place?.folder ?? "") }))
    return out.filter { !$0.items.isEmpty }
  }
}
