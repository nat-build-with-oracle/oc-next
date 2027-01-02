import OracleCore
import OracleKit
import SwiftUI

// Somebody is held, and their satellites come out round the face, where it is: what one can do with them, and every place they are in, each in the colour of what goes on there. It is the menu
// of the oracle (OracleMenu.swift) in its first look: the finger goes towards one and lets go, or lets go at once and chooses with a second tap. The page stays where it is. The last of
// them, More, brings the same menu as a list (OracleMenuView.swift), as the right button of a mouse does at once. Where they stand is counted out in MoonRing.swift.

/// one of them. Its id is what `Desk.chooses` knows
struct Satellite: Identifiable {
  enum What { case deed(String), spot(Spot), others(String) }
  let id: String, what: What
  /// one or two words beside it; and what it says as soon as one means it, with a second line for a place
  let name: String, full: String
  var second: String? = nil
  /// the place that all of this is about
  var isHere = false
  /// in orange: so many questions wait behind it
  var asks = 0
  /// an app in the ring has the colour of its sign
  var ground: Color? = nil
}

extension Desk {
  /// So many apps stand in the ring at most: with more of them the finger misses
  static let mostRinged = 2
  /// the weight of ours: the smaller stands earlier, and More is always the last. An app stands among them by its own (docs/plan-plugins.md, "In the ring")
  static let weights = ["wake": 0, "chat": 10, "shot": 20, "task": 30, "sprout": 40]
  /// What the person said counts; else what its plugin.json says, but only of one that came with the app. nil: not in the ring
  func weight(_ p: Pack) -> Int? {
    guard let s = p.plugin, s.places.contains(.oracle) else { return nil }
    if let n = places.ring?[p.id] { return n > 0 ? n : nil }
    return s.isOurs ? s.ring?.weight : nil
  }
  /// the apps that stand in it, out of these
  func ringed(_ all: [Pack]) -> [Pack] {
    Array(all.enumerated().compactMap { i, p in weight(p).map { (p, $0, i) } }.sorted { ($0.1, $0.2) < ($1.1, $1.2) }.prefix(Self.mostRinged).map(\.0))
  }
  /// nil: as its plugin.json says; 0: not there
  func weigh(_ id: String, _ n: Int?) { var all = places.ring ?? [:]; all[id] = n.map { min(max($0, 0), PluginRing.weights.upperBound) }; places.ring = all.isEmpty ? nil : all }
  /// Always the same ones in the same order, so that a hand finds them without reading. What is there only now and then stands in the list
  func satellites(_ o: OracleMenu.Open, most: Int = OracleMenu.mostPlaces) -> (deeds: [Satellite], places: [Satellite]) {
    let s = o.session, many = o.spots.count > 1, here = many ? o.spots.first { $0.id == s.id }.map { " · " + called($0, among: o.spots) } ?? "" : ""
    func deed(_ id: String, _ symbol: String, _ name: String, _ full: String, asks: Int = 0) -> Satellite { Satellite(id: id, what: .deed(symbol), name: name, full: full, asks: asks) }
    var deeds: [Satellite] = []
    for r in o.rows {
      switch r.what {
      case .wake: deeds.append(deed("wake", r.symbol, L("ปลุก", "Wake"), r.name + here))
      case .chat: deeds.append(deed("chat", "bubble.left.fill", r.name, L("เปิดแชท", "Open the chat") + here))
      case .shot: deeds.append(deed("shot", r.symbol, L("แคปล่าสุด", "Last shot"), L("เปิดแชทพร้อมแคปล่าสุด", "Open the chat with the last shot") + here))
      case .task: deeds.append(deed("task", r.symbol, L("ให้งาน", "Task"), r.name))
      case .sprout: deeds.append(deed("sprout", r.symbol, L("แตกงาน", "Worktree"), r.name + here))
      // (sleep, its screen and Oracle One are on its card, one press away; the pin is brought up by hand. All of them stand in the list, too)
      default: break
      }
    }
    // (Bud was under More, and there under More again, and nobody found it. Nat, 2 Jan 2027. What an app offers goes into a chat, so whoever sleeps has none)
    let apps = s.isAsleep ? [] : ringed(packs(for: soul(s)))
    let lang = Prefs.shared.lang.rawValue
    // (of two with one weight ours stands first)
    deeds = (deeds.map { ($0, Self.weights[$0.id] ?? 0, 0) } + apps.enumerated().map { i, p in (Satellite(id: "app:" + p.id, what: .deed(p.symbol), name: p.name, full: (p.plugin?.ring?.about?.said(lang) ?? p.name) + here, ground: p.colour.fill), weight(p) ?? 0, i + 1) })
      .sorted { ($0.1, $0.2) < ($1.1, $1.2) }.map(\.0)
    deeds.append(deed("list", "ellipsis", L("เพิ่มเติม", "More"), L("เพิ่มเติม", "More"), asks: o.rows.first(where: \.asks).flatMap { Int($0.value ?? "") } ?? 0))
    guard many else { return (deeds, []) }
    let some = o.spots.count > most ? Array(o.spots.prefix(most - 1)) : o.spots
    var places = some.map { p in Satellite(id: "spot:" + p.id, what: .spot(p), name: p.at, full: p.what, second: [p.at, Mood(p.session).words].joined(separator: " · "), isHere: p.id == s.id) }
    if some.count < o.spots.count { places.append(Satellite(id: "places", what: .others("+\(o.spots.count - some.count)"), name: L("อีก \(o.spots.count - some.count) ที่", "\(o.spots.count - some.count) more"), full: L("ดูทั้งหมด \(o.spots.count) ที่", "See all \(o.spots.count) places"))) }
    places.append(deed("tell", "megaphone.fill", L("บอกทุกที่", "Tell all"), L("บอกทั้ง \(o.spots.count) ที่", "Tell all \(o.spots.count)")))
    return (deeds, places)
  }
  /// Where they stand in a window of this size, and nil where there is no room for them: the list has it then
  /// k: how much larger the person wants words to be
  func ring(_ o: OracleMenu.Open, in z: CGSize, _ k: CGFloat) -> (MoonRing, [Satellite])? {
    guard z.width > 0 else { return nil }
    let room = CGRect(x: 8, y: Hand.top, width: z.width - 16, height: z.height - Hand.top - 8), size = Hand.ring(isSlim: z.width < 520, k)
    for most in [OracleMenu.mostPlaces, 3, 2] {
      let all = satellites(o, most: most), way = { (s: Satellite) in MoonRing.Item(id: s.id, wide: Self.wide(s, k), lines: s.second == nil ? 1 : 2) }
      if let found = MoonRing.find(all.deeds.map(way), all.places.map(way), round: o.middle, in: room, size) { return (found, all.deeds + all.places) }
      if o.spots.count <= most - 1 { break }
    }
    return nil
  }
  private static func wide(_ s: Satellite, _ k: CGFloat) -> CGFloat {
    func w(_ words: String, _ bold: Bool) -> CGFloat { ceil((words as NSString).size(withAttributes: [.font: Hand.font(Role.small.size * k, bold: bold)]).width) + 2 }
    if case .spot(let p) = s.what { return max(w(p.at, true), w(p.what, false)) }
    return w(s.name, true)
  }
}

