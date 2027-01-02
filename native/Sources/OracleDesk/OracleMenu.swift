import OracleCore
import OracleKit
import SwiftUI

// The menu of one oracle, wherever it stands (Holding.swift). Held, by a finger or a mouse, its satellites come out round it (Satellites.swift). A right click, or the last of the
// satellites, brings the whole of it as a list: a small card at that spot says whose it is, where else it is, what one can do with it, and which apps belong to it (MenuApps.swift).
// Here is what stands in it and what a press does; how the list looks is in OracleMenuView.swift.

/// one line of it. Every line is about the one place that the menu is about
struct MenuRow: Identifiable, Equatable {
  enum What: Equatable { case chat, shot, beside, rest, wake, screen, canvas, task, sprout, share, pin(Bool), unoften, side, one, token, app(String), more, add }
  let what: What, name: String, symbol: String
  /// at the right; asks: in orange, somebody has to come
  var value: String? = nil, asks = false
  var id: String {
    switch what { case .chat: "chat"; case .shot: "shot"; case .beside: "beside"; case .rest: "rest"; case .wake: "wake"; case .screen: "screen"; case .canvas: "canvas"; case .task: "task"; case .sprout: "sprout"; case .share: "share"; case .one: "one"; case .token: "token"; case .pin: "pin"; case .unoften: "unoften"; case .side: "side"; case .app(let id): "app:" + id; case .more: "more"; case .add: "add" }
  }
}

@MainActor @Observable final class OracleMenu {
  /// where the oracle stands that was pressed: a face among those at work or at a side, a tile or a row, the head of its card
  enum From { case face, row, card }
  enum Look { case ring, list }
  struct Open: Identifiable, Equatable {
    let id = UUID()
    /// whose it is, and which of its places it is about
    let session: Session, spots: [Spot], from: From
    /// what was pressed, and where on it, in the window
    let box: CGRect, at: CGPoint
    /// a finger holds it, and not a mouse
    let isFinger: Bool
    /// it was held, and may be taken to a side of the window: the menu leaves room for that (TwoZones.swift)
    let isHeld: Bool
    /// ours, as they were when it opened: nothing moves in it while one reads
    let rows: [MenuRow]
    /// round the face, or as a list
    var look = Look.list
    let since = Date.now
    static func == (a: Open, b: Open) -> Bool { a.id == b.id }
  }
  private(set) var open: Open? { didSet { isOpen = open != nil } }
  /// for whoever has to stand still meanwhile, and is not to be drawn anew for it
  @ObservationIgnored private(set) var isOpen = false
  /// the line, the place or the word under the pointer, the finger, or the keys
  var over: String?
  /// the finger is up again, or it was a click: it stays until something is chosen
  private(set) var stays = false
  private var hasMoved = false
  /// what came up right under the finger: that means nothing, until it has been somewhere else
  @ObservationIgnored private var came: String?
  /// all of its apps, not only the first four; and the one that is open in the card
  var isLong = false
  private(set) var app: String?
  /// something is being written in it: the keys are the field's
  var types = false
  /// where the lines stand in the window, for a finger that is down already; and the circle of the satellites
  @ObservationIgnored let spots = ThumbSpots()
  var ring: MoonRing? { didSet { if let ring, let open, !hasMoved { came = ring.under(open.at) } } }

  /// so long it takes to come up: nothing is pressed meanwhile
  static let comes = 0.16
  static let mostPlaces = 4, mostApps = 4

  // ── taken by its head, and put somewhere else ──
  private(set) var drift = CGSize.zero
  /// where it came up, and in how large a window
  @ObservationIgnored var lies = CGRect.zero
  @ObservationIgnored var room = CGSize.zero
  @ObservationIgnored private var grip: (from: CGPoint, drift: CGSize)?
  /// so far from where this finger came down. It stays in the window with its whole width, and with its head
  func slides(_ from: CGPoint, _ d: CGSize) {
    if grip?.from != from { grip = (from, drift) }
    guard let g = grip else { return }
    func within(_ v: CGFloat, _ a: CGFloat, _ b: CGFloat) -> CGFloat { min(max(v, a), max(a, b)) }
    drift = CGSize(width: within(g.drift.width + d.width, 8 - lies.minX, room.width - 8 - lies.maxX), height: within(g.drift.height + d.height, 8 - lies.minY, room.height - 76 - lies.minY))
  }

