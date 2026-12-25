import OracleCore
import SwiftUI

/// the window in front. The menu bar and its shortcuts act on its chat, also when that is a chat in a window of its own.
@MainActor @Observable public final class FrontWindow {
  public static let shared = FrontWindow()
  public internal(set) weak var nav: Nav?
}

/// there was nothing to do
@MainActor private func beep() {
  #if os(macOS)
  NSSound.beep()
  #endif
}

/// one line of the menu bar. Never grey: SwiftUI does not draw the menu bar anew when the store changes, and a line that was
/// grey at the start would keep its shortcut dead. When there is nothing to do it beeps.
private struct Line: View {
  let main: Nav, title: () -> String, keys: KeyboardShortcut?, when: (Nav) -> Bool, run: (Nav) -> Void
  @Environment(\.openWindow) private var openWindow
  init(_ main: Nav, _ title: @autoclosure @escaping () -> String, _ key: KeyEquivalent? = nil, _ with: EventModifiers = .command, when: @escaping (Nav) -> Bool = { _ in true }, run: @escaping (Nav) -> Void) {
    self.main = main; self.title = title; keys = key.map { KeyboardShortcut($0, modifiers: with) }; self.when = when; self.run = run
  }
  var body: some View {
    Button(title()) {
      #if os(macOS)
      // every window is closed: the main one comes back first
      if !NSApp.windows.contains(where: { ($0.isVisible || $0.isMiniaturized) && $0.styleMask.contains(.titled) }) { openWindow(id: "main") }
      #endif
      // asked now, not when the line was drawn: the window in front and its chat have changed since
      let now = FrontWindow.shared.nav ?? main
      if when(now) { run(now) } else { beep() }
    }.keyboardShortcut(keys)
  }
}
private struct OpenInWindow: View {
  let main: Nav
  @Environment(\.openWindow) private var openWindow
  var body: some View {
    Button(L("เปิดแชทนี้ในหน้าต่างใหม่", "Open this chat in a new window")) { if let c = (FrontWindow.shared.nav ?? main).chat { openWindow(id: "chat", value: c) } else { beep() } }
      .keyboardShortcut("o", modifiers: [.command, .shift])
  }
}

/// the menu bar and its shortcuts, the same in all three apps. `order` = the chats as the list shows them, top to bottom.
public struct KitCommands: Commands {
  let nav: Nav
  let order: () -> [ChatID]
  public init(nav: Nav, order: @escaping () -> [ChatID]) { self.nav = nav; self.order = order }
  /// keys answer a request only while its card can be seen: the chat is open and nothing lies over it
  private static func asked(_ n: Nav) -> Ask? {
    guard n.page == .chat, !n.palette, n.sheet == nil, let a = n.current?.asks.first, a.isApproval else { return nil }
    return a
  }
  private static func answer(_ n: Nav, _ a: AskAnswer, no: Bool = false) {
    guard let c = n.chat, let ask = asked(n) else { return }
    // the card shows a long command only in part: it is read there first, not allowed from a menu
    if !no, case .approval(_, _, _, let whole) = ask.kind, !whole { n.scroller.jump(); return }
    n.store.answer(ask, in: c, a)
  }

