import OracleCore
import OracleKit
import SwiftUI

// What apps show, as tiles (docs/design-lab.md, "The tiles"). All that are on live in Apps, under "Yours"; those that the person puts on the first page stand there, too, between those at work
// and the computers. Where each one stands says TileGrid, what there is PluginShelf, how one looks PartsTile.

struct PluginTiles: View {
  let desk: Desk
  /// from the first cell to the last: the page knows it. (Measured here, the round ones would make it as wide as they are)
  let width: CGFloat
  /// in Apps: every one that is on, each in a cell. Else the one row on the first page
  let isAll: Bool
  #if os(macOS)
  static let round: CGFloat = 36
  #else
  static let round: CGFloat = 44
  #endif
  static func side(_ narrow: Bool) -> CGFloat { narrow ? 8 : 24 }
  /// what a page of this width has between its edges, for the tiles and for the page of an app
  static func inside(_ width: CGFloat) -> CGFloat { max(0, min(1100, width) - 2 * side(width < 600)) }
  @Environment(\.isNarrow) private var narrow
  @Environment(\.dynamicTypeSize) private var reader
  init(desk: Desk, width: CGFloat, isAll: Bool = false) { (self.desk, self.width, self.isAll) = (desk, Self.inside(width), isAll) }
  /// In Apps a canvas that asks which one stands before all others. On the first page one that waits for the yes keeps its place, and one that stopped so often that it was switched off
  private var tiles: [Pack] {
    let all = desk.packs.filter(\.isPlaced)
    if isAll { let on = all.filter(\.hasTile), asks = { (p: Pack) in p.plugin == nil && p.badge > 0 }; return on.filter(asks) + on.filter { !asks($0) } }
    let first = desk.places.first ?? []
    return all.filter { p in first.contains(p.id) && (p.hasTile || p.plugin.map { $0.places.contains(.tile) && ($0.state == .waits || $0.state == .off && $0.stopped != nil) } ?? false) }
  }

