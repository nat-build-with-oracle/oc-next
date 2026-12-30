import OracleCore
import SwiftUI

/// what one window shows. The look decides how; this only remembers, so the menu bar, shortcuts, the palette and the
/// lists all do the same thing.
@MainActor @Observable public final class Nav {
  /// what fills the big pane. menu and settings are for screenshots only (their real homes are other windows). places: all chats of one
  /// oracle (`about`). screen: the terminal of the open chat
  public enum Page: String, Sendable { case chat, tasks, new, menu, settings, places, screen, all }
  public enum Panel: String, Sendable { case details, needs }
  public enum Sheet: Hashable, Identifiable, Sendable {
    case newGroup, newJob(ChatID?), rename(ChatID), look(ChatID)
    /// Oracle One: a new worktree of an oracle (its id), asked for at this chat, and the end of the one a chat is in
    case branch(String, from: ChatID?), close(ChatID)
    public var id: Self { self }
  }

  @ObservationIgnored public let store: OracleStore
  @ObservationIgnored public let scroller = ChatScroller()
  @ObservationIgnored public let focus = ComposerFocus()
  @ObservationIgnored private let remembers: Bool

  public private(set) var chat: ChatID?
  public var page: Page = .chat
  /// whom the page "places" is about
  public var about: String?
  public var panel: Panel?
  /// the panel has a place of its own beside the chat: Esc leaves it where it is
  public var panelStays = false
  public var sheet: Sheet?
  public var palette = false
  /// the list's search words
  public var words = ""
  /// show one team only; nil = everyone
  public var team: String?
  /// list sections somebody opened (false) or closed (true); the others follow their size
  private var folds: [String: Bool] { didSet { if remembers { UserDefaults.standard.set(folds, forKey: "folds") } } }
  public var listHidden = false
  /// the list as a tree: what hangs together stands together (Oracle One: an oracle, and the computers it is on)
  public var asTree: Bool { didSet { if remembers { UserDefaults.standard.set(asTree, forKey: "tree") } } }
  /// messages whose steps are open
  public var openSteps: Set<String> = []
  /// the list tells side jobs too (Oracle One: what runs in a worktree), not only one chat for each place
  public var showsJobs: Bool { didSet { if remembers { UserDefaults.standard.set(showsJobs, forKey: "jobs") } } }
  /// ⌘J and ⌘L where a message can go to several chats at once; the text field sets it. true: ⌘L
  @ObservationIgnored public var wide: ((_ family: Bool) -> Void)?
  /// search in the open chat; nil = closed
  public var find: String? { didSet { if find != oldValue { if oldValue == nil, let chat { store.widen(chat) }; hit = 0; showHit() } } }
  public private(set) var hit = 0
  /// the "@" name that Return would take
  public private(set) var mentionIndex = 0
  /// where there is room for one column only (a phone): the chat is in front, not the list
  public var isInChat = false
  /// the list and the chat stand side by side: the open chat is marked in the list. On a phone nothing is marked
  public internal(set) var isSplit = false
  /// how a small screen shows what lies over the chat (Touch/Shell.swift). Seen by SwiftUI, all four: they are set after the
  /// first look at `layer`, and a sheet that was not told would never come
  public var panelIsLayer = false
  /// pages and panels with a place of their own in this look (a tab), so they are not a sheet
  public var ownPages: Set<Page> = []
  public var ownPanels: Set<Panel> = []
  /// and the same for the search
  public var ownsPalette = false
  /// The app that opened a chat here by its address, and the way back to it. It stays until it is taken
  public var cameFrom: URL?
  /// a picture only: what the pointer would be over
  public internal(set) var hovered: String?

  public init(store: OracleStore, remembers: Bool = false) {
    self.store = store
    self.remembers = remembers
    showsJobs = remembers && UserDefaults.standard.bool(forKey: "jobs")
    asTree = remembers && UserDefaults.standard.bool(forKey: "tree")
    folds = remembers ? UserDefaults.standard.dictionary(forKey: "folds") as? [String: Bool] ?? [:] : [:]
  }

