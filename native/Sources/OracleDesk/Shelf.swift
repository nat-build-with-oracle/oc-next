import OracleCore
import OracleKit
import SwiftUI

// What plugins show on this device. Oracle One of a Mac runs them; this asks it one question for everything that is on the screen, and gets what is another one. On the Mac it goes through
// a socket (ShelfWay.swift), on a device through the door. What is not on the screen is not asked for, and an app behind another asks nothing.

@MainActor @Observable final class PluginShelf {
  /// one that stands somewhere. shows(nil): it has nothing to say now
  struct View { var seen: PluginSeen, sum: String? }
  struct Key: Hashable { var id: String, place: PluginPlace, size: PackSize? }
  /// An oracle brought something a moment ago: its face goes to the tile, once. (Flight.swift)
  struct Brought: Equatable { var id: String, fed: PluginFed }

  /// every plugin there is, on or not. isKnown: Oracle One has answered
  private(set) var all: [PluginShown] = []
  private(set) var isKnown = false
  private(set) var views: [Key: View] = [:]
  private(set) var brought: Brought?
  /// It was activated here or put on this page a moment ago: a still rim and a word say where it went, for four seconds
  private(set) var lit: String?
  /// whose card stands on the screen now, drawn by Oracle One: this page steps back behind it. Never on a device
  private(set) var card: String?
  /// "Open" was pressed on that card: whose page shall stand here now (Desk.followShelf)
  @ObservationIgnored fileprivate(set) var go: String?
  @ObservationIgnored private var went: String?
  /// on a device somebody pressed one that only the Mac can say yes to
  var elsewhere: String?

  /// The menu that is open (MenuApps.swift): the word at the right of each line, and what was opened in it. They are of one oracle, and gone with its menu
  private(set) var lines: [String: PluginSeen] = [:]
  private(set) var opened: [String: PluginSeen] = [:]
  /// of whom the person wants to be reminded, as Oracle One of the Mac keeps it
  private(set) var bells: [PluginBell] = []

  @ObservationIgnored let ask: @Sendable (PluginAsk) async -> Data?
  /// what is on the screen, and how often
  @ObservationIgnored private var wanted: [Key: Int] = [:]
  @ObservationIgnored private var pressed: Set<String> = []
  /// what a face of its own has said, one after the other (says)
  @ObservationIgnored private var saying: [String: Task<Void, Never>] = [:]
  /// a press is never overtaken: what was asked for before it is older than what it brings
  @ObservationIgnored private var presses = 0
  /// nobody answered the last time
  @ObservationIgnored private(set) var isAlone = false
  @ObservationIgnored private var sum: String?
  @ObservationIgnored private var lang = ""
  @ObservationIgnored private var isAsking = false
  @ObservationIgnored private var isLate = false
  /// the Oracle One of this Mac does not know `look` yet
  @ObservationIgnored private var isOld = false
  @ObservationIgnored private var lastFlight = Date.distantPast
  @ObservationIgnored private var lastWhole = Date.distantPast
  /// this is a device, and the Mac is somewhere else
  @ObservationIgnored private let isFar: Bool
  init(isFar: Bool, _ ask: @escaping @Sendable (PluginAsk) async -> Data?) { (self.isFar, self.ask) = (isFar, ask) }

