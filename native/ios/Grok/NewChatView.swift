import OracleCore
import OracleKit
import SwiftUI

/// whom to write to: something new on top, then everybody
struct NewChatView: View {
  let nav: Nav
  @State private var model: PaletteModel
  init(nav: Nav) { self.nav = nav; _model = State(initialValue: PaletteModel(close: { nav.closeLayers() }) { Self.sections($0, nav) }) }
  var body: some View {
    Sheeted(L("แชทใหม่", "New chat"), close: { nav.closeLayers() }) { PickList(model: model, nav: nav, hint: L("ชื่อ oracle กลุ่ม หรือโฟลเดอร์", "Name of an oracle, a group or a folder")) }
  }

  @MainActor private static func sections(_ words: String, _ nav: Nav) -> [PaletteSection] {
    let store = nav.store, w = words.trimmingCharacters(in: .whitespaces)
    let team = Dictionary(store.teams.map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
    let found = w.isEmpty ? store.oracles + store.teams.flatMap { store.bots(of: $0.id) }.filter { $0.kind == .bot } + store.groups + store.fleet : store.find(w)
    func hint(_ c: Chat) -> String {
      switch c.kind {
      case .oracle: c.about ?? ""
      case .topic: c.parent.flatMap { store.chat($0)?.name }.map { L("เรื่องกับ \($0)", "Topic with \($0)") } ?? ""
      case .bot: [team[c.team ?? ""], c.about].compactMap { $0 }.joined(separator: " · ")
      case .group: c.members.map(\.name).joined(separator: ", ")
      case .session: c.place?.folder ?? ""
      }
    }
    func part(_ kind: ChatKind, _ title: String) -> PaletteSection {
      PaletteSection(title: title, items: found.filter { $0.kind == kind }.map { c in PaletteItem(id: c.id, title: Say.name(c), hint: hint(c), face: c.face) { nav.go(c.id) } })
    }
    // a new topic goes to the oracle of the open chat. While one searches, people come first and only "group" stays
    var fresh: [PaletteItem] = []
    if w.isEmpty, let c = nav.current, let who = c.kind == .topic ? c.parent.flatMap({ store.chat($0) }) : c, who.kind == .oracle {
      fresh.append(PaletteItem(id: "topic", title: L("เรื่องใหม่กับ \(who.name)", "New topic with \(who.name)"), hint: L("แยกจากแชทหลัก", "Apart from the main chat"), symbol: "plus.bubble", keys: "⌘T") { nav.newTopic(with: who.id) })
    }
    // a group is made of oracles from one team: with nobody to ask it would lead nowhere
    if nav.canGroup, w.isEmpty || "group กลุ่มใหม่".contains(w.lowercased()) { fresh.append(PaletteItem(id: "group", title: L("กลุ่มใหม่", "New group"), hint: L("คุยกับหลาย oracle พร้อมกัน", "Several oracles in one chat"), symbol: "person.2", keys: "⇧⌘N") { nav.sheet = .newGroup }) }
    return [
      PaletteSection(title: L("เริ่มใหม่", "Start something new"), items: fresh), part(.oracle, L("Oracle", "Oracles")), part(.topic, L("เรื่องที่คุยอยู่", "Topics")),
      part(.bot, L("ในทีม", "In teams")), part(.group, L("กลุ่ม", "Groups")), part(.session, Say.runningHere),
    ].filter { !$0.items.isEmpty }
  }
}
