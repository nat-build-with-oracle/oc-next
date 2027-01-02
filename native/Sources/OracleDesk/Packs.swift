import OracleCore
import OracleKit
import SwiftUI

// Everything one can open or place on this page is an app in the eye of the person: our own five pages and what plugins bring stand in one list, with the same icon. (In the code a Pack:
// "app" is this program itself.) Which of them are on is known to the Mac; in which order they stand, and how large, to this device alone.

/// what stands under the head of the page: one of our five, all apps, or the page that an app brings
enum Page: Hashable {
  case level(Level), apps, pack(String)
  /// "teams", "apps", "bills": for `desk level`, a check, and what is remembered. No plugin has an id of ours (Plugin.taken)
  var id: String { switch self { case .level(let l): l.rawValue; case .apps: "apps"; case .pack(let id): id } }
  init?(_ id: String) { if id.isEmpty { return nil }; self = Level(rawValue: id).map(Page.level) ?? (id == "apps" ? .apps : .pack(id)) }
  /// the list of the computers, grouped in one of its four ways
  var isList: Bool { if case .level(let l) = self { l.isList } else { false } }
}

struct Pack: Identifiable {
  enum Kind { case own(Level), plugin(PluginShown) }
  let id: String, kind: Kind, name: String, about: String, symbol: String, colour: PackColour
  /// the number on its icon: of Tasks and Canvas what waits for an answer, of a plugin what it said
  var badge = 0
  /// something lies there that one has not seen yet: a blue dot, where there is no number
  var isNew = false
  /// it has something to show among the tiles, and in these sizes
  var hasTile = false, sizes = PackSize.allCases
  /// it is not on the shelf of this device: one of our pages has its place in the bar, an app its tile and its icon in Apps
  var isPlaced = true
  var plugin: PluginShown? { if case .plugin(let p) = kind { p } else { nil } }
  /// one of our own: a way to group the list, Tasks or Canvas
  var level: Level? { if case .own(let l) = kind { l } else { nil } }
  var isList: Bool { level?.isList ?? false }
  /// what a plugin brings, Rooms, Voice and Leaderboard: it stands in the bar, or in the Dock, only when the person keeps it there
  var isApp: Bool { plugin != nil || level?.isApp == true }
  /// what a press on its icon opens; nil: it has no page, and the press brings its card
  var page: Page? { switch kind { case .own(let l): .level(l); case .plugin(let p): p.state == .on && p.places.contains(.page) ? .pack(p.id) : nil } }

  /// its name for somebody who hears the page, with what stands on its icon
  @MainActor var heard: String { Self.heard(name, badge, isNew) }
  @MainActor static func heard(_ name: String, _ n: Int, _ isNew: Bool) -> String { n > 0 ? L("\(name) รอคุณ \(n)", "\(name), \(n) waiting for you") : isNew ? L("\(name) มีของใหม่", "\(name), something new") : name }
  /// it waits for the person: a first yes, or a newer version
  var waits: Bool { plugin.map { $0.state == .waits || $0.next != nil } ?? false }
  /// it stands under the icons, in grey, with a button
  var isOnShelf: Bool { !isPlaced || plugin.map { $0.state == .off } ?? false }

  @MainActor init(_ l: Level) { (id, kind, name, about, symbol, colour) = (l.rawValue, .own(l), l.words, l.about, l.symbol, l.colour) }
  @MainActor init(_ p: PluginShown) {
    let lang = Prefs.shared.lang.rawValue
    (id, kind, name, about, symbol, colour, badge, hasTile) = (p.id, .plugin(p), p.name.said(lang), p.about?.said(lang) ?? "", p.icon, p.colour, p.badge ?? 0, p.state == .on && p.places.contains(.tile))
  }
}
extension Level {
  var colour: PackColour { switch self { case .computers: .blue; case .teams: .purple; case .sessions: .teal; case .works: .copper; case .tasks: .green; case .canvas: .pink; case .rooms: .gold; case .voice: .slate; case .ranks: .red } }
  @MainActor var about: String {
    switch self {
    case .computers: L("ทุกเครื่องของคุณ", "All your computers")
    case .teams: L("ทีมในแต่ละเครื่อง", "The teams on each computer")
    case .sessions: L("ทุก session ทีเดียว", "Every session at once")
    case .works: L("แยกตามงาน ข้ามทุกเครื่อง", "By what one works on, across all computers")
    case .tasks: L("สิ่งที่ต้องทำ และ issue ที่เปิดอยู่", "What there is to do, and the open issues")
    case .canvas: L("สิ่งที่ oracle วางให้คุณดู", "What the oracles lay out for you to see")
    case .rooms: L("ใครนั่งด้วยกัน เห็นทุกแชทพร้อมกัน", "Who sits together, all their chats at once")
    case .voice: L("ลูกแก้วที่ขยับตามเสียงของคุณ", "An orb that moves with your voice")
    case .ranks: L("ใครทำงานมากสุดในแต่ละวัน", "Who works most, day by day")
    }
  }
}