  func view(_ id: String, _ place: PluginPlace, _ size: PackSize? = nil) -> PluginSeen? { views[Key(id: id, place: place, size: size)]?.seen }
  /// This one is on the screen now, or not any more (View.shelved)
  func want(_ k: Key, _ on: Bool) {
    let n = (wanted[k] ?? 0) + (on ? 1 : -1)
    wanted[k] = n > 0 ? n : nil
    if on, n == 1 { Task { await look() } }
  }
  /// One question at a time; what is wanted meanwhile is asked for after it
  func look() async {
    guard !isAsking else { isLate = true; return }
    isAsking = true
    repeat { isLate = false; await once() } while isLate
    isAsking = false
  }
  private func once() async {
    // (while a card stands there it is asked four times a second how that goes, and what stands under it as often as always)
    let isWhole = card == nil || -lastWhole.timeIntervalSinceNow > 1.9
    if isWhole { lastWhole = .now }
    let now = Prefs.shared.lang.rawValue
    if lang != now { (lang, sum) = (now, nil); for k in views.keys { views[k]!.sum = nil } }
    let wants = !isWhole ? [] : wanted.keys.sorted { ($0.id, $0.place.rawValue) < ($1.id, $1.place.rawValue) }.map { PluginWanted(id: $0.id, place: $0.place, size: $0.size, sum: views[$0]?.sum) }
    let calm = ProcessInfo.processInfo.isLowPowerModeEnabled, n = presses
    guard let d = await ask(isOld ? PluginAsk(do: "tiles") : PluginAsk(looking: wants, sum: sum, lang: now, calm: calm)) else { isAlone = true; gone(); return }
    isAlone = false
    guard let l = PluginLooked.read(d) else { if isOld { gone() } else { isOld = true; isLate = true }; return }
    if let a = l.all, a != all || !isKnown {
      arrived(a); all = a
      #if os(macOS)
      housed()
      #endif
    }
    if !isKnown { isKnown = true }
    if !isOld, n == presses, (l.bells ?? []) != bells { rings(l.bells ?? []) }
    (sum, card) = (l.sum, l.card == card ? card : l.card)
    // (it is said for a moment, and counts once: whoever goes on from there is not brought back)
    if l.go != went { went = l.go; go = l.go }
    if n == presses { for v in l.views { views[Key(id: v.id, place: v.place, size: v.size)] = View(seen: v.seen, sum: v.sum) } } else if !l.views.isEmpty { isLate = true }
    // (one that is older than `look` is asked for each view, when its number is another one)
    if isOld { for k in wanted.keys { if let s = all.first(where: { $0.id == k.id }), s.rev != views[k]?.seen.rev { await read(k) } } }
    let ids = Set(all.filter { $0.state == .on || $0.isOurs }.map(\.id))
    if views.keys.contains(where: { !ids.contains($0.id) }) { views = views.filter { ids.contains($0.key.id) } }
  }
  /// Nobody answers: then there are only our own pages, and it may be a newer one that comes back. On a device the line breaks often, and what stood there goes on standing there
  private func gone() { guard !isFar else { isOld = false; return }; if !all.isEmpty { all = [] }; if !views.isEmpty { views = [:] }; if card != nil { card = nil }; (sum, isOld) = (nil, false) }
  private func read(_ k: Key, again: Bool = false) async {
    var q = PluginAsk(do: "view", id: k.id, place: k.place, lang: Prefs.shared.lang.rawValue, again: again)
    q.size = k.size
    if let d = await ask(q), let s = try? JSONDecoder().decode(PluginSeen.self, from: d) { views[k] = View(seen: s, sum: s.sum) }
  }
  /// Whose tools were called since the last look: one of them, at most once in ten seconds, and only where one sees it. Not at the first look
  private func arrived(_ new: [PluginShown]) {
    guard isKnown else { return }
    let on = new.filter { p in p.state == .on && all.contains { $0.id == p.id && $0.state != .on } }.map(\.id)
    if !on.isEmpty {
      // (what stood there was a sample, or is from before: nothing of that is shown as if it were true now)
      views = views.filter { !on.contains($0.key.id) }
      (lastWhole, isLate) = (.distantPast, true)
      light(on[0])
    }
    guard !ProcessInfo.processInfo.isLowPowerModeEnabled, -lastFlight.timeIntervalSinceNow > 10 else { return }
    let was = Dictionary(all.map { ($0.id, $0.fed?.at ?? 0) }) { a, _ in a }
    guard let p = new.first(where: { p in p.fed.map { $0.at > was[p.id] ?? .max && !$0.by.isEmpty } ?? false && wanted.keys.contains { $0.id == p.id && $0.place == .tile } }) else { return }
    (lastFlight, brought) = (.now, Brought(id: p.id, fed: p.fed!))
  }
  func landed() { brought = nil }
  func light(_ id: String) {
    withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.3)) { lit = id }
    Task { try? await Task.sleep(for: .seconds(4)); if lit == id { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.3)) { lit = nil } } }
  }

  // ── in the menu of an oracle ──
  private static func round(_ p: Pack) -> PluginWanted { p.plugin!.places.contains(.oracle) ? PluginWanted(id: p.id, place: .oracle) : PluginWanted(id: p.id, place: p.plugin!.places.contains(.tile) ? .tile : .page, size: p.plugin!.places.contains(.tile) ? .round : nil) }
  /// One question for all of them. isOpen: whether that menu is still there when the answer comes
  func asks(lines all: [Pack], of chat: ChatID, isOpen: () -> Bool) async {
    (lines, opened) = ([:], [:])
    guard !all.isEmpty, let l = await menu(all.map(Self.round), chat), isOpen() else { return }
    withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.12)) { lines = Dictionary(l.views.map { ($0.id, $0.seen) }) { a, _ in a } }
  }
  func opens(_ id: String, isOwn: Bool, of chat: ChatID) async {
    let has = all.first { $0.id == id }?.places ?? [], w = isOwn ? PluginWanted(id: id, place: .oracle, open: true) : PluginWanted(id: id, place: has.contains(.tile) ? .tile : .page, size: has.contains(.tile) ? .small : nil)
    if let v = await menu([w], chat)?.views.first { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.15)) { opened[id] = v.seen } }
  }
  private func menu(_ wants: [PluginWanted], _ chat: ChatID) async -> PluginLooked? {
    var q = PluginAsk(looking: wants, sum: sum, lang: Prefs.shared.lang.rawValue)
    q.of = chat
    return await ask(q).flatMap(PluginLooked.read)
  }
  /// a press in it; and what stands at its line changes with that
  func press(_ id: String, of chat: ChatID, isOwn: Bool, _ press: String, _ value: String, _ desk: Desk) async {
    guard isOwn else { let has = all.first { $0.id == id }?.places ?? []; await send(Key(id: id, place: has.contains(.tile) ? .tile : .page, size: has.contains(.tile) ? .small : nil), press, value, desk); opened[id] = views[Key(id: id, place: has.contains(.tile) ? .tile : .page, size: has.contains(.tile) ? .small : nil)]?.seen ?? opened[id]; return }
    guard pressed.insert(id).inserted else { return }
    defer { pressed.remove(id) }
    var q = PluginAsk(do: "press", id: id, place: .oracle, press: press, value: value, lang: Prefs.shared.lang.rawValue)
    q.of = chat
    presses += 1
    guard let r = await took(ask(q), id, desk) else { return }
    if let s = r.seen { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.15)) { opened[id] = s } }
    if let b = r.bells, b != bells { rings(b) }
    if let v = await menu([PluginWanted(id: id, place: .oracle)], chat)?.views.first { lines[id] = v.seen }
  }
  private func rings(_ new: [PluginBell]) { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.25)) { bells = new } }
  /// the person has looked at it
  func heard(_ soul: String) {
    rings(bells.filter { !($0.soul == soul && $0.remind.isDue) })
    presses += 1
    var q = PluginAsk(do: "heard")
    q.of = soul
    Task { [q] in _ = await ask(q) }
  }

  /// "Try again"
  func again(_ k: Key) { Task { await read(k, again: true) } }
  /// A button of ours: a second press while the first is on its way is none
  func press(_ k: Key, _ press: String, _ value: String, _ desk: Desk) {
    guard pressed.insert(k.id).inserted else { return }
    presses += 1
    Task { await send(k, press, value, desk) { pressed.remove(k.id) } }
  }
  /// What a face of its own says, from a hand of the person's: each word gets there, in its order
  func says(_ k: Key, _ press: String, _ value: String, _ desk: Desk) {
    presses += 1
    saying[k.id] = Task { [before = saying[k.id]] in await before?.value; await send(k, press, value, desk) }
  }
  /// The notes it wrote stand at the foot of the page, word for word, with a way back
  private func send(_ k: Key, _ press: String, _ value: String, _ desk: Desk, then: () -> Void = {}) async {
    var q = PluginAsk(do: "press", id: k.id, place: k.place, press: press, value: value, lang: Prefs.shared.lang.rawValue)
    q.size = k.size
    let d = await ask(q)
    then()
    if let s = took(d, k.id, desk)?.seen { views[k] = View(seen: s, sum: s.sum) }
  }
  /// what became of a press, told where it has to be
  private func took(_ d: Data?, _ id: String, _ desk: Desk) -> PluginPressed? {
    func tell(_ what: String, _ undo: (() -> Void)? = nil) { desk.told = Desk.Told(face: Desk.face(ofPlugin: id), who: desk.pack(id)?.name ?? id, what: what, undo: undo) }
    guard let r = d.flatMap({ try? JSONDecoder().decode(PluginPressed.self, from: $0) }) else { tell(L("กดไม่ติด Oracle One ไม่ตอบ ลองอีกครั้ง", "did not get the press: Oracle One does not answer. Try again")); return nil }
    // (a button that seems to do nothing is worse than a no)
    if r.written.isEmpty, r.notDone.contains(where: { $0["wish"] == .string("remind") }) { tell(L("ยังไม่ได้ตั้งเตือน: คุณไม่ได้อนุญาตให้เตือน", "set no reminder: you do not allow it to")); return r }
    if r.written.isEmpty, !r.notDone.isEmpty { tell(L("ยังไม่ได้จด: คุณไม่ได้อนุญาตให้จด หรือจดครบ 10 ครั้งในชั่วโมงนี้แล้ว", "wrote nothing down: you do not allow it to, or it has written 10 notes this hour")); return r }
    guard !r.written.isEmpty else { return r }
    let files = desk.files, words = r.written.map { "“\($0.text.split(whereSeparator: \.isNewline).joined(separator: " "))”" }.joined(separator: ", ")
    // (on a device they would come with the next news from the Mac, and an Undo before that would find nothing)
    files.note(r.written, told: true)
    tell(L("จด \(words)", "wrote down \(words)")) { for n in r.written { files.note(n.id) { if $0.state == .open { $0.state = .dropped } } } }
    return r
  }
  /// The card about one, drawn by Oracle One, out of the place that was pressed (at: on the screen of the Mac, from its top left corner). A device says that it is on the Mac
  func open(_ id: String, at: [Double]?) {
    #if os(macOS)
    Task { if let d = await ask(PluginAsk(card: id, at: at)), let c = try? JSONDecoder().decode(PluginCard.self, from: d), c.up { card = id } }
    #else
    elsewhere = id
    #endif
  }
  /// let one rest: that takes away and gives nothing, so a device may, too
  func rest(_ id: String) { Task { _ = await ask(PluginAsk(do: "off", id: id)); await look() } }
}