extension OracleMenu.Open {
  /// The middle of the face that was pressed: at work it stands at the top of its box, with its name below; at a side it is all there is. Of a tile or a line it is where the finger is
  var middle: CGPoint { from != .face ? at : isTall ? CGPoint(x: box.midX, y: box.minY + Hand.face / 2) : CGPoint(x: box.midX, y: box.midY) }
  var isTall: Bool { box.height > Hand.bubble + 40 }
}

extension Hand {
  #if os(macOS)
  static func font(_ size: CGFloat, bold: Bool) -> NSFont { .systemFont(ofSize: size, weight: bold ? .semibold : .regular) }
  /// (under the window's own buttons)
  static let top: CGFloat = 34
  static func ring(isSlim: Bool, _ k: CGFloat) -> MoonRing.Size { MoonRing.Size(moon: 46, line: 21 * k, two: 39 * k, name: 74 * k, beside: 124 * k, least: 128 + 20 * (k - 1), most: 260) }
  #else
  static func font(_ size: CGFloat, bold: Bool) -> UIFont { .systemFont(ofSize: size, weight: bold ? .semibold : .regular) }
  static let top: CGFloat = 6
  static func ring(isSlim: Bool, _ k: CGFloat) -> MoonRing.Size {
    isSlim ? MoonRing.Size(moon: 50, line: 24 * k, two: 45 * k, name: 70 * k, beside: 104 * k, least: 124, most: 240) : MoonRing.Size(moon: 56, line: 24 * k, two: 45 * k, name: 86 * k, beside: 140 * k, least: 150 + 24 * (k - 1), most: 300)
  }
  #endif
}