  func begin(_ o: Open) { spots.at = [:]; ring = nil; (drift, grip) = (.zero, nil); (over, stays, hasMoved, came, isLong, app, types) = (nil, false, false, nil, false, nil, false); open = o }
  func close() { guard open != nil else { return }; withAnimation(Motion.isLess ? .easeOut(duration: 0.12) : .easeIn(duration: 0.1)) { open = nil }; (over, app) = (nil, nil) }
  /// (a finger trembles: it goes somewhere only when it has gone some way)
  func drag(_ p: CGPoint) {
    guard open != nil, !stays, app == nil else { return }
    let f = open?.at ?? p, now = under(p)
    if !hasMoved, hypot(p.x - f.x, p.y - f.y) < 16 { return }
    hasMoved = true
    if now != came { came = nil }
    hover(came == nil ? now : nil)
  }
  /// what it was let go over. nil: nowhere, and it stays
  func lift() -> String? {
    guard open != nil, !stays else { return nil }
    stays = true
    return hasMoved && isUp ? over : nil
  }
  var isUp: Bool { open.map { -$0.since.timeIntervalSinceNow > Self.comes } ?? false }
  func hover(_ id: String?) { if over != id { over = id } }
  /// what a finger means that is there. (Of a satellite the direction is enough)
  func under(_ p: CGPoint) -> String? { open?.look == .ring ? ring?.under(p) : spots.under(p) }
  /// as far as it goes: beyond that a finger takes the face along (TwoZones.swift). nil: not all of it is there yet
  var bounds: CGRect? {
    guard isUp else { return nil }
    if let o = ring { return CGRect(x: o.c.x - o.reach, y: o.c.y - o.reach, width: o.reach * 2, height: o.reach * 2) }
    let all = Array(spots.at.values)
    return all.isEmpty ? nil : all.dropFirst().reduce(all[0]) { $0.union($1) }
  }
  /// an app in the same card; nil: back to the lines, and the one it came from is chosen
  func show(_ id: String?) { let was = app; withAnimation(Motion.isLess ? .easeOut(duration: 0.12) : .easeOut(duration: 0.2)) { app = id }; types = false; over = id == nil ? was.map { "app:" + $0 } : nil }
}