  var body: some View {
    let all = tiles, places = desk.places, columns = TileGrid.columns(width), isFolded = !isAll && places.isFolded
    let grid = TileGrid(all.map { ($0.id, places.size($0), places.sizes[$0.id] != nil) }, columns: columns, isFolded: isFolded, isWhole: isAll), of = Dictionary(all.map { ($0.id, $0) }) { a, _ in a }
    if !all.isEmpty {
      // (the title stands where the one of At work does, and the round ones may be higher than it)
      let over = (Self.round - 22) / 2, side = Self.side(narrow), title = isAll ? L("ของคุณ", "Yours") : L("แอป", "Apps"), round = grid.round.compactMap { of[$0] }
      // (what stands beside the round ones: the title, on the first page the arrow, and what lies between them. In Apps those that have no room there get a line of their own)
      let fit = max(1, Int((width - (isAll ? 56 : 92) - Ruler.width(title, .crew.scaled(reader)) + 8) / (Self.round + 8))), hasLine = isAll && round.count > fit
      VStack(alignment: .leading, spacing: 14 - over) {
        HStack(spacing: 8) {
          Txt(title, .crew, T.text).lineLimit(1).fixedSize().accessibilityAddTraits(.isHeader)
          Spacer(minLength: 8)
          if !hasLine { rounds(round, fit) }
          if !isAll {
            Button { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { desk.places.isFolded.toggle() } } label: { Chevron(open: !isFolded).frame(minHeight: Self.round).contentShape(Rectangle()) }.buttonStyle(.plain).hand().padding(.leading, 4)
              .help(isFolded ? L("กางแอป", "Unfold the apps") : L("พับแอป", "Fold the apps")).accessibilityLabel(isFolded ? L("กางแอป", "Unfold the apps") : L("พับแอป", "Fold the apps"))
          }
        }.frame(height: Self.round).padding(.horizontal, 16)
        if hasLine { FlowRow(spacing: 8) { ForEach(round) { small($0) } }.padding(.horizontal, 16) }
        let one = (width + TileGrid.gap) / CGFloat(columns), high = TileGrid.high + TileGrid.gap
        ZStack(alignment: .topLeading) {
          Color.clear.frame(height: max(0, CGFloat(grid.rows) * high - TileGrid.gap))
          ForEach(grid.cells) { c in
            if let p = of[c.id] {
              let w = one * CGFloat(c.width) - TileGrid.gap
              Group { if p.plugin == nil { SlateTile(desk: desk, p: p, size: c.size, width: w) } else { PackTile(desk: desk, p: p, size: c.size) } }.frame(width: w, height: high * CGFloat(c.height) - TileGrid.gap).id("tile " + c.id).offset(x: one * CGFloat(c.column), y: high * CGFloat(c.row)).transition(.scale(scale: 0.94).combined(with: .opacity))
            }
          }
        }
      }.padding(.horizontal, side).padding(.top, 18 - over).padding(.bottom, isAll ? 0 : isFolded ? 22 - over - 14 + over : 22).overlay(alignment: .top) { if !isAll { Rectangle().fill(T.line).frame(height: 1).padding(.horizontal, side) } }
    }
  }
  /// As many as fit; the last place says how many more there are, and brings all of them
  @ViewBuilder private func rounds(_ all: [Pack], _ fit: Int) -> some View {
    let some = all.count > fit ? all.prefix(fit - 1) : all[...]
    ForEach(some) { small($0) }
    if some.count < all.count {
      Button { desk.show(.apps) } label: { Txt("+\(all.count - some.count)", .small.weight(.semibold), T.text).frame(width: Self.round, height: Self.round).background(T.ink(0.08), in: .circle).contentShape(Circle()) }
        .buttonStyle(.plain).hand().help(L("ดูแอปทั้งหมด", "All apps")).accessibilityLabel(L("อีก \(all.count - some.count) แอป", "\(all.count - some.count) more apps"))
    }
  }
  private func small(_ p: Pack) -> some View { Group { if p.plugin == nil { SlateTile(desk: desk, p: p, size: .round, width: Self.round) } else { PackRound(desk: desk, p: p) } }.transition(.scale(scale: 0.6).combined(with: .opacity)) }

  @MainActor static func state(_ desk: Desk, _ p: PluginShown, _ s: PluginSeen?) -> PartsTile.State {
    if p.state == .waits {
      let who = desk.soul(p.maker)
      #if os(macOS)
      return .waits(who?.face, who?.name, onMac: false)
      #else
      return .waits(who?.face, who?.name, onMac: true)
      #endif
    }
    if p.state != .on { return .off(p.stopped ?? .trap) }
    guard let s else { return .asking }
    return s.stopped.map(PartsTile.State.stopped) ?? s.parts.map(PartsTile.State.shows) ?? (p.fed == nil && p.tools > 0 && p.wants.isEmpty ? .unfed : .nothing)
  }
  static func isOld(_ p: PluginShown, _ now: Date) -> Bool { p.fresh.map { f in p.fed.map { now.timeIntervalSince1970 - Double($0.at) > Double(f) } ?? false } ?? false }
}

/// what one sees of an app at a moment
private struct Shown: Equatable { var plugin: PluginShown, seen: PluginSeen? }
extension PluginShelf {
  /// (another size of it is good enough until its own is there: nearly always it is the same)
  func anyView(_ id: String, _ size: PackSize) -> PluginSeen? { view(id, .tile, size) ?? PackSize.allCases.lazy.compactMap { self.view(id, .tile, $0) }.first }
}