/// How the person has put them, on this device alone. (The next wave gives each a place on the screen: it is one more field here, and what stands here stays)
struct PackPlaces: Codable, Equatable {
  /// ids, in the order of the bar, of the tiles and of Apps. Whoever is not in it yet stands at the end
  var order: [String] = []
  /// Put away, or put back, by a press. Not named: a free one that came with the app waits on the shelf, but not one for the menus of the oracles; and no other one does
  var placed: [String: Bool] = [:]
  /// the size of a tile, where the person chose one
  var sizes: [String: PackSize] = [:]
  /// those on the first page stand round in the line of their title
  var isFolded = false
  /// Whose tile the person has put on the first page. Nothing ever stands there by itself. (nil: what an older one wrote. It put some there without being asked, and they are not in here)
  var first: [String]?
  /// Those that stand round beside "New session", in the order in which they came: three at most, for a fourth would push the number away
  var beside: [String]?
  static let mostBeside = 3
  /// the one app that the person keeps in the bar
  var kept: String?
  /// those that the person keeps in the Dock, in the order in which they came (DockApps.swift)
  var docked: [String]?
  /// the sentence in Apps that says what an app is was read, and put away
  var isTold: Bool?
  /// Apps round a face that is held: the weight that the person gave, 0 for not there. Who is not named stands where its plugin.json says, when it came with the app, and else not at all
  var ring: [String: Int]?

  func size(_ p: Pack) -> PackSize { sizes[p.id] ?? p.plugin?.size ?? .wide }
  /// Nothing changes its place by itself: what is new goes to the end
  func sorted(_ all: [Pack]) -> [Pack] {
    let at = Dictionary(order.enumerated().map { ($1, $0) }) { a, _ in a }
    return all.enumerated().sorted { (at[$0.element.id] ?? order.count + $0.offset) < (at[$1.element.id] ?? order.count + $1.offset) }.map(\.element)
  }
}

/// The bar: the list, Tasks, Canvas and the nine dots, and one app at most that the person keeps there. With a hundred apps it is as long as with none
struct PackBar {
  /// The list is one page and has one sign: the way it is grouped now, and all the ways it can be
  let list: Pack?, ways: [Pack]
  /// what stands behind it, before the dots
  let others: [Pack]
  /// the number at the dots, the same as in the head of Apps: how many wait for a yes, and nothing else (a canvas that asks has its number at its own sign)
  let asks: Int
  init(_ all: [Pack], by level: Level, kept: String?) {
    let there = all.filter { $0.isPlaced && $0.page != nil }
    (list, ways) = (all.first { $0.level == level }, there.filter(\.isList))
    others = there.filter { !$0.isApp && !$0.isList } + there.filter { $0.isApp && $0.id == kept }
    asks = all.count(where: \.waits)
  }
  /// which sign is lit while a page is open. nil: the nine dots, the way to every page that has no sign of its own
  func lit(_ page: Page) -> String? { page.isList ? list?.id : others.first { $0.page == page }?.id }
}

/// Where the tiles stand: cells of one size, on the first page in one row until somebody makes a tile tall. What has no cell there stands round in the line of the title
struct TileGrid: Equatable {
  struct Cell: Equatable, Identifiable { var id: String, size: PackSize, column: Int, row: Int; var width: Int { size == .wide ? 2 : 1 }; var height: Int { size == .tall ? 2 : 1 } }
  private(set) var cells: [Cell] = [], round: [String] = [], rows = 0
  /// tiles: in their order. isPicked: the person chose this size. What only its plugin calls tall is a small one while there is one row. isWhole: as many rows as they need
  init(_ tiles: [(id: String, size: PackSize, isPicked: Bool)], columns: Int, isFolded: Bool = false, isWhole: Bool = false) {
    guard !isFolded else { round = tiles.map(\.id); return }
    let most = isWhole ? 2 * tiles.count : tiles.contains { $0.size == .tall && $0.isPicked } ? 2 : 1
    var taken: Set<[Int]> = []
    for t in tiles {
      let size = t.size == .tall && most == 1 ? .small : t.size == .wide && columns < 2 ? .small : t.size
      guard size != .round else { round.append(t.id); continue }
      let cell = (0..<most).lazy.flatMap { r in (0..<columns).lazy.map { Cell(id: t.id, size: size, column: $0, row: r) } }.first { c in
        c.column + c.width <= columns && c.row + c.height <= most && Self.fields(c).allSatisfy { !taken.contains($0) }
      }
      if let cell { taken.formUnion(Self.fields(cell)); cells.append(cell) } else { round.append(t.id) }
    }
    rows = cells.map { $0.row + $0.height }.max() ?? 0
  }
  private static func fields(_ c: Cell) -> [[Int]] { (0..<c.width).flatMap { x in (0..<c.height).map { [c.column + x, c.row + $0] } } }
  /// as many as fit with 156 each, 12 between them
  static func columns(_ width: CGFloat) -> Int { max(1, Int((width + gap) / (least + gap))) }
  static let least: CGFloat = 156, gap: CGFloat = 12, high: CGFloat = 168
}