extension Desk {
  // ── it opens ──
  /// look: a hold brings the satellites. (The head of a card has its list, as the button in it)
  func openMenu(_ s: Session, from: OracleMenu.From, box: CGRect, at p: CGPoint, isFinger: Bool? = nil, look: OracleMenu.Look = .list) {
    menu.begin(OracleMenu.Open(session: s, spots: spots(of: s), from: from, box: box, at: p, isFinger: isFinger ?? Hand.hasTouch, isHeld: taking.held != nil, rows: menuRows(s, from), look: from == .card ? .list : look))
    if menu.open?.look == .list { asksLines(menu.open!) }
  }
  /// from the satellites to all there is, at the same spot
  func listsMenu() {
    guard let o = menu.open, o.look == .ring else { return }
    menu.begin(OracleMenu.Open(session: o.session, spots: o.spots, from: o.from, box: o.box, at: o.at, isFinger: o.isFinger, isHeld: false, rows: o.rows))
    _ = menu.lift()
    asksLines(menu.open!)
  }
  /// (from the card at the side one is in its chat already, and what stood in its head is here)
  private func menuRows(_ s: Session, _ from: OracleMenu.From) -> [MenuRow] {
    let slate = canvas(of: s), pinned = isPinned(s)
    var all: [MenuRow] = from == .card ? [] : [MenuRow(what: .chat, name: L("แชท", "Chat"), symbol: "bubble.left")]
    #if os(iOS)
    // (what one has just taken a picture of is mostly what one wants to say something about)
    all.append(MenuRow(what: .shot, name: L("ส่งแคปล่าสุด", "Send the last shot"), symbol: "camera.viewfinder"))
    #endif
    // (somebody else is open, and there is room for two)
    if !Solo.isOn, from != .card, fitsTwo, !opened.isEmpty, looked(s) == nil { all.append(MenuRow(what: .beside, name: L("เปิดคู่กัน", "Open beside"), symbol: "rectangle.split.2x1")) }
    // (near the finger: one after the other is let sleep from here. Of somebody in several places it says which one)
    let places = spots(of: s), at = places.count > 1 ? places.first { $0.id == s.id }.map { called($0, among: places) } : nil
    if s.isAsleep { all.insert(MenuRow(what: .wake, name: Resting.wake, symbol: Resting.sun), at: 0) } else if canSleep(s) { all.append(MenuRow(what: .rest, name: Resting.sleep, symbol: Resting.moon, value: at)) }
    if !s.isAsleep { all.append(MenuRow(what: .screen, name: L("หน้าจอ", "Screen"), symbol: "terminal")) }
    if let slate { let n = slatesForMe(of: slate); all.append(MenuRow(what: .canvas, name: Level.canvas.words, symbol: Level.canvas.symbol, value: n > 0 ? "\(n)" : nil, asks: n > 0)) }
    all.append(MenuRow(what: .task, name: L("ให้งานมัน", "Give it a task"), symbol: Level.tasks.symbol))
    if canSprout(s) { all.append(MenuRow(what: .sprout, name: L("worktree ใหม่…", "New worktree…"), symbol: "arrow.triangle.branch")) }
    if canShare(s) { let f = shared(s)?.friend; all.append(MenuRow(what: .share, name: f.map { L(around("แชร์กับ", $0, "อยู่"), "Shared with \($0)") } ?? L("แชร์ให้เพื่อน…", "Share with a friend…"), symbol: f == nil ? "person.badge.plus" : "eye")) }
    all.append(MenuRow(what: .pin(!pinned), name: pinned ? L("เลิกปัก", "Unpin") : L("ปักหมุด", "Pin"), symbol: pinned ? "pin.slash" : "pin"))
    // (in the short menu of a tile it would push the first line away from the pointer: there the card has it)
    if from == .face || from == .card, !s.isAsleep, s.agent == "claude" { all.append(MenuRow(what: .token, name: L("Token และเริ่มใหม่…", "Token and restart…"), symbol: "arrow.triangle.2.circlepath")) }
    if from == .face, Sister.one.canOpen { all.append(MenuRow(what: .one, name: L("เปิดใน Oracle One", "Open in Oracle One"), symbol: "arrow.up.right")) }
    if from != .card, !pinned, isOften(s) { all.append(MenuRow(what: .unoften, name: L("เอาออกจากที่คุยบ่อย", "Not one I talk to a lot"), symbol: "rectangle.portrait.and.arrow.right")) }
    if from == .card, hasSides { all.append(MenuRow(what: .side, name: L("ย้ายไปอีกฝั่ง", "To the other side"), symbol: looked(s)?.edge == .left ? "sidebar.right" : "sidebar.left")) }
    return all
  }
  /// a place in few words: its worktree, else its computer. (Its own folder there twice: what it is about)
  func called(_ p: Spot, among all: [Spot]) -> String { p.isJob || all.count(where: { !$0.isJob && $0.at == p.at }) > 1 ? p.what : p.at }
  /// "Solis", or "Solis on attic" where it is in several places
  func addressed(_ o: OracleMenu.Open) -> String {
    let name = names[o.session.id] ?? o.session.soul
    guard o.spots.count > 1, let p = o.spots.first(where: { $0.id == o.session.id }) else { return name }
    return L("\(name) บน \(called(p, among: o.spots))", "\(name) on \(called(p, among: o.spots))")
  }

  // ── a press ──
  /// by the id of a line, of a place ("spot:…"), or "tell"
  func chooses(_ id: String) {
    guard let o = menu.open, menu.isUp else { return }
    if let p = o.spots.first(where: { "spot:" + $0.id == id }) { menu.close(); seek = nil; return reads(p.session) }
    if id == "tell" { menu.close(); seek = nil; return callAll(o.session) }
    if id == "places" { menu.close(); return seeks(names[o.session.id] ?? o.session.soul) }
    if id == "list" { return listsMenu() }
    // (an app out of the ring opens in the card that the list would be, and the way back leads to the list)
    if id.hasPrefix("app:"), o.look == .ring { listsMenu(); return menu.show(String(id.dropFirst(4))) }
    if id == "one" { menu.close(); seek = nil; return Sister.one.open(o.session.chat) }
    guard let r = (o.rows + menuApps(o)).first(where: { $0.id == id }) else { return }
    if case .app(let app) = r.what { return menu.show(app) }
    if r.what == .more { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { menu.isLong = true }; menu.hover(nil); return }
    menu.close()
    seek = nil
    switch r.what {
    case .chat: reads(o.session)
    case .beside: beside(o.session)
    case .rest: letSleep(o.session)
    case .wake: wake(o.session)
    case .screen: reads(o.session); looked(o.session)?.isScreen = true
    case .canvas: reads(o.session); looked(o.session)?.isCanvas = true
    case .task: horn = nil; pad.gives = o.session; pad.hasIdea = true
    case .sprout: sprouts(o.session)
    case .share: invites(o.session)
    case .pin(let on): withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { pin(o.session, on) }
    case .unoften: withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { let k = soul(o.session); for p in oftens where soul(p.session) == k { files.forgetsTalks(p.session.spot) } }
    case .side: if let w = looked(o.session) { shift(w) }
    case .one: Sister.one.open(o.session.chat)
    case .shot:
      reads(o.session)
      #if os(iOS)
      looked(o.session)?.takesLastShot(reach)
      #endif
    case .token: reads(o.session); if let w = looked(o.session) { w.wantsToken = true; w.scroller.jump() }
    case .add: asksForApp(o)
    case .app, .more: break
    }
  }
  private func reads(_ s: Session) { read(s); looked(s)?.toChat() }
  /// the canvas of whoever this is, when something lies there
  func canvas(of s: Session) -> String? { folder(of: s).flatMap { files.slateHeads[$0] == nil ? nil : $0 } }
  private func slatesForMe(of: String) -> Int { files.slateHeads[of]?.asks == true ? max(1, rows(of: of).count(where: \.waits)) : 0 }
  /// a card at a side of a window that has room for both sides
  private var hasSides: Bool { corner.isBeside && !Solo.isOn }