/// One tile. While a face is on its way to it, it still shows what was there before: the new comes with the face
private struct PackTile: View {
  let desk: Desk, p: Pack, size: PackSize
  @State private var before: Shown?
  @State private var isNews = false
  @State private var owes = false
  @State private var spot = PressedAt()
  @State private var over = false
  /// what its feeder needs was copied a moment ago
  @State private var isCopied = false
  var body: some View {
    let plugin = p.plugin!, isAsked = plugin.state == .on, light = desk.shelf.lit == p.id, k = PluginShelf.Key(id: p.id, place: .tile, size: size), now = Shown(plugin: plugin, seen: desk.shelf.anyView(p.id, size)), comes = desk.shelf.brought?.id == p.id, s = comes ? before ?? now : now
    let state = PluginTiles.state(desk, s.plugin, s.seen), who = s.plugin.fed.flatMap { desk.soul($0.by) }, shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
    // (a minute that goes by makes it older; one that nobody feeds and that counts nothing needs no clock)
    Minutes(isOn: s.plugin.fed != nil || s.seen?.parts?.hasClock == true) { time in
      tile(PartsTile(id: p.id, name: p.name, icon: plugin.icon, size: size, state: state, fed: s.plugin.fed.map { PartsFed(face: who?.face, name: who?.name ?? p.name, at: Date(timeIntervalSince1970: Double($0.at)), say: $0.say) }, isNews: isNews, isOld: PluginTiles.isOld(s.plugin, time),
        look: T.parts, now: time, agent: { desk.agent($0, in: s.seen) }, again: { if plugin.state == .on { desk.shelf.again(k) } else { desk.shelf.open(p.id, at: spot.onScreen) } }, does: { desk.does($0, k) }), light)
    }
    // (a tile keeps its size, so its words cannot grow without an end: a word would be broken in the middle)
    .headText(desk.isPhone ? .xLarge : .accessibility5)
    .animation(owes ? .easeOut(duration: Flight.rolls) : nil, value: now.seen?.parts)
    .overlay { if over { shape.strokeBorder(T.ink(0.16), lineWidth: 1).allowsHitTesting(false) } }.onHover { over = $0 }
    // (no button: its own buttons and faces lie in it, and one who hears the page has to find them)
    .onTapGesture { desk.press(p, spot) }.hand().accessibilityAction { desk.press(p, spot) }
    .marks(spot).fliesFrom("tile " + p.id, desk).shelved(desk.shelf, p.id, .tile, isAsked ? size : nil, isOn: isAsked)
    .lifts(shape).contextMenu { PackMenu(desk: desk, id: p.id, at: spot.onScreen) }
    .onChange(of: now, initial: true) { if !comes { before = now }; if owes { owes = false } }
    .onChange(of: comes) { if !comes { arrived(now) } }
    .task(id: isNews) { if isNews { try? await Task.sleep(for: .seconds(Flight.says)); withAnimation(Self.fades) { isNews = false }; owes = false } }
  }
  private static var fades: Animation? { Motion.isLess ? nil : .easeOut(duration: Flight.fades) }
  private func tile(_ t: PartsTile, _ light: Bool) -> PartsTile {
    var t = t
    if light { t.lit = L("อยู่ตรงนี้แล้ว", "Here it is") }
    if p.id == PlanLine.id, p.plugin!.isOurs { t.feeder = PartsFeeder(words: PlanLine.who(Prefs.shared.lang.rawValue), button: isCopied ? L("คัดลอกแล้ว", "Copied") : L("คัดลอกบรรทัด", "Copy the line")) { Clip.copy(PlanLine.words); isCopied = true } }
    return t
  }
  private func arrived(_ now: Shown) {
    // (the host gives out a view every two seconds at most: the new one may come after the face)
    owes = !Motion.isLess && before?.seen?.parts == now.seen?.parts
    before = now
    withAnimation(Self.fades) { isNews = true }
  }
}
/// Canvas among them: the newest row of all of them (SlateItem.swift). It says itself what a press on it does: a picture comes near, the rest opens that canvas
private struct SlateTile: View {
  let desk: Desk, p: Pack, size: PackSize, width: CGFloat
  var body: some View {
    let isRound = size == .round, shape = isRound ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    SlateItem(desk: desk, size: size, width: width).overlay { if desk.shelf.lit == p.id { shape.stroke(T.accent, lineWidth: 2.5).padding(isRound ? -3 : 1).allowsHitTesting(false) } }.lifts(shape).contextMenu { PackMenu(desk: desk, id: p.id) }
  }
}
/// the same as a round thing in the line of the title
private struct PackRound: View {
  let desk: Desk, p: Pack
  @State private var before: Shown?
  @State private var spot = PressedAt()
  @State private var over = false
  var body: some View {
    let plugin = p.plugin!, now = Shown(plugin: plugin, seen: desk.shelf.anyView(p.id, .round)), comes = desk.shelf.brought?.id == p.id, s = comes ? before ?? now : now
    Button { desk.press(p, spot) } label: { Minutes(isOn: s.plugin.fresh != nil || s.seen?.parts?.hasClock == true) { time in
      PartsRound(name: p.name, icon: plugin.icon, state: PluginTiles.state(desk, s.plugin, s.seen), isOld: PluginTiles.isOld(s.plugin, time), size: PluginTiles.round, look: T.parts, now: time, agent: { desk.agent($0, in: s.seen) })
    }.overlay { if desk.shelf.lit == p.id { Circle().strokeBorder(T.accent, lineWidth: 2.5).padding(-4) } } }.buttonStyle(Pressed())
    .scaleEffect(over ? 1.06 : 1).animation(.easeOut(duration: 0.14), value: over).onHover { over = $0 }
    .hand().help(p.name)
    .marks(spot).fliesFrom("tile " + p.id, desk).shelved(desk.shelf, p.id, .tile, .round, isOn: plugin.state == .on)
    .lifts(Circle()).contextMenu { PackMenu(desk: desk, id: p.id, at: spot.onScreen) }
    .onChange(of: now, initial: true) { if !comes { before = now } }.onChange(of: comes) { if !comes { before = now } }
  }
}
/// Beside "New session": what it says in a circle, and a press brings its tile, with its own buttons. Nothing of it is new to the plugin: it is asked for its round tile, as always
struct PackBeside: View {
  let desk: Desk, p: Pack
  @State private var over = false
  var body: some View {
    let plugin = p.plugin!, seen = desk.shelf.anyView(p.id, .round)
    Button { desk.opensBeside = p.id } label: { Minutes(isOn: plugin.fresh != nil || seen?.parts?.hasClock == true) { time in
      PartsRound(name: p.name, icon: plugin.icon, state: PluginTiles.state(desk, plugin, seen), isOld: PluginTiles.isOld(plugin, time), size: Self.size, look: T.parts, now: time, agent: { desk.agent($0, in: seen) })
    } }.buttonStyle(Pressed()).scaleEffect(over ? 1.06 : 1).animation(.easeOut(duration: 0.14), value: over).onHover { over = $0 }.hand().help(p.name)
    .shelved(desk.shelf, p.id, .tile, .round).lifts(Circle()).contextMenu { PackMenu(desk: desk, id: p.id) }
    .popover(isPresented: Binding(get: { desk.opensBeside == p.id }, set: { if !$0, desk.opensBeside == p.id { desk.opensBeside = nil } }), arrowEdge: Self.edge) { BesideTile(desk: desk, p: p).presentationCompactAdaptation(.popover) }
  }
  static let size: CGFloat = 44
  // The card hangs under the circle: above it there is no room, and it was cut off at the edge of the screen (Nat, 2 Jan 2027). On a Mac this names the side of the circle, on an iPad the side of the card the arrow comes out of
  #if os(iOS)
  static let edge = Edge.top
  #else
  static let edge = Edge.bottom
  #endif
}
private struct BesideTile: View {
  let desk: Desk, p: Pack
  var body: some View {
    let plugin = p.plugin!, picked = desk.places.size(p), size = picked == .round ? plugin.size : picked, k = PluginShelf.Key(id: p.id, place: .tile, size: size), seen = desk.shelf.anyView(p.id, size), who = plugin.fed.flatMap { desk.soul($0.by) }
    VStack(spacing: 10) {
      Minutes(isOn: plugin.fed != nil || seen?.parts?.hasClock == true) { time in
        PartsTile(id: p.id, name: p.name, icon: plugin.icon, size: size, state: PluginTiles.state(desk, plugin, seen), fed: plugin.fed.map { PartsFed(face: who?.face, name: who?.name ?? p.name, at: Date(timeIntervalSince1970: Double($0.at)), say: $0.say) }, isNews: false, isOld: PluginTiles.isOld(plugin, time),
          look: T.parts, now: time, agent: { desk.agent($0, in: seen) }, again: { desk.shelf.again(k) }, does: { d in if case .open = d { desk.opensBeside = nil }; desk.does(d, k) })
      }.frame(width: size == .wide ? 324 : 156, height: size == .tall ? 348 : 168)
      if let page = p.page { Button { desk.opensBeside = nil; desk.show(page) } label: { HStack(spacing: 6) { Text(L("เปิดหน้าของมัน", "Open its page")); Image(systemName: "arrow.up.forward").font(.system(size: 11, weight: .bold)) }.frame(maxWidth: .infinity) }.buttonStyle(Pill(height: 40)) }
    }.padding(14).fixedSize().background(T.page).headText(.xLarge).shelved(desk.shelf, p.id, .tile, size)
  }
}
extension View {
  /// what comes up under a finger that holds it, on a device
  fileprivate func lifts(_ s: some Shape) -> some View {
    #if os(iOS)
    contentShape(.contextMenuPreview, s)
    #else
    self
    #endif
  }
  @ViewBuilder fileprivate func shelved(_ shelf: PluginShelf, _ id: String, _ place: PluginPlace, _ size: PackSize?, isOn: Bool) -> some View { if isOn { shelved(shelf, id, place, size) } else { self } }
}
private struct Pressed: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? 0.96 : 1) } }
/// the time, new with each minute; or the one of now, when nothing here goes by it
private struct Minutes<V: View>: View {
  let isOn: Bool
  @ViewBuilder let of: (Date) -> V
  var body: some View { if isOn { TimelineView(.everyMinute) { of(max($0.date, .now)) } } else { of(.now) } }
}