extension Desk {
  /// Everything there is, in the person's order: our own, and what plugins bring, on or not
  var packs: [Pack] {
    let all = Level.allCases.map(own) + shelf.all.map { s in var p = Pack(s); p.isPlaced = places.placed[p.id] ?? (!s.isFree || s.places.contains(.oracle)); return p }
    return places.sorted(all)
  }
  private func own(_ l: Level) -> Pack {
    var p = Pack(l)
    p.isPlaced = places.placed[p.id] ?? true
    switch l {
    case .tasks: p.badge = notesForMe
    case .rooms: p.badge = roomsForMe
    case .canvas:
      (p.badge, p.isNew, p.hasTile, p.sizes) = (slatesForMe, hasNewSlates, files.slateHeads.contains { !$0.key.isEmpty }, [.small, .wide, .round])
    default: break
    }
    return p
  }
  func pack(_ id: String) -> Pack? { packs.first { $0.id == id } }
  var bar: PackBar { PackBar(packs, by: level, kept: places.kept) }
  /// Which of our own pages is on the screen. nil: Apps or the page of an app is. (`level` is then the one one comes back to)
  var list: Level? { if case .level(let l) = page { l } else { nil } }
  /// put it on the shelf, or back from it. The list always stays, in one way at least
  func place(_ id: String, _ on: Bool) {
    if !on, Level(rawValue: id)?.isList == true, !packs.contains(where: { $0.isPlaced && $0.isList && $0.id != id }) { return }
    // (the light first: a tile that comes in the same moment would not see it later)
    if on, Level(rawValue: id) != nil || shelf.all.contains(where: { $0.id == id && $0.state == .on }) { shelf.light(id) }
    #if os(macOS)
    // (what stands on the screen of a Mac is drawn by Oracle One, which knows nothing of this page: put away here it is switched off, as by its own menu. In a check this app draws it, as a device does)
    if !on, !KittenWalk.isHere, shelf.all.contains(where: { $0.id == id && $0.state == .on && $0.places.contains(.screen) }) { return shelf.rest(id) }
    #endif
    places.placed[id] = on
    if !on { leaves(id) }
  }
  func size(_ id: String, _ s: PackSize) { places.sizes[id] = s }
  /// its tile on the first page, or off it, only ever by the person's own press. One goes there, and sees where it stands
  func putFirst(_ id: String, _ on: Bool) {
    if on { shelf.light(id) }
    places.first = (places.first ?? []).filter { $0 != id } + (on ? [id] : [])
    if on { show(.level(chosen)) }
  }
  /// Those beside "New session" that are on and have a tile to show
  var beside: [Pack] { let all = packs; return Array((places.beside ?? []).lazy.compactMap { id in all.first { $0.id == id && $0.isPlaced && $0.hasTile && $0.plugin?.state == .on } }.prefix(PackPlaces.mostBeside)) }
  /// Beside "New session", or away from there, only ever by the person's own press. A fourth one does not push out another
  func putBeside(_ id: String, _ on: Bool) {
    let rest = (places.beside ?? []).filter { $0 != id }
    guard !on || beside.filter({ $0.id != id }).count < PackPlaces.mostBeside else { return }
    places.beside = rest + (on ? [id] : [])
    if on, pack(id)?.isPlaced == false { places.placed[id] = true }
    if on { show(.level(chosen)) }
  }
  /// one app in the bar, before the dots. The next one takes its place
  func keepInBar(_ id: String, _ on: Bool) { if on { places.kept = id } else if places.kept == id { places.kept = nil } }
  /// For the button of the left thumb: the ways to group the list one after the other, Tasks, and round. (To the canvases one goes when something lies there)
  var nextPage: Page { let all = packs.filter { $0.isPlaced && !$0.isApp && $0.id != Level.canvas.rawValue }.compactMap(\.page); return all.isEmpty ? page : all[((all.firstIndex(of: page) ?? -1) + 1) % all.count] }
}