/// the face in the middle, and all of them round it
struct Satellites: View {
  let desk: Desk, o: OracleMenu.Open, ring: MoonRing, all: [Satellite], room: CGSize
  @State private var out = false
  @Environment(\.dynamicTypeSize) private var reader
  var body: some View {
    let menu = desk.menu, from = o.middle, on = menu.over.flatMap { id in ring.moons.firstIndex { $0.id == id } }
    ZStack(alignment: .topLeading) {
      plate
      ForEach(Array(zip(ring.moons, all).enumerated()), id: \.element.0.id) { i, x in
        let (m, s) = x, isOn = menu.over == s.id
        one(m, s, isOn).scaleEffect(out ? 1 : 0.25).opacity(out ? 1 : 0).position(out ? m.at : start(m, s, from)).zIndex(isOn ? 2 : 1)
          .animation(Motion.isLess ? .easeOut(duration: 0.12) : .spring(duration: 0.32, bounce: 0.34).delay(Double(i) * 0.011), value: out)
      }
      // (it is a button, too: a click on a face opens its chat, here as on the page)
      Button { desk.chooses("chat") } label: { planet }.buttonStyle(.plain).hand().accessibilityLabel(L("เปิดแชทกับ \(name)", "Open the chat with \(name)"))
        .position(out ? ring.c : from).animation(Motion.isLess ? nil : .spring(duration: 0.3, bounce: 0.2), value: out).zIndex(1)
      if let on { lens(ring.moons[on], all[on]).zIndex(3).allowsHitTesting(false).accessibilityHidden(true) }
    }
    .onAppear { out = true }
    .accessibilityElement(children: .contain).accessibilityLabel(L("เมนูของ \(name)", "Menu of \(name)"))
  }
  private var name: String { desk.names[o.session.id] ?? o.session.soul }
  /// a place comes out of its dot on the face, everything else from behind it
  private func start(_ m: MoonRing.Moon, _ s: Satellite, _ from: CGPoint) -> CGPoint {
    guard case .spot = s.what else { return from }
    let r = Hand.face / 2, a = m.angle * .pi / 180
    return CGPoint(x: from.x + r * CGFloat(cos(a)), y: from.y + r * CGFloat(sin(a)))
  }

  /// what makes room for them on the page: soft at its edge, and everything beyond is seen as before
  private var plate: some View {
    let far = ring.moons.map { m -> CGFloat in
      let w = m.name.width, h = m.name.height, half = ring.size.moon / 2, x = abs(m.at.x - ring.c.x), y = abs(m.at.y - ring.c.y)
      return m.side == .left || m.side == .right ? hypot(x + half + 8 + w, y + h / 2) : hypot(x + max(w / 2, half), y + half + h)
    }.max() ?? 0, r = far + 34
    return Circle().fill(RadialGradient(stops: [.init(color: T.page, location: 0), .init(color: T.page, location: max(0.1, (far - 16) / r)), .init(color: T.page.opacity(0), location: 1)], center: .center, startRadius: 0, endRadius: r))
      .overlay { Circle().trim(from: 0, to: bow.part).stroke(T.ink(0.16), lineWidth: 1.5).rotationEffect(.degrees(bow.from)).frame(width: ring.r * 2, height: ring.r * 2) }
      .frame(width: r * 2, height: r * 2).scaleEffect(out || Motion.isLess ? 1 : 0.5).opacity(out ? 1 : 0).position(ring.c).animation(.easeOut(duration: OracleMenu.comes), value: out).allowsHitTesting(false).accessibilityHidden(true)
  }

  /// the line they stand on: from the first to the last, and all round where they stand all round
  private var bow: (from: Double, part: Double) {
    let all = ring.moons.map(\.angle), low = all.min() ?? 0, span = (all.max() ?? 0) - low, next = span / Double(max(1, all.count - 1))
    return 360 - span < next * 1.6 ? (0, 1) : (low, span / 360)
  }

