import OracleCore
import OracleKit
import SwiftUI

/// the page "whom to write to": type a name, Return, and the chat is open
struct NewChatPage: View {
  let nav: Nav
  @State private var model: PaletteModel
  init(nav: Nav) {
    self.nav = nav
    _model = State(initialValue: PaletteModel(close: { nav.escape() }) { NewChatChoices.sections($0, nav) })
  }
  var body: some View {
    @Bindable var model = model
    VStack(spacing: 0) {
      HStack(spacing: 10) {
        Txt(L("ถึง", "To"), .name, T.text2)
        KeyField(L("พิมพ์ชื่อ oracle กลุ่ม หรือโฟลเดอร์", "Name of an oracle, a group or a folder"), text: $model.words, size: 16, color: T.text, hint: T.text3, keys: model.key)
        IconButton(symbol: "xmark", words: L("กลับไปที่แชท  Esc", "Back to the chat  Esc"), size: 28) { nav.escape() }
      }.padding(.leading, 22).padding(.trailing, 12).frame(height: 52).dragsWindow().overlay(alignment: .bottom) { T.line.frame(height: 1) }
      GeometryReader { g in
        PaletteList(model: model, maxHeight: max(200, g.size.height - 40), menu: { NewChatChoices.menu($0, nav) })
          .surfaceFloat().frame(maxWidth: 660).padding(.horizontal, 22).padding(.top, 18).frame(maxWidth: .infinity)
      }
    }.background(T.page)
  }
}

@MainActor enum NewChatChoices {
  /// what is new on top, then everybody: oracles, teams' oracles, groups, sessions on this Mac, and topics when one searches
  static func sections(_ words: String, _ nav: Nav) -> [PaletteSection] {
    let store = nav.store, w = words.trimmingCharacters(in: .whitespaces), make = PaletteMake.maker(nav)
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
    func part(_ kind: ChatKind, _ title: String) -> PaletteSection? {
      PaletteMake.section(title, found.filter { $0.kind == kind }.compactMap { c in make(c.id, Say.name(c), hint(c), c.face, nil, nil) { nav.go(c.id) } }, nav)
    }
    // a new topic goes to the oracle of the open chat. While one searches, people come first and only "group" stays
    var fresh: [PaletteItem?] = []
    if w.isEmpty, let c = nav.current, let who = c.kind == .topic ? c.parent.flatMap({ store.chat($0) }) : c, who.kind == .oracle {
      fresh.append(make("topic", L("เรื่องใหม่กับ \(who.name)", "New topic with \(who.name)"), L("แยกจากแชทหลัก", "Apart from the main chat"), nil, "plus.bubble", "⌘T") { nav.newTopic(with: who.id) })
    }
    if w.isEmpty || "group กลุ่มใหม่".contains(w.lowercased()) { fresh.append(make("group", L("กลุ่มใหม่", "New group"), L("คุยกับหลาย oracle พร้อมกัน", "Several oracles in one chat"), nil, "person.2", "⇧⌘N") { nav.sheet = .newGroup }) }
    return [
      PaletteMake.section(L("เริ่มใหม่", "Start something new"), fresh.compactMap { $0 }, nav), part(.oracle, L("Oracle", "Oracles")), part(.topic, L("เรื่องที่คุยอยู่", "Topics")),
      part(.bot, L("ในทีม", "In teams")), part(.group, L("กลุ่ม", "Groups")), part(.session, L("กำลังรันบนเครื่องนี้", "Running on this Mac")),
    ].compactMap { $0 }
  }
  static func menu(_ i: PaletteItem, _ nav: Nav) -> AnyView {
    guard let c = nav.store.chat(i.id) else { return AnyView(EmptyView()) }
    return AnyView(Group {
      Button(L("เปิดแชท", "Open the chat")) { nav.go(c.id) }
      if c.kind == .oracle { Button(L("เรื่องใหม่กับ \(c.name)", "New topic with \(c.name)")) { nav.newTopic(with: c.id) } }
      if c.bot != nil { Button(L("มอบงานให้ \(c.name)…", "Give \(c.name) a task…")) { nav.sheet = .newJob(c.id) } }
    })
  }
}