  // ── keys ──
  enum MenuKey: Equatable { case up, down, left, right, take, escape, letter(Character) }
  /// true: it was one of the menu's
  func menuKey(_ k: MenuKey) -> Bool {
    guard let o = menu.open else { return false }
    if menu.app != nil { if k == .escape || k == .left { menu.show(nil) }; return true }
    if o.look == .ring, let ring = menu.ring { ringKey(k, o, ring); return true }
    let rows = o.rows + menuApps(o), ids = rows.map(\.id), places = o.spots.count > 1 ? placeIDs(o) : []
    switch k {
    case .escape: menu.close()
    case .up, .down:
      let at = menu.over.flatMap { ids.firstIndex(of: $0) }
      menu.hover(ids[at.map { min(ids.count - 1, max(0, $0 + (k == .down ? 1 : -1))) } ?? (k == .down ? 0 : ids.count - 1)])
    // (along the places; on an app the one at the right opens it)
    case .left, .right:
      if k == .right, let id = menu.over, id.hasPrefix("app:") { chooses(id); break }
      guard !places.isEmpty else { break }
      let at = menu.over.flatMap { places.firstIndex(of: $0) }
      menu.hover(places[at.map { min(places.count - 1, max(0, $0 + (k == .right ? 1 : -1))) } ?? places.firstIndex(of: "spot:" + o.session.id) ?? 0])
    // (nothing is chosen at first, and then it is what a click on the oracle would do, never whatever happens to stand on top)
    case .take: chooses(menu.over ?? (ids.contains("chat") ? "chat" : ids[0]))
    case .letter(let c):
      let want = Letters(String(c)), at = menu.over.flatMap { ids.firstIndex(of: $0) } ?? -1
      if let n = (1...rows.count).map({ (at + $0 + rows.count) % rows.count }).first(where: { Letters(rows[$0].name).fits(want)?.how == 0 }) { menu.hover(ids[n]) }
    }
    return true
  }
  /// round the face an arrow goes to the one in its direction
  private func ringKey(_ k: MenuKey, _ o: OracleMenu.Open, _ ring: MoonRing) {
    func go(_ x: CGFloat, _ y: CGFloat) { if let id = ring.next(menu.over, x, y) { menu.hover(id) } }
    switch k {
    case .escape: menu.close()
    case .up: go(0, -1)
    case .down: go(0, 1)
    case .left: go(-1, 0)
    case .right: go(1, 0)
    case .take: chooses(menu.over ?? "chat")
    case .letter(let c):
      let all = satellites(o), own = all.deeds + all.places, ids = ring.moons.map(\.id), want = Letters(String(c)), at = menu.over.flatMap { ids.firstIndex(of: $0) } ?? -1
      if let id = (1...ids.count).map({ ids[(at + $0 + ids.count) % ids.count] }).first(where: { id in own.first { $0.id == id }.map { Letters($0.name).fits(want)?.how == 0 } ?? false }) { menu.hover(id) }
    }
  }
  /// the chips that stand there: up to four, and the way to the others
  func placeIDs(_ o: OracleMenu.Open) -> [String] { o.spots.count > OracleMenu.mostPlaces ? o.spots.prefix(OracleMenu.mostPlaces).map { "spot:" + $0.id } + ["places"] : o.spots.map { "spot:" + $0.id } }
}
