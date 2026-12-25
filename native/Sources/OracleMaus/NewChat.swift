import OracleCore
import OracleKit
import SwiftUI

/// the page "whom to write to": type a name, Return opens it
struct NewChatPage: View {
  let nav: Nav
  @State private var model: PaletteModel
  init(nav: Nav) {
    self.nav = nav
    _model = State(initialValue: PaletteModel(close: { nav.page = .chat; nav.focus.take() }) { NewChatWho.sections(nav, $0) })
  }
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 8) {
        Txt(L("คุยกับใครดี", "Who do you want to talk to?"), .title, T.text).lineLimit(1)
        Spacer(minLength: 0)
        Button { nav.sheet = .newGroup } label: { Label(L("กลุ่มใหม่", "New group"), systemImage: "person.2") }.buttonStyle(Pill(height: 28)).help(L("คุยกับหลาย oracle พร้อมกัน ⇧⌘N", "Several oracles in one chat ⇧⌘N"))
        RoundButton(symbol: "xmark", words: L("กลับไปที่แชท Esc", "Back to the chat Esc"), size: 28) { nav.escape() }
      }.frame(height: 52)
      SheetField(height: 44, plain: true) { PaletteField(L("พิมพ์ชื่อ oracle กลุ่ม หรือโฟลเดอร์", "Name of an oracle, a group or a folder"), model: model) }.padding(.top, 8).padding(.bottom, 4)
      if nav.store.recent.isEmpty, model.words.isEmpty {
        DetailsEmpty("person.crop.circle.badge.questionmark", L("ยังไม่มี oracle", "No oracles yet"), L("โฟลเดอร์ที่คุณใช้ Claude Code จะขึ้นในรายชื่อเอง เมื่อ purrbot เปิดอยู่", "Folders you use Claude Code in show up in the list by themselves while purrbot runs")).frame(maxHeight: .infinity)
      } else { PaletteList(model: model).padding(.horizontal, -8) }
    }.frame(maxWidth: 640).padding(.horizontal, 24).frame(maxWidth: .infinity, maxHeight: .infinity).background(T.page)
  }
}

@MainActor enum NewChatWho {
  /// a new topic first, then oracles, groups, teams and what runs on this Mac
  static func sections(_ nav: Nav, _ words: String) -> [PaletteSection] {
    // the kit's lines can be changed but not made from outside: take one of ⌘K's as a mould
    guard let mould = nav.paletteSections("").last, let one = mould.items.first else { return [] }
    func line(id: String, title: String, hint: String, face: Face? = nil, symbol: String? = nil, keys: String? = nil, run: @escaping @MainActor () -> Void) -> PaletteItem {
      var i = one
      i.id = id; i.title = title; i.hint = hint; i.face = face; i.symbol = symbol; i.keys = keys; i.run = run
      return i
    }
    func part(title: String, items: [PaletteItem]) -> PaletteSection { var p = mould; p.title = title; p.items = items; return p }
    let s = nav.store, w = words.trimmingCharacters(in: .whitespaces), all = !w.isEmpty
    // newest first without words, best match first with words
    let found = all ? s.find(w) : s.oracles + s.groups + s.teams.flatMap { s.bots(of: $0.id).filter { $0.kind == .bot } } + s.fleet
    func pick(_ k: ChatKind) -> [Chat] { found.filter { $0.kind == k } }
    let oracles = pick(.oracle)
    let home = nav.current.flatMap { $0.kind == .topic ? $0.parent.flatMap { s.chat($0) } : $0 }.flatMap { $0.kind == .oracle ? $0 : nil }
    let topicWith = all ? oracles.first : home ?? oracles.first
    func item(_ c: Chat, _ hint: String) -> PaletteItem { line(id: c.id, title: Say.name(c), hint: hint, face: c.face, run: { [weak nav] in nav?.go(c.id) }) }
    func team(_ c: Chat) -> String { [s.teams.first { $0.id == c.team }?.name, c.about].compactMap { $0 }.joined(separator: " · ") }
    var top = topicWith.map { o in [line(id: "topic", title: L("เรื่องใหม่กับ \(o.name)", "New topic with \(o.name)"), hint: L("แชทแยก เริ่มจากศูนย์", "A separate, empty chat"), symbol: "plus.bubble", keys: o.id == home?.id ? "⌘T" : nil, run: { [weak nav] in nav?.newTopic(with: o.id) })] } ?? []
    if !all { top.append(line(id: "group", title: L("กลุ่มใหม่", "New group"), hint: L("คุยกับหลาย oracle พร้อมกัน", "Several oracles in one chat"), symbol: "person.2", keys: "⇧⌘N", run: { [weak nav] in nav?.sheet = .newGroup })) }
    var out = [
      part(title: L("เริ่มใหม่", "Start something new"), items: top),
      part(title: "Oracle", items: oracles.map { item($0, $0.about ?? "") }),
      part(title: L("กลุ่ม", "Groups"), items: pick(.group).map { item($0, L("\($0.members.count) oracle", "\($0.members.count) oracles")) }),
    ]
    if all { out.append(part(title: L("เรื่อง", "Topics"), items: pick(.topic).prefix(8).map { c in item(c, c.parent.flatMap { s.chat($0)?.name }.map { L("กับ \($0)", "with \($0)") } ?? "") })) }
    // a hundred team members would bury everything: without words only what was used
    var seen: Set<ChatID> = []
    out.append(part(title: L("ในทีม", "In a team"), items: pick(.bot).filter { all || $0.last != nil }.filter { seen.insert($0.id).inserted }.prefix(all ? 20 : 8).map { item($0, team($0)) }))
    out.append(part(title: L("กำลังรันบนเครื่องนี้", "Running on this Mac"), items: pick(.session).map { item($0, $0.place?.folder ?? "") }))
    return out.filter { !$0.items.isEmpty }
  }
}