/// by right click or long press on a tile, a round one or an icon in Apps: the same everywhere
struct PackMenu: View {
  let desk: Desk, id: String, at: () -> [Double]?
  /// at: where the thing that was pressed stands, for the card to grow out of it (ShelfWay.onScreen). Asked for when somebody chooses
  init(desk: Desk, id: String, at: @autoclosure @escaping () -> [Double]? = nil) { (self.desk, self.id, self.at) = (desk, id, at) }
  var body: some View {
    if let p = desk.pack(id) {
      if let page = p.page { Button(L("เปิด", "Open"), systemImage: "arrow.up.forward.square") { desk.show(page) } }
      if p.hasTile, p.isPlaced {
        Picker(L("ขนาด", "Size"), systemImage: "square.resize", selection: Binding(get: { desk.places.size(p) }, set: { n in withAnimation(Motion.isLess ? nil : .spring(duration: 0.34, bounce: 0.06)) { desk.size(id, n) } })) {
          ForEach(p.sizes, id: \.self) { Label($0.words, systemImage: $0.symbol).tag($0) }
        }.pickerStyle(.menu)
        let isFirst = desk.places.first?.contains(id) == true
        Button(isFirst ? L("เอาออกจากหน้าแรก", "Take off the first page") : L("วางไว้หน้าแรก", "Put on the first page"), systemImage: isFirst ? "minus.rectangle" : "plus.rectangle.on.rectangle") { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { desk.putFirst(id, !isFirst) } }
      }
      if p.plugin?.state == .on, p.hasTile {
        let isBeside = desk.beside.contains { $0.id == id }, isFull = !isBeside && desk.beside.count >= PackPlaces.mostBeside
        Button(isBeside ? L("เอาออกจากข้าง “เปิด session”", "Take from beside “New session”") : isFull ? L("ข้าง “เปิด session” ครบ 3 แล้ว", "Beside “New session” are 3 already") : L("วางข้าง “เปิด session”", "Put beside “New session”"), systemImage: isBeside ? "minus.circle" : "plus.circle") { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { desk.putBeside(id, !isBeside) } }.disabled(isFull)
      }
      if p.isApp, p.page != nil, p.isPlaced {
        let isKept = desk.places.kept == id
        Button(isKept ? L("เอาออกจากแถบบน", "Take out of the bar") : L("ปักไว้ที่แถบบน", "Keep in the bar"), systemImage: isKept ? "pin.slash" : "pin") { desk.keepInBar(id, !isKept) }
        if desk.hasDock {
          let isDocked = desk.places.docked?.contains(id) == true
          Button(isDocked ? L("เอาออกจาก Dock", "Take out of the Dock") : L("ใส่ไว้ใน Dock", "Keep in the Dock"), systemImage: isDocked ? "minus.circle" : "dock.rectangle") { desk.keepInDock(id, !isDocked) }
        }
      }
      if p.plugin?.places.contains(.oracle) == true, p.plugin?.state == .on, p.isPlaced { RingPicker(desk: desk, p: p).pickerStyle(.menu) }
      if p.plugin != nil { Button(L("เกี่ยวกับ\(p.name)…", "About \(p.name)…"), systemImage: "info.circle") { desk.shelf.open(id, at: at()) } }
      // (what waits for the person cannot be put away: it goes with the yes or the no)
      if p.plugin?.state != .waits { Button(p.isPlaced ? L("เก็บขึ้นชั้น", "Put away") : L("วางกลับ", "Put back"), systemImage: p.isPlaced ? "tray.and.arrow.down" : "tray.and.arrow.up") { withAnimation(Motion.isLess ? nil : .easeOut(duration: 0.2)) { desk.place(id, !p.isPlaced) } } }
    }
  }
}
/// Where an app stands in the ring round a face that is held, by its weight. Said in words, with the number beside them: whoever makes plugins finds it in plugin.json again
struct RingPicker: View {
  let desk: Desk, p: Pack
  var body: some View {
    let now = desk.weight(p), all = desk.packs.filter { $0.plugin?.state == .on && $0.isPlaced }, isFull = now == nil && all.filter { desk.weight($0) != nil }.count >= Desk.mostRinged
    Picker(L("ในวงรอบหน้า", "In the ring"), systemImage: "circle.dotted", selection: Binding(get: { now ?? 0 }, set: { desk.weigh(p.id, $0) })) {
      Text(isFull ? L("ไม่อยู่ในวง (วงเต็ม มีได้ \(Desk.mostRinged) แอป)", "Not there (full: \(Desk.mostRinged) apps at most)") : L("ไม่อยู่ในวง", "Not there")).tag(0)
      if !isFull { ForEach(Self.stands(now), id: \.self) { Text("\(Self.words($0)) · \($0)").tag($0) } }
    }
  }
  /// one between each two of ours, and the one it has
  static func stands(_ now: Int?) -> [Int] { Array(Set([5, 15, 25, 35, 45] + [now].compactMap(\.self))).sorted() }
  @MainActor static func words(_ n: Int) -> String {
    switch n {
    case ..<10: L("ก่อน Chat", "Before Chat")
    case ..<20: L("หลัง Chat", "After Chat")
    case ..<30: L("หลังแคปล่าสุด", "After Last shot")
    case ..<40: L("หลังให้งาน", "After Task")
    default: L("หลังแตกงาน", "After Worktree")
    }
  }
}
extension PackSize {
  @MainActor var words: String { switch self { case .small: L("เล็ก", "Small"); case .wide: L("กว้าง", "Wide"); case .tall: L("สูง", "Tall"); case .round: L("กลม", "Round") } }
  var symbol: String { switch self { case .small: "square"; case .wide: "rectangle"; case .tall: "rectangle.portrait"; case .round: "circle" } }
}