  /// open a chat and put the cursor into its text field. inFront false: it is the chosen one, but on a phone the list stays
  public func go(_ id: ChatID?, inFront: Bool = true) {
    let id = id.map { store.chat($0)?.id ?? $0 }
    page = .chat
    palette = false
    if panelIsLayer { panel = nil }
    if inFront { isInChat = id != nil }
    #if os(iOS)
    // a chat behind the list is not read; the shell opens it where both have room
    if inFront { shows(id); if store.open != id { store.open = id } }
    #endif
    guard id != chat else { focus.take(); return }
    chat = id
    find = nil
    #if os(macOS)
    shows(id)
    store.open = id
    #endif
    scroller.reset()
    if remembers, let id { UserDefaults.standard.set(id, forKey: "chat") }
    focus.take()
  }
  /// where to start: the chat of last time, else the one that waits, else the newest. purrbot's lists come a moment after
  /// the window; whoever opens something in the meantime has chosen already
  /// inFront false: a phone starts with the list
  public func start(inFront: Bool = true) {
    guard chat == nil else { return }
    let last = remembers ? UserDefaults.standard.string(forKey: "chat") : nil
    if let last = last.flatMap({ store.chat($0)?.id }) { return go(last, inFront: inFront) }
    Task {
      for _ in 0..<100 where !store.isListed { try? await Task.sleep(for: .seconds(0.1)) }
      guard chat == nil, page == .chat, sheet == nil, !palette else { return }
      go(last.flatMap { store.chat($0)?.id } ?? store.needsYou.first?.id ?? store.recent.first?.id ?? (store.readsRows ? store.fleet.first?.id : nil), inFront: inFront)
    }
  }
  /// the open chat has another place by now: a running session's row that became an oracle's work. The window goes there with it
  func follow() {
    guard let was = chat, let now = store.chat(was)?.id, now != was else { return }
    chat = now
    scroller.reset()
    if inView != nil { shows(now) }
    if store.open == was { store.open = now }
    if remembers { UserDefaults.standard.set(now, forKey: "chat") }
  }
  /// The store leaves what a window shows as it is, also when another window lies in front. It hears this before it hears which chat is
  /// open: the one that was left may then go at once
  func shows(_ id: ChatID?) { store.shows(isAway ? nil : id, in: self) }
  /// this window is not on the screen
  @ObservationIgnored var isAway = false
  /// the chat one sees in this window; none while a phone shows its list
  var inView: ChatID? {
    #if os(iOS)
    isSplit || isInChat ? chat : nil
    #else
    chat
    #endif
  }
  public var current: Chat? { chat.flatMap { store.chat($0) } }
  public var conversation: Conversation? { chat.map { store.conversation($0) } }
  /// the open chat is what one looks at: nothing lies over it
  public var isInSight: Bool {
    #if os(iOS)
    guard layer == nil, isSplit || isInChat, !ownPanels.contains(where: { $0 == panel }), !AskGate.shared.isReading else { return false }
    #endif
    return page == .chat && !palette && sheet == nil
  }
  /// and nothing is half written: a key may answer its card
  public var isCalm: Bool { isInSight && conversation?.draft.isEmpty != false }
  /// and the card is on the screen. A card's own hidden buttons for ⌘↩ and ⇧⌘D are there only while this is true
  public var cardTakesKeys: Bool { isCalm && scroller.atBottom }

  /// the chat after or before this one in a list the look shows
  public func step(_ by: Int, in list: [ChatID]) {
    guard !list.isEmpty else { return }
    guard let c = chat, let i = list.firstIndex(of: c) else { return go(list.first) }
    go(list[(i + by + list.count) % list.count])
  }
  /// the next chat that waits for the person
  public func nextNeed() {
    let all = store.needsYou.map(\.id)
    guard !all.isEmpty else { return }
    if let c = chat, let i = all.firstIndex(of: c) { go(all[(i + 1) % all.count]) } else { go(all.first) }
  }
  /// a new topic with the oracle of the open chat (or this one); its first message names it
  public func newTopic(with oracle: ChatID? = nil) {
    guard let c = (oracle ?? chat).flatMap({ store.chat($0) }) else { page = .new; return }
    let home = c.kind == .topic ? c.parent ?? c.id : c.id
    guard store.chat(home)?.kind == .oracle else { page = .new; return }
    go(store.newTopic(with: home))
  }
  public func toggle(_ p: Panel) { panel = panel == p ? nil : p }
  /// is this section of the list closed? "fleet", and teams with many oracles, start closed.
  /// Name sections "fleet", "groups", "oracles", "team:<id>", "topics:<oracle>"
  public func isFolded(_ section: String, count: Int = 0) -> Bool { folds[section] ?? (section == "fleet" || count > 8) }
  public func fold(_ section: String, count: Int = 0) { folds[section] = !isFolded(section, count: count) }