  public var body: some Commands {
    CommandGroup(replacing: .newItem) {
      Line(nav, L("เรื่องใหม่กับ oracle นี้", "New topic with this oracle"), "t") { $0.newTopic() }
      Line(nav, L("แชทใหม่…", "New chat…"), "n") { $0.page = .new }
      Line(nav, L("กลุ่มใหม่…", "New group…"), "n", [.command, .shift]) { $0.sheet = .newGroup }
      Line(nav, L("งานใหม่…", "New task…"), "t", [.command, .shift]) { $0.sheet = .newJob($0.chat) }
      Divider()
      OpenInWindow(main: nav)
    }
    CommandGroup(after: .textEditing) {
      Line(nav, L("ค้นในแชทนี้", "Find in this chat"), "f") { $0.find = $0.find ?? "" }
      Line(nav, L("ผลถัดไป", "Next match"), "g", when: { $0.find != nil }) { $0.findNext(1) }
      Line(nav, L("ผลก่อนหน้า", "Previous match"), "g", [.command, .shift], when: { $0.find != nil }) { $0.findNext(-1) }
    }
    CommandGroup(replacing: .toolbar) {
      Line(nav, L("ค้นหาและสั่งงาน", "Search and commands"), "k") { $0.palette.toggle() }
      Line(nav, L("รายละเอียด", "Details"), "i") { $0.toggle(.details) }
      Line(nav, L("รอคุณตอบ", "Waiting for you"), "i", [.command, .shift]) { $0.toggle(.needs) }
      Line(nav, L("งาน", "Tasks"), "k", [.command, .shift]) { $0.page = $0.page == .tasks ? .chat : .tasks }
      Line(nav, L("ซ่อนหรือแสดงรายชื่อ", "Show or hide the list"), "s", [.command, .control]) { $0.listHidden.toggle() }
      Divider()
      Line(nav, L("ตัวหนังสือใหญ่ขึ้น", "Larger text"), "+") { _ in size(1) }
      Line(nav, L("ตัวหนังสือเล็กลง", "Smaller text"), "-") { _ in size(-1) }
      Divider()
    }
    CommandMenu(L("แชท", "Chat")) {
      Line(nav, L("อนุญาต", "Allow"), .return, when: { Self.asked($0) != nil }) { Self.answer($0, .allow) }
      Line(nav, L("อนุญาตตลอดแชทนี้", "Allow for this chat"), .return, [.command, .shift], when: { Self.asked($0) != nil }) { Self.answer($0, .allowAlways) }
      Line(nav, L("ไม่อนุญาต", "Deny"), "d", [.command, .shift], when: { Self.asked($0) != nil }) { Self.answer($0, .deny(reason: nil), no: true) }
      Line(nav, L("หยุดคำตอบ", "Stop the answer"), ".", when: { $0.conversation?.canStop == true }) { n in if let c = n.chat { n.store.stopTurn(c) } }
      Divider()
      Line(nav, L("แชทที่รอคุณ", "Next chat that waits for you"), "j", when: { !$0.store.needsYou.isEmpty }) { $0.nextNeed() }
      Line(nav, L("แชทก่อนหน้า", "Previous chat"), .upArrow, [.command, .option]) { $0.step(-1, in: order()) }
      Line(nav, L("แชทถัดไป", "Next chat"), .downArrow, [.command, .option]) { $0.step(1, in: order()) }
      Line(nav, L("ไปที่ช่องพิมพ์", "Go to the text field"), "l") { $0.focus.take() }
      Line(nav, L("ไปข้อความล่าสุด", "Go to the newest message"), .downArrow) { $0.scroller.jump() }
      Divider()
      ForEach(1..<10) { n in Line(nav, L("แชทที่ \(n)", "Chat \(n)"), KeyEquivalent(Character("\(n)"))) { let o = order(); if n <= o.count { $0.go(o[n - 1]) } } }
    }
  }
  private func size(_ by: Int) { if let s = TextSize(rawValue: Prefs.shared.textSize.rawValue + by) { Prefs.shared.textSize = s } }
}

// ── ⌘K ──
/// one line of the ⌘K list: a chat or something to do
public struct PaletteItem: Identifiable {
  public var id: String
  public var title: String
  /// what it is, or where: "หัวข้อของ Solis"
  public var hint: String
  public var face: Face?
  public var symbol: String?
  /// "⌘T"
  public var keys: String?
  public var run: @MainActor () -> Void
  public init(id: String, title: String, hint: String = "", face: Face? = nil, symbol: String? = nil, keys: String? = nil, run: @escaping @MainActor () -> Void) {
    self.id = id; self.title = title; self.hint = hint; self.face = face; self.symbol = symbol; self.keys = keys; self.run = run
  }
}
public struct PaletteSection: Identifiable {
  public var id: String { title }
  public var title: String
  public var items: [PaletteItem]
  public init(title: String, items: [PaletteItem]) { self.title = title; self.items = items }
}

