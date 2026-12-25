import OracleCore
import OracleKit
import SwiftUI

/// ⌘N: whom to write to. The cursor is in the field; Return takes the first line.
struct NewChatPage: View {
  let nav: Nav
  @State private var model: PaletteModel
  init(nav: Nav) { self.nav = nav; _model = State(initialValue: PaletteModel(close: { nav.escape() }) { NewChatPage.sections(nav, $0) }) }

  var body: some View {
    @Bindable var model = model
    VStack(spacing: 0) {
      PageHeader(title: L("แชทใหม่", "New chat")) { IconButton(symbol: "xmark", words: L("ปิด  Esc", "Close  Esc")) { nav.escape() } }
      VStack(alignment: .leading, spacing: 8) {
        HStack(spacing: 10) {
          Image(systemName: "magnifyingglass").font(.system(size: 15)).foregroundStyle(T.text3).accessibilityHidden(true)
          KeyField(L("จะคุยกับใคร พิมพ์ชื่อหรือเรื่องที่ถนัด", "Who do you want to talk to? Name or skill"), text: $model.words, size: 15, color: T.text, hint: T.text3, keys: model.key).frame(minHeight: 26)
        }.padding(.horizontal, 14).frame(minHeight: 44).background(T.raised, in: .rect(cornerRadius: 14, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(T.focusLine, lineWidth: 1)).padding(.horizontal, 8)
        PickList(model: model, nav: nav, nothing: L("ลองพิมพ์แค่ต้นชื่อ", "Try just the start of the name"), offersTopic: true)
      }.frame(maxWidth: 620).padding(.horizontal, 12).padding(.top, 8)
    }.frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  /// start something on top, then oracles, groups, what runs on this Mac, and the others in the teams
  static func sections(_ nav: Nav, _ words: String) -> [PaletteSection] {
    let store = nav.store, all = words.trimmingCharacters(in: .whitespaces).isEmpty, found = all ? [] : store.find(words)
    func item(_ c: Chat) -> PaletteItem {
      let hint: String = switch c.kind {
      case .group: L("กลุ่ม \(c.members.count) oracle", "Group of \(c.members.count)")
      case .session: c.place?.folder ?? ""
      case .bot: [store.teams.first { $0.id == c.team }?.name, c.about].compactMap { $0 }.joined(separator: " · ")
      default: c.about ?? ""
      }
      return Pick.item(nav, id: c.id, title: Say.name(c), hint: hint, face: c.face, run: { [weak nav] in nav?.go(c.id) })
    }
    func some(_ kind: ChatKind, _ list: [Chat]) -> [PaletteItem] { (all ? list : found.filter { $0.kind == kind }).map(item) }
    // the oracle a new topic would be with: the best match, else the one whose chat is open
    let open = nav.current.flatMap { $0.kind == .topic ? $0.parent.flatMap { store.chat($0) } : $0 }
    let with = all ? (open?.kind == .oracle ? open : store.oracles.first) : found.first { $0.kind == .oracle }
    var start: [PaletteItem] = []
    if let o = with { start.append(Pick.item(nav, id: "topic", title: L("เรื่องใหม่กับ \(o.name)", "New topic with \(o.name)"), hint: L("แชทแยก เริ่มจากศูนย์", "A separate chat, from a clean start"), symbol: "plus.bubble", keys: all && open?.id == o.id ? "⌘T" : nil, run: { [weak nav] in nav?.newTopic(with: o.id) })) }
    if all, store.teams.contains(where: { $0.bots.count > 1 }) { start.append(Pick.item(nav, id: "group", title: L("กลุ่มใหม่", "New group"), hint: L("คุยกับหลาย oracle พร้อมกัน", "Several oracles in one chat"), symbol: "person.2", keys: "⇧⌘N", run: { [weak nav] in nav?.sheet = .newGroup })) }
    return [
      Pick.section(nav, title: L("เริ่มใหม่", "Start"), items: start),
      Pick.section(nav, title: "Oracle", items: some(.oracle, store.oracles)),
      Pick.section(nav, title: L("กลุ่ม", "Groups"), items: some(.group, store.groups)),
      Pick.section(nav, title: L("กำลังรันบนเครื่องนี้", "Running on this Mac"), items: some(.session, store.fleet)),
      Pick.section(nav, title: L("คนอื่นในทีม", "Others in your teams"), items: some(.bot, store.workers.filter { $0.kind == .bot })),
    ].filter { !$0.items.isEmpty }
  }
}

/// the kit's rows cannot be made outside the kit (no public init), so these are its own rows with new contents
@MainActor private enum Pick {
  static func item(_ nav: Nav, id: String, title: String, hint: String, face: Face? = nil, symbol: String? = nil, keys: String? = nil, run: @escaping @MainActor () -> Void) -> PaletteItem {
    // the list of commands is never empty
    var i = blank(nav).items[0]
    i.id = id; i.title = title; i.hint = hint; i.face = face; i.symbol = symbol; i.keys = keys; i.run = run
    return i
  }
  static func section(_ nav: Nav, title: String, items: [PaletteItem]) -> PaletteSection { var s = blank(nav); s.title = title; s.items = items; return s }
  private static var kept: PaletteSection?
  private static func blank(_ nav: Nav) -> PaletteSection { if let kept { return kept }; let s = nav.paletteSections("").last { !$0.items.isEmpty }!; kept = s; return s }
}