  /// the face as it stands on the page, in the same place and as large, so that nothing jumps; its name under it
  private var planet: some View {
    let w = MenuWho(desk, o.session), mood = w.mood, isSide = o.from == .face && !o.isTall, size: CGFloat = isSide ? Hand.bubble + 20 : Hand.face
    let isLow = ring.c.y + size / 2 + 54 > room.height, wide = min(ring.r * 1.12, 2 * (min(ring.c.x, room.width - ring.c.x) - 8))
    return FaceView(desk.face(o.session), size: size - (isSide ? 20 : 16)).opacity(o.session.isAsleep ? 0.5 : 1).frame(width: size, height: size)
      .background { Circle().fill(T.page) }
      .overlay { if mood == .works { Comet(T.works) } else { Circle().strokeBorder(mood == .free ? T.ink(0.25) : mood.ink, lineWidth: 3) } }
      .overlay(alignment: .topTrailing) { if mood == .needs, !isSide { Image(systemName: "exclamationmark.circle.fill").font(.system(size: 19)).symbolRenderingMode(.palette).foregroundStyle(.white, T.needs).background(T.page, in: .circle) } }
      .contentShape(Circle())
      .overlay(alignment: isLow ? .bottom : .top) {
        VStack(spacing: 0) { Txt(name, .row.weight(.semibold), T.text).lineLimit(1); Txt(w.what, .small, w.ink).lineLimit(1) }
          .fixedSize(horizontal: false, vertical: true).frame(width: wide).offset(y: isLow ? -size - 6 : size + 6).opacity(out ? 1 : 0).animation(.easeOut(duration: 0.16), value: out).allowsHitTesting(false)
      }
  }