extension Nav {
  /// everything ⌘K can do for these words: what waits first, then chats, then commands
  public func paletteSections(_ words: String) -> [PaletteSection] {
    func item(_ c: Chat) -> PaletteItem {
      let hint: String
      switch c.kind {
      case .oracle: hint = c.about ?? ""
      case .topic: hint = c.parent.flatMap { store.chat($0)?.name }.map { L("เรื่องกับ \($0)", "Topic with \($0)") } ?? ""
      case .bot: hint = store.teams.first { $0.id == c.team }?.name ?? c.about ?? ""
      case .group: hint = L("กลุ่ม \(c.members.count) oracle", "Group of \(c.members.count)")
      case .session: hint = c.place?.folder ?? ""
      }
      return PaletteItem(id: c.id, title: Say.name(c), hint: c.needsYou ? Say.line(c).text : hint, face: c.face, run: { [weak self] in self?.go(c.id) })
    }
    let found = store.find(words)
    let waits = found.filter(\.needsYou), rest = found.filter { !$0.needsYou && $0.kind != .session }, fleet = found.filter { !$0.needsYou && $0.kind == .session }
    let w = words.trimmingCharacters(in: .whitespaces).lowercased()
    #if os(macOS)
    let dark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    #else
    let dark = Prefs.shared.look == .dark || (Prefs.shared.look == .auto && UITraitCollection.current.userInterfaceStyle == .dark)
    #endif
    var acts: [PaletteItem] = [
      PaletteItem(id: "topic", title: L("เรื่องใหม่กับ \(current.map(Say.name) ?? "oracle นี้")", "New topic with \(current.map(Say.name) ?? "this oracle")"), hint: "", symbol: "plus.bubble", keys: "⌘T") { [weak self] in self?.palette = false; self?.newTopic() },
      PaletteItem(id: "group", title: L("กลุ่มใหม่", "New group"), hint: L("คุยกับหลาย oracle พร้อมกัน", "Several oracles in one chat"), symbol: "person.2", keys: "⇧⌘N") { [weak self] in self?.palette = false; self?.sheet = .newGroup },
      PaletteItem(id: "job", title: L("มอบงานใหม่", "New task"), hint: L("ให้ไปทำแล้วมาบอกผล", "Done on its own, then reported"), symbol: "checklist", keys: "⇧⌘T") { [weak self] in self?.palette = false; self?.sheet = .newJob(self?.chat) },
      PaletteItem(id: "tasks", title: L("ดูงานทั้งหมด", "All tasks"), hint: "", symbol: "list.bullet.rectangle", keys: "⇧⌘K") { [weak self] in self?.palette = false; self?.page = .tasks },
      PaletteItem(id: "details", title: L("รายละเอียดของแชทนี้", "Details of this chat"), hint: "", symbol: "sidebar.right", keys: "⌘I") { [weak self] in self?.palette = false; self?.toggle(.details) },
      PaletteItem(id: "look", title: dark ? L("ใช้หน้าจอสว่าง", "Light appearance") : L("ใช้หน้าจอมืด", "Dark appearance"), hint: "", symbol: dark ? "sun.max" : "moon") { [weak self] in Prefs.shared.look = dark ? .light : .dark; self?.palette = false },
      PaletteItem(id: "lang", title: Prefs.shared.lang == .th ? "English" : "ภาษาไทย", hint: L("เปลี่ยนภาษา", "Change language"), symbol: "globe") { [weak self] in Prefs.shared.lang = Prefs.shared.lang == .th ? .en : .th; self?.palette = false },
    ]
    if let c = chat, let ses = current, ses.session != nil {
      if ses.state == .asleep || ses.state == .failed { acts.append(PaletteItem(id: "wake", title: L("ปลุก \(ses.name) ให้ตื่นไว้", "Keep \(ses.name) awake"), hint: L("ตอบเร็วขึ้น", "Answers faster"), symbol: "sunrise") { [weak self] in self?.palette = false; self?.wake(c) }) }
      if ses.state == .awake { acts.append(PaletteItem(id: "sleep", title: L("ให้ \(ses.name) หลับ", "Let \(ses.name) sleep"), hint: L("แชทยังอยู่ พิมพ์เมื่อไหร่ก็ตื่น", "The chat stays; a message wakes it"), symbol: "moon.zzz") { [weak self] in self?.palette = false; self?.sleep(c) }) }
    }
    if !w.isEmpty { acts = acts.filter { $0.title.lowercased().contains(w) || $0.id.contains(w) } }
    return [
      PaletteSection(title: L("รอคุณตอบ", "Waiting for you"), items: waits.map(item)),
      PaletteSection(title: w.isEmpty ? L("ล่าสุด", "Recent") : L("แชท", "Chats"), items: rest.prefix(w.isEmpty ? 6 : 12).map(item)),
      PaletteSection(title: L("สั่งงาน", "Commands"), items: acts),
      PaletteSection(title: Say.runningHere, items: w.isEmpty ? [] : fleet.prefix(8).map(item)),
    ].filter { !$0.items.isEmpty }
  }

  // ── what a row's or a message's menu does ──
  /// answer this message: it shows above the text field and goes along as a quote
  public func reply(to m: Message) {
    let who = m.author == .me ? L("คุณ", "You") : m.name ?? current?.name ?? ""
    conversation?.quote = Quote(name: who, text: Transcript.oneLine(Transcript.plain(m.text), 240))
    focus.take()
  }
  public func wake(_ id: ChatID) { Task { do { try await store.wake(id) } catch { store.conversation(id).problem = error.localizedDescription } } }
  public func sleep(_ id: ChatID) { Task { do { try await store.sleep(id) } catch { store.conversation(id).problem = error.localizedDescription } } }
  /// names for "@" in a group, best match first
  public var mentions: [Member] {
    guard let q = focus.mention?.lowercased(), let c = current, c.kind == .group else { return [] }
    return c.members.filter { q.isEmpty || $0.name.lowercased().hasPrefix(q) } + c.members.filter { !q.isEmpty && !$0.name.lowercased().hasPrefix(q) && $0.name.lowercased().contains(q) }
  }
}

/// keeps a list still while the pointer is over it: rows may change, but none moves under a click
@MainActor public final class Steady {
  private var kept: [String] = []
  public init() {}
  public func order<T: Identifiable>(_ fresh: [T], still: Bool) -> [T] where T.ID == String {
    guard still, !kept.isEmpty else { kept = fresh.map(\.id); return fresh }
    let place = Dictionary(kept.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
    let out = fresh.enumerated().sorted { (place[$0.element.id] ?? .max, $0.offset) < (place[$1.element.id] ?? .max, $1.offset) }.map(\.element)
    kept = out.map(\.id)
    return out
  }
}