extension View {
  /// what an app shows in a place, for as long as somebody can see it there
  func shelved(_ shelf: PluginShelf, _ id: String, _ place: PluginPlace, _ size: PackSize? = nil) -> some View { modifier(Shelved(shelf: shelf, k: PluginShelf.Key(id: id, place: place, size: size))) }
}
private struct Shelved: ViewModifier {
  let shelf: PluginShelf, k: PluginShelf.Key
  @State private var on: PluginShelf.Key?
  func body(content: Content) -> some View {
    content.onScrollVisibilityChange(threshold: 0.02) { set($0 ? k : nil) }.onChange(of: k) { if on != nil { set(k) } }.onDisappear { set(nil) }
  }
  private func set(_ new: PluginShelf.Key?) { guard new != on else { return }; if let on { shelf.want(on, false) }; if let new { shelf.want(new, true) }; on = new }
}

extension Desk {
  /// While the page is seen. On the Mac it is one small question to this very computer every two seconds; a device waits until its line says that something is new, and looks once a minute
  func followShelf() async {
    while !Task.isCancelled {
      if isSeen { await shelf.look(); if let id = shelf.go { shelf.go = nil; if Solo.isOn { if id == askedApp { askedApp = nil; (corner.homePart, corner.homeApp) = (HomePage.Part.apps.rawValue, id); corner.isHome = true } } else if let p = pack(id)?.page, p != page { show(p) } } }
      #if os(macOS)
      let pause = shelf.card == nil ? 2.0 : 0.25
      #else
      // (the Mac's app may have only just gone for a moment)
      let pause = shelf.isAlone ? 15.0 : ProcessInfo.processInfo.isLowPowerModeEnabled ? 300 : 60
      #endif
      try? await Task.sleep(for: .seconds(pause))
    }
  }
  /// an oracle that a part names: whose it is only the host knows, how it looks this page
  func agent(_ id: String, in s: PluginSeen?) -> PartsAgent? {
    s?.who.first { $0.id == id }.map { w in reach.board.body(w.chat).map { PartsAgent(name: names[$0.id] ?? w.name, computer: at($0), face: face($0)) } ?? PartsAgent(name: w.name, computer: w.computer, face: Face(emoji: String(w.name.prefix(2)), color: OracleStore.colour(w.name))) }
  }
  /// a press on something that an app shows
  func does(_ d: PartsDeed, _ k: PluginShelf.Key) {
    switch d {
    case .press(let p, let v): shelf.press(k, p, v, self)
    case .open(let a): if let w = shelf.view(k.id, k.place, k.size)?.who.first(where: { $0.id == a }), let s = reach.board.body(w.chat) { look(s) }
    }
  }
  /// an oracle by its id: whoever made one, or fed it. nil: nobody we know
  func soul(_ id: String?) -> (name: String, face: Face)? { id.flatMap { id in reach.board.souls.first { $0.id == id } }.map { ($0.name, $0.face(reach.board)) } }
}