  private func one(_ m: MoonRing.Moon, _ s: Satellite, _ isOn: Bool) -> some View {
    let menu = desk.menu, space = Desk.space, z = ring.size.moon
    return Button { desk.chooses(s.id) } label: {
      disc(s, isOn, z).scaleEffect(isOn ? 1.2 : 1).animation(Motion.isLess ? nil : .spring(duration: 0.2, bounce: 0.3), value: isOn).contentShape(Circle())
    }.buttonStyle(.plain).hand().onHover { on in if menu.stays { if on { menu.hover(s.id) } else if menu.over == s.id { menu.hover(nil) } } }
      .overlay(alignment: m.side == .over ? .bottom : m.side == .under ? .top : m.side == .left ? .trailing : .leading) { words(m, s).opacity(isOn ? 0 : 1).allowsHitTesting(false) }
      .frame(width: z, height: z)
      .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(space)) } action: { menu.spots.at[s.id] = $0 }
      .accessibilityElement(children: .ignore).accessibilityLabel(s.second.map { s.full + ", " + $0 } ?? s.full).accessibilityAddTraits(s.isHere ? [.isButton, .isSelected] : .isButton).accessibilityAction { desk.chooses(s.id) }
  }
  @ViewBuilder private func disc(_ s: Satellite, _ isOn: Bool, _ z: CGFloat) -> some View {
    switch s.what {
    case .deed(let symbol):
      Circle().fill(isOn ? T.accent : s.ground ?? T.text).frame(width: z, height: z).overlay { Image(systemName: symbol).font(.system(size: z * 0.38, weight: .semibold)).foregroundStyle(isOn || s.ground != nil ? .white : T.onText) }
        .overlay(alignment: .topTrailing) { if s.asks > 0 { Text("\(s.asks)").font(.system(size: 12, weight: .bold)).foregroundStyle(.white).padding(.horizontal, 5).frame(minWidth: 20, minHeight: 20).background(T.needs, in: .capsule).overlay(PillRim(T.page, lineWidth: 2).padding(-1)).offset(x: 5, y: -4) } }
        .shadow(color: .black.opacity(0.3), radius: 8, y: 3)
    case .spot(let p):
      let mood = Mood(p.session)
      Circle().fill(LinearGradient(colors: [T.moonTop, T.moonLow], startPoint: .top, endPoint: .bottom)).frame(width: z, height: z)
        .overlay { Image(systemName: p.symbol).font(.system(size: z * 0.36)).foregroundStyle(T.text) }
        .overlay { if mood == .works, !isOn { SpinArc(mood.ink, width: 3, part: 0.7, seconds: 1.8); Circle().strokeBorder(mood.ink.opacity(0.35), lineWidth: 3) } else { Circle().strokeBorder(isOn ? T.text : mood.ink, lineWidth: 3) } }
        .overlay(alignment: .bottomTrailing) { if p.isJob { Image(systemName: "arrow.triangle.branch").font(.system(size: 9, weight: .bold)).foregroundStyle(T.onText).frame(width: 18, height: 18).background(T.text2, in: .circle).overlay(Circle().strokeBorder(T.page, lineWidth: 2).padding(-1.5)).offset(x: 2, y: 2) } }
        .shadow(color: isOn ? mood.ink.opacity(0.6) : .black.opacity(0.3), radius: isOn ? 14 : 8, y: isOn ? 0 : 3)
    case .others(let n):
      Circle().fill(LinearGradient(colors: [T.moonTop, T.moonLow], startPoint: .top, endPoint: .bottom)).frame(width: z, height: z).overlay { Text(n).font(.system(size: z * 0.34, weight: .semibold)).foregroundStyle(T.text) }
        .overlay { Circle().strokeBorder(isOn ? T.text : T.ink(0.25), lineWidth: isOn ? 3 : 2) }.shadow(color: .black.opacity(0.3), radius: 8, y: 3)
    }
  }
  /// its name, outside the circle; of a place also what it does there
  private func words(_ m: MoonRing.Moon, _ s: Satellite) -> some View {
    let isBeside = m.side == .left || m.side == .right, away = ring.size.moon + (isBeside ? 8 : 1), w = m.name.width
    return VStack(alignment: m.side == .left ? .trailing : m.side == .right ? .leading : .center, spacing: 0) {
      Txt(s.name, .small.weight(s.isHere || s.second == nil ? .semibold : .medium), T.text).lineLimit(1)
      if case .spot(let p) = s.what { Txt(p.what, .small, s.isHere ? T.text : T.text2).lineLimit(1) }
    }.frame(width: w, alignment: m.side == .left ? .trailing : m.side == .right ? .leading : .center).fixedSize()
      .offset(x: m.side == .right ? away : m.side == .left ? -away : 0, y: m.side == .over ? -away - 2 : m.side == .under ? away + 2 : 0)
  }
  /// What the finger is over, in full. It stands over the satellite, where no hand covers it, and always whole inside the window
  private func lens(_ m: MoonRing.Moon, _ s: Satellite) -> some View {
    let below = m.side == .under && !o.isFinger, high = ring.size.moon * 0.6 + 10
    return Inside(at: CGPoint(x: m.at.x, y: m.at.y + (below ? high : -high)), isBelow: below) {
      VStack(spacing: 0) {
        Txt(s.full, .row.weight(.semibold), T.onText).lineLimit(1)
        if let second = s.second { HStack(spacing: 6) { if case .spot(let p) = s.what { Circle().fill(Mood(p.session).ink).frame(width: 8, height: 8) }; Txt(second, .small, T.onText.opacity(0.7)).lineLimit(1) } }
      }.padding(.horizontal, 14).padding(.vertical, s.second == nil ? 5 : 7).background(T.text, in: .rect(cornerRadius: 17, style: .continuous)).shadow(color: .black.opacity(0.35), radius: 12, y: 4)
    }.transition(.opacity)
  }
  /// one view with the middle of its lower (or upper) edge at a point, moved so far that all of it is inside
  private struct Inside: Layout {
    let at: CGPoint, isBelow: Bool
    func sizeThatFits(proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { CGSize(width: p.width ?? 0, height: p.height ?? 0) }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
      guard let v = subviews.first else { return }
      let own = v.sizeThatFits(.unspecified), w = min(own.width, b.width - 24), z = v.sizeThatFits(ProposedViewSize(width: w, height: nil))
      v.place(at: CGPoint(x: b.minX + min(max(at.x - z.width / 2, 12), max(12, b.width - 12 - z.width)), y: b.minY + min(max(isBelow ? at.y : at.y - z.height, 8), max(8, b.height - 8 - z.height))), proposal: ProposedViewSize(width: z.width, height: z.height))
    }
  }
}