  // ── search in the chat ──
  public var hits: [ID] {
    guard let f = find?.trimmingCharacters(in: .whitespaces), !f.isEmpty else { return [] }
    return conversation?.messages.filter { $0.text.localizedCaseInsensitiveContains(f) }.map(\.id) ?? []
  }
  public typealias ID = String
  /// the newest hit first; +1 goes further up
  public func findNext(_ by: Int = 1) { let n = hits.count; guard n > 0 else { return }; hit = (hit + by + n) % n; showHit() }
  private func showHit() { let h = hits; if !h.isEmpty { scroller.show(h[h.count - 1 - min(hit, h.count - 1)], words: true) } }
  /// search also in what was said before: older messages come in, and the next match further up is shown
  public func findOlder() {
    guard let c = chat else { return }
    let had = hits.count
    store.loadOlder(c)
    if hits.count > had { hit = had }
    showHit()
  }

  // ── keys of the text field ──
  /// everything the chat's text field does with keys: send, ↑ takes the last waiting message back, 1 to 9 answer a menu,
  /// ↑ ↓ Return pick an "@" name, Esc closes
  public var keys: ComposerKeys {
    var k = ComposerKeys { [weak self] in self?.send() }
    k.up = { [weak self] in guard let self, let c = chat, conversation?.queue.isEmpty == false else { return false }; store.takeBack(c); return true }
    k.escape = { [weak self] in self?.escape() ?? false }
    k.digit = { [weak self] in self?.choose($0) ?? false }
    k.pick = { [weak self] in self?.pick($0) ?? false }
    return k
  }
  public func send() {
    if let c = chat, conversation?.draft.isEmpty == true, cardTakesKeys, let a = current?.asks.last, !a.boxes.isEmpty, AskGate.shared.mayAllow(a), let all = AskGate.shared.several(a) { store.answer(a, in: c, all); return }
    guard let c = chat, conversation?.canSend == true else { return }
    store.send(c)
    scroller.jump()
  }
  /// answer the open chat's menu by its number; false when there is none. Out of sight, or a long question nobody has opened:
  /// then the key only brings it onto the screen
  @discardableResult public func choose(_ n: Int) -> Bool {
    guard let c = chat, let a = current?.asks.last, case .menu(_, let options) = a.kind, let o = options.first(where: { $0.id == n }), !o.takesText else { return false }
    guard cardTakesKeys, AskGate.shared.mayAllow(a) else { scroller.jump(); return true }
    // boxes: a number ticks one, and Return sends them
    if o.isOn != nil { AskGate.shared.tick(n, a) } else { store.answer(a, in: c, .choose(n, text: nil)) }
    return true
  }
  private func pick(_ p: ComposerKeys.Pick) -> Bool {
    let all = mentions
    guard !all.isEmpty else { return false }
    switch p {
    case .up: mentionIndex = (min(mentionIndex, all.count - 1) + all.count - 1) % all.count
    case .down: mentionIndex = (min(mentionIndex, all.count - 1) + 1) % all.count
    case .take: focus.complete(all[min(mentionIndex, all.count - 1)].name); mentionIndex = 0
    }
    return true
  }

  /// Escape closes the top-most thing; false when there is nothing to close
  @discardableResult public func escape() -> Bool {
    if sheet != nil { sheet = nil; return true }
    if palette { palette = false; focus.take(); return true }
    if find != nil { find = nil; focus.take(); return true }
    if let c = conversation, c.quote != nil { c.quote = nil; return true }
    if page != .chat { page = .chat; focus.take(); return true }
    if !words.isEmpty { words = ""; return true }
    if panel != nil, !panelStays { panel = nil; return true }
    return false
  }
}

/// on every window's root (`followsWindow`)
struct Follower: View {
  let nav: Nav
  @Environment(\.scenePhase) private var phase
  var body: some View {
    Color.clear.frame(width: 0, height: 0).accessibilityHidden(true).onChange(of: nav.current?.id) { nav.follow() }
      .onAppear { nav.shows(nav.inView) }.onDisappear { nav.shows(nil) }
      // a window in the app switcher shows nobody anything
      .onChange(of: phase) { nav.isAway = phase == .background; nav.shows(nav.inView) }
  }
}
